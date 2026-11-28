#!/usr/bin/env bash
# Run an image the way the infra role does (config and data mounted) and use it like a client would:
# read a document stored before, create a new one and read it back.
#
#   .github/smoke-test.sh <image>
set -euo pipefail
IMAGE=$1
DIR=$(mktemp -d)
trap 'docker rm -f wastebin-smoke >/dev/null 2>&1 || true; rm -rf "$DIR"' EXIT

mkdir "$DIR/data" && chmod 777 "$DIR/data"
cat > "$DIR/config.json" <<'JSON'
{ "host": "0.0.0.0", "port": 7777, "keyLength": 10, "maxLength": 15000000,
  "keyGenerator": { "type": "phonetic" }, "storage": { "type": "file", "path": "/app/data" },
  "documents": { "about": "./about.md" } }
JSON
# the file store names each document after the md5 of its key
printf 'stored before' > "$DIR/data/$(printf oldkey | md5sum | cut -d' ' -f1)"

docker run -d --name wastebin-smoke -p 127.0.0.1:17777:7777 \
  -v "$DIR/config.json:/app/config.json:ro" -v "$DIR/data:/app/data" "$IMAGE" >/dev/null
URL=http://127.0.0.1:17777
for _ in $(seq 1 30); do curl -sf -o /dev/null "$URL/" && break; sleep 1; done

check() { # $1 = what, $2 = expected, $3 = actual
  if [ "$2" = "$3" ]; then echo "ok: $1"; else echo "FAIL: $1: expected '$2', got '$3'"; docker logs wastebin-smoke; exit 1; fi
}
check "index" 200 "$(curl -s -o /dev/null -w '%{http_code}' "$URL/")"
check "stored document" "stored before" "$(curl -s "$URL/raw/oldkey")"
KEY=$(curl -s -X POST --data-binary 'smoke test' "$URL/documents" | sed -E 's/.*"key":"([a-z]+)".*/\1/')
check "new document" "smoke test" "$(curl -s "$URL/raw/$KEY")"
check "document page" 200 "$(curl -s -o /dev/null -w '%{http_code}' "$URL/$KEY")"
