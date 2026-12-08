#!/bin/sh
# Creates a local CA + TLS certificate (mkcert) and an htpasswd user.
# Secrets go to a private folder on the Linux filesystem, because chmod has
# no effect on Windows drives (/mnt/c) and the key would be world-readable.
set -eu
cd "$(dirname "$0")"
SECRETS="${REGISTRY_SECRETS_DIR:-$HOME/.config/devops-registry}"
umask 077
mkdir -p "$SECRETS/certs/ca" "$SECRETS/auth"
chmod 700 "$SECRETS"
# Folder-local CA; nothing is added to the system trust store.
CAROOT="$SECRETS/certs/ca" mkcert -cert-file "$SECRETS/certs/registry.pem" \
    -key-file "$SECRETS/certs/registry-key.pem" registry localhost 127.0.0.1
cp "$SECRETS/certs/ca/rootCA.pem" "$SECRETS/certs/ca.crt"
PASSWORD=$(openssl rand -base64 24)
htpasswd -Bbn devops "$PASSWORD" > "$SECRETS/auth/htpasswd"
printf 'REGISTRY_USER=devops\nREGISTRY_PASSWORD=%s\n' "$PASSWORD" > "$SECRETS/credentials.env"
chmod 600 "$SECRETS/certs/registry-key.pem" "$SECRETS/certs/ca/rootCA-key.pem" "$SECRETS/auth/htpasswd" "$SECRETS/credentials.env"
chmod 644 "$SECRETS/certs/registry.pem" "$SECRETS/certs/ca.crt"
# Only paths and IDs (no secrets) are stored next to compose.yml.
DATA="${REGISTRY_DATA_DIR:-$HOME/.local/share/devops-registry}"
mkdir -p "$DATA"
printf 'REGISTRY_SECRETS_DIR=%s\nREGISTRY_DATA_DIR=%s\nREGISTRY_UID=%s\nREGISTRY_GID=%s\n' "$SECRETS" "$DATA" "$(id -u)" "$(id -g)" > .env
stat -c '%a %n' "$SECRETS" "$SECRETS/certs/registry-key.pem" "$SECRETS/auth/htpasswd" "$SECRETS/credentials.env"
