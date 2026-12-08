#!/bin/sh
# Creates a local CA + TLS certificate (mkcert) and an htpasswd user.
# Secrets are written to certs/, auth/ and .env, which git ignores.
set -eu
cd "$(dirname "$0")"
mkdir -p certs/ca auth
# Keep the CA inside this folder; nothing is added to the system trust store.
CAROOT="$PWD/certs/ca" mkcert -cert-file certs/registry.pem -key-file certs/registry-key.pem registry localhost 127.0.0.1
cp certs/ca/rootCA.pem certs/ca.crt
USER_NAME=devops
PASSWORD=$(openssl rand -base64 24)
htpasswd -Bbn "$USER_NAME" "$PASSWORD" > auth/htpasswd
printf 'REGISTRY_USER=%s\nREGISTRY_PASSWORD=%s\n' "$USER_NAME" "$PASSWORD" > .env
chmod 600 .env certs/registry-key.pem certs/ca/rootCA-key.pem
chmod 644 certs/registry.pem certs/ca.crt auth/htpasswd
echo "Created certs/registry.pem (CA: certs/ca.crt), auth/htpasswd and .env"
