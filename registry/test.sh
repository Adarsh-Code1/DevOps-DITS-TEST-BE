#!/bin/sh
# D-4 tests: push/pull from other containers (crane and a separate Docker
# engine), digest comparison, and refusal of bad clients.
set -u
cd "$(dirname "$0")"
. ./.env
. "$REGISTRY_SECRETS_DIR/credentials.env"
CA="$REGISTRY_SECRETS_DIR/certs/ca.crt"
IMAGE=${1:?usage: test.sh <local-image>}
CRANE="gcr.io/go-containerregistry/crane:debug@sha256:e78770b31258a3846f878036d9c1f63fbe4c871f9f56990bf77fd95c013e3c1b"
REF=registry:5000/devops-store/test:local
crane() { docker run --rm --network registry-net -v "$CA:/ca.crt:ro" -v "$PWD:/work" -e SSL_CERT_FILE=/ca.crt \
    -e U="$REGISTRY_USER" -e P="$REGISTRY_PASSWORD" --entrypoint sh "$CRANE" -c "$1"; }

docker save "$IMAGE" -o image.tar
echo "== 1. Push from container A (crane, TLS + login)"
PUSHED=$(crane 'crane auth login registry:5000 -u $U -p $P >/dev/null 2>&1 && crane push /work/image.tar '"$REF" 2>/dev/null | tail -1)
echo "pushed: $PUSHED"
rm -f image.tar

echo "== 2. Pull from a separate Docker engine (docker:dind container, CA trusted via certs.d)"
docker rm -f d4-dind >/dev/null 2>&1
docker run -d --privileged --name d4-dind --network registry-net \
    --mount "type=bind,src=$CA,dst=/etc/docker/certs.d/registry:5000/ca.crt,readonly" docker:29-dind >/dev/null
i=0; until docker exec d4-dind docker info >/dev/null 2>&1 || [ $i -ge 30 ]; do i=$((i+1)); sleep 1; done
echo "$REGISTRY_PASSWORD" | docker exec -i d4-dind docker login registry:5000 -u "$REGISTRY_USER" --password-stdin 2>&1 | tail -1
docker exec d4-dind docker pull -q "$REF"
PULLED=$(docker exec d4-dind docker image inspect "$REF" --format '{{index .RepoDigests 0}}')
echo "pulled: $PULLED"
[ -n "$PUSHED" ] && [ "${PUSHED#*@}" = "${PULLED#*@}" ] && echo "DIGEST MATCH: ${PULLED#*@}" || echo "DIGEST MISMATCH"

echo "== 3. Push from the Docker engine container"
docker exec d4-dind docker tag "$REF" registry:5000/devops-store/test:from-docker-engine
docker exec d4-dind docker push -q registry:5000/devops-store/test:from-docker-engine

echo "== 4. Wrong password (expect unauthorized)"
echo "wrong-password" | docker exec -i d4-dind docker login registry:5000 -u "$REGISTRY_USER" --password-stdin 2>&1 | tail -1
docker rm -f d4-dind >/dev/null

echo "== 5. No credentials (expect UNAUTHORIZED)"
crane "crane digest $REF" 2>&1 | tail -1
echo "== 6. Untrusted CA (expect certificate error)"
docker run --rm --network registry-net -e U="$REGISTRY_USER" -e P="$REGISTRY_PASSWORD" --entrypoint sh "$CRANE" \
    -c "crane auth login registry:5000 -u \$U -p \$P >/dev/null 2>&1; crane digest $REF" 2>&1 | tail -1
echo "== 7. Plain HTTP (expect 400: server only speaks TLS)"
docker run --rm --network registry-net --entrypoint sh "$CRANE" -c "wget -qO- http://registry:5000/v2/ 2>&1" | tail -1
