#!/usr/bin/env bash
# Smoke test: ./test/smoke.sh <image>
# Checks /healthcheck, pdftotext on a PDF, tesseract OCR and hOCR on a PNG (fixtures in test/fixtures).
set -euo pipefail
IMAGE="${1:?usage: $0 <image>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
NAME="hypercube-smoke-$$"
trap 'docker rm -f "$NAME" >/dev/null 2>&1 || true' EXIT
docker run -d --name "$NAME" -p 18703:8080 "$IMAGE" >/dev/null
for _ in $(seq 1 30); do
  [ "$(curl -s -o /dev/null -w '%{http_code}' localhost:18703/healthcheck || true)" = 200 ] && break
  sleep 1
done
[ "$(curl -s -o /dev/null -w '%{http_code}' localhost:18703/healthcheck)" = 200 ] || { echo "healthcheck failed"; docker logs "$NAME"; exit 1; }
post() { curl -sf -X POST -H "Content-Type: $1" -H "Accept: $2" -H "X-Islandora-Args: $3" --data-binary @"$4" localhost:18703/; }
post application/pdf text/plain "" "$HERE/fixtures/text.pdf" | grep -q "Hello PDF text" || { echo "pdftotext failed"; exit 1; }
post image/png text/plain "" "$HERE/fixtures/ocr.png" | grep -q "Hello" || { echo "tesseract OCR failed"; exit 1; }
post image/png text/vnd.hocr+html "-c tessedit_create_hocr=1" "$HERE/fixtures/ocr.png" | grep -q "ocrx_word" || { echo "hOCR failed"; exit 1; }
echo "smoke ok: pdftotext, OCR, hOCR"
