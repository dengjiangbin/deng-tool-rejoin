#!/bin/bash
# Sign the files phones update from. The key never lives in this repo: pass the path of the .env that holds
# RELEASE_KEY (base64 of an Ed25519 private key PEM).   tools/sign-release.sh /path/to/.env
set -e; cd "$(dirname "$0")/.."
k=$(grep '^RELEASE_KEY=' "${1:?usage: sign-release.sh <.env with RELEASE_KEY>}" | cut -d= -f2-); [ -n "$k" ] || { echo "RELEASE_KEY not found"; exit 1; }
pem=$(mktemp); trap 'rm -f "$pem"' EXIT; printf '%s' "$k" | base64 -d > "$pem"
for f in deng-agent.sh code616.sh; do openssl pkeyutl -sign -inkey "$pem" -rawin -in "$f" | base64 -w0 > "$f.sig"; echo "signed $f"; done
