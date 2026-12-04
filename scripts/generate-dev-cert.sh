#!/bin/sh
# Generates the self-signed TLS cert used by nginx-tls
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CERT_DIR="$SCRIPT_DIR/../nginx/certs"
CERT_FILE="$CERT_DIR/local_cert.pem"
KEY_FILE="$CERT_DIR/local_key.pem"

if [ -s "$CERT_FILE" ] && [ -s "$KEY_FILE" ] && [ "${1:-}" != "--force" ]; then
  echo "Cert already exists at $CERT_DIR (pass --force to regenerate)."
  exit 0
fi

mkdir -p "$CERT_DIR"

openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout "$KEY_FILE" \
  -out "$CERT_FILE" \
  -subj "/CN=localhost" \
  -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"

chmod 644 "$CERT_FILE" "$KEY_FILE"

echo "Generated $CERT_FILE and $KEY_FILE"
