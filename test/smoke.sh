#!/usr/bin/env bash
# Smoke test: ./test/smoke.sh <image>
# 1. /healthcheck, pdftotext on a PDF, tesseract OCR and hOCR on a PNG (fixtures in test/fixtures).
set -euo pipefail
IMAGE="${1:?usage: $0 <image>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$(mktemp -d)"
NAME="hypercube-smoke-$$"
cleanup() {
  docker rm -f "$NAME" >/dev/null 2>&1 || true
  rm -rf "$WORK"
}
trap cleanup EXIT

wait_healthy() { # <port> <container>
  for _ in $(seq 1 30); do
    [ "$(curl -s -o /dev/null -w '%{http_code}' "localhost:$1/healthcheck" || true)" = 200 ] && return 0
    sleep 1
  done
  echo "container on port $1 never became healthy"; docker logs "$2" 2>&1 | tail -20; return 1
}
# post <port> <content-type> <accept> <args> <file>; prints the body. Capture it first, then grep (no pipe into grep -q).
post() { curl -sf -X POST -H "Content-Type: $2" -H "Accept: $3" -H "X-Islandora-Args: $4" --data-binary @"$5" "localhost:$1/"; }

echo "1. conversions"
docker run -d --name "$NAME" -p 18703:8080 "$IMAGE" >/dev/null
wait_healthy 18703 "$NAME"
out=$(post 18703 application/pdf text/plain "-layout" "$HERE/fixtures/text.pdf") || { echo "pdftotext request failed"; docker logs "$NAME" 2>&1 | tail -20; exit 1; }; grep -q "Hello PDF text" <<<"$out" || { echo "pdftotext failed"; exit 1; }
out=$(post 18703 image/png text/plain "-l eng" "$HERE/fixtures/ocr.png") || { echo "OCR request failed"; docker logs "$NAME" 2>&1 | tail -20; exit 1; }; grep -q "Hello" <<<"$out" || { echo "tesseract OCR failed"; exit 1; }
out=$(post 18703 image/png text/vnd.hocr+html "-c tessedit_create_hocr=1" "$HERE/fixtures/ocr.png") || { echo "hOCR request failed"; docker logs "$NAME" 2>&1 | tail -20; exit 1; }; grep -q "ocrx_word" <<<"$out" || { echo "hOCR failed"; exit 1; }
echo "  pdftotext, OCR, hOCR"

echo "smoke ok"
