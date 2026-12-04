#!/usr/bin/env bash
# Helpers for the JWT/JWKS smoke case (needs: openssl, python3, curl, docker).
# Builds an RSA key, a JWKS from it (the shape islandora_jwks serves), serves the JWKS on the host and
# signs RS256 tokens, so a container started with SCYLLARIDAE_JWKS_URI can be checked end to end.

auth_b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }

auth_make_key() { openssl genrsa -out "$1" 2048 2>/dev/null; }

# auth_make_jwks <key.pem> <out.json>
auth_make_jwks() {
  python3 - "$1" "$2" <<'PY'
import base64, json, subprocess, sys
key, out = sys.argv[1], sys.argv[2]
mod = subprocess.run(["openssl", "rsa", "-in", key, "-noout", "-modulus"], capture_output=True, text=True, check=True).stdout.split("=")[1].strip()
b64 = lambda b: base64.urlsafe_b64encode(b).rstrip(b"=").decode()
json.dump({"keys": [{"kty": "RSA", "use": "sig", "alg": "RS256", "kid": "smoke", "n": b64(bytes.fromhex(mod)), "e": "AQAB"}]}, open(out, "w"))
PY
}

# auth_make_jwt <key.pem> <exp-offset-seconds>
auth_make_jwt() {
  local now exp si
  now=$(date +%s); exp=$((now + $2))
  si="$(printf '{"alg":"RS256","typ":"JWT"}' | auth_b64url).$(printf '{"iat":%s,"exp":%s,"iss":"smoke"}' "$now" "$exp" | auth_b64url)"
  printf '%s.%s' "$si" "$(printf '%s' "$si" | openssl dgst -sha256 -sign "$1" | auth_b64url)"
}

# auth_expect <label> <expected-http-code> <actual-http-code>
auth_expect() {
  if [ "$2" != "$3" ]; then echo "auth smoke failed: $1 expected $2, got $3"; return 1; fi
  echo "  $1 -> $3"
}
