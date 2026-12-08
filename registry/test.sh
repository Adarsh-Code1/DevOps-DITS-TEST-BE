#!/bin/sh
# Pushes an image from one container and pulls it from another, then
# shows the registry refuses clients without TLS trust or credentials.
set -u
cd "$(dirname "$0")"
. ./.env
IMAGE=${1:?usage: test.sh <local-image>}
CRANE="gcr.io/go-containerregistry/crane:debug@sha256:e78770b31258a3846f878036d9c1f63fbe4c871f9f56990bf77fd95c013e3c1b"
REF=registry:5000/devops-store/test:local
run() { docker run --rm --network registry-net -v "$PWD/certs/ca.crt:/ca.crt:ro" -v "$PWD:/work" -e SSL_CERT_FILE=/ca.crt -e U="$REGISTRY_USER" -e P="$REGISTRY_PASSWORD" --entrypoint sh "$CRANE" -c "$1"; }
docker save "$IMAGE" -o image.tar
echo "== 1. Push from container A (TLS + login)"
run "crane auth login registry:5000 -u \$U -p \$P && crane push /work/image.tar $REF"
echo "== 2. Pull from container B (new container, TLS + login)"
run "crane auth login registry:5000 -u \$U -p \$P && crane digest $REF && crane pull $REF /tmp/pulled.tar && ls -l /tmp/pulled.tar && crane catalog registry:5000"
echo "== 3. No credentials (expect UNAUTHORIZED)"
run "crane digest $REF" 2>&1 | tail -1
echo "== 4. TLS trust removed (expect certificate error)"
docker run --rm --network registry-net -e U="$REGISTRY_USER" -e P="$REGISTRY_PASSWORD" --entrypoint sh "$CRANE" -c "crane auth login registry:5000 -u \$U -p \$P && crane digest $REF" 2>&1 | tail -1
echo "== 5. Plain HTTP (expect failure: server only speaks TLS)"
docker run --rm --network registry-net --entrypoint sh "$CRANE" -c "wget -qO- http://registry:5000/v2/ 2>&1" | tail -1
rm -f image.tar
