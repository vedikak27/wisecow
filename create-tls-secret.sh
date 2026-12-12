#!/usr/bin/env bash
# Generates a self-signed certificate for wisecow.local and stores it as the
# Kubernetes TLS secret referenced by k8s/ingress.yaml.
set -euo pipefail
HOST="${1:-wisecow.local}"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
  -keyout "$TMP/tls.key" -out "$TMP/tls.crt" \
  -subj "/CN=${HOST}" -addext "subjectAltName=DNS:${HOST}"

kubectl create secret tls wisecow-tls --cert="$TMP/tls.crt" --key="$TMP/tls.key" \
  --dry-run=client -o yaml | kubectl apply -f -
echo "TLS secret 'wisecow-tls' created for ${HOST}"
