#!/usr/bin/env bash
# Smoke test: ./test/smoke.sh <image>
# 1. /healthcheck, pdftotext on a PDF, tesseract OCR and hOCR on a PNG (fixtures in test/fixtures).
# 2. JWT: with SCYLLARIDAE_JWKS_URI set, no token must be 400, a valid token 200, a token from another key 401.
set -euo pipefail
IMAGE="${1:?usage: $0 <image>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=test/lib-auth.sh
. "$HERE/lib-auth.sh"
WORK="$(mktemp -d)"
NAME="hypercube-smoke-$$"
JPID=""
cleanup() {
  docker rm -f "$NAME" "$NAME-auth" >/dev/null 2>&1 || true
  [ -z "$JPID" ] || kill "$JPID" 2>/dev/null || true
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

echo "2. JWT verification via SCYLLARIDAE_JWKS_URI"
auth_make_key "$WORK/site.pem"; auth_make_key "$WORK/other.pem"; auth_make_jwks "$WORK/site.pem" "$WORK/jwks.json"
# serve ONLY the public JWKS (the private keys stay out of the served directory)
mkdir -p "$WORK/jwks-public"; cp "$WORK/jwks.json" "$WORK/jwks-public/jwks.json"
python3 -m http.server 18900 --bind 0.0.0.0 --directory "$WORK/jwks-public" >/dev/null 2>&1 &
JPID=$!
for _ in $(seq 1 20); do curl -sf localhost:18900/jwks.json >/dev/null && break; sleep 0.5; done
curl -sf localhost:18900/jwks.json >/dev/null || { echo "JWKS server did not start on port 18900"; exit 1; }
docker run -d --name "$NAME-auth" -p 18704:8080 --add-host host.docker.internal:host-gateway \
  -e SCYLLARIDAE_JWKS_URI=http://host.docker.internal:18900/jwks.json "$IMAGE" >/dev/null
wait_healthy 18704 "$NAME-auth"
req() { # <token-or-empty>
  local args=(-s -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: image/png' -H 'Accept: text/plain' -H 'X-Islandora-Args: -l eng' --data-binary @"$HERE/fixtures/ocr.png")
  [ -z "$1" ] || args+=(-H "Authorization: Bearer $1")
  curl "${args[@]}" localhost:18704/
}
auth_expect "no token" 400 "$(req '')"
auth_expect "valid token" 200 "$(req "$(auth_make_jwt "$WORK/site.pem" 3600)")"
auth_expect "token signed by another key" 401 "$(req "$(auth_make_jwt "$WORK/other.pem" 3600)")"
auth_expect "expired token" 401 "$(req "$(auth_make_jwt "$WORK/site.pem" -3600)")"
echo "smoke ok"
