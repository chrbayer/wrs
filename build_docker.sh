#!/usr/bin/env bash
# Build server binary then Docker image, and optionally push to a registry.
# Usage: ./build_docker.sh [--push] [TAG]
#   TAG defaults to "chrbayer/wrs-server:latest"
#   --push  pushes the image to the registry after building
#
# Example — build and push to ghcr.io:
#   ./build_docker.sh --push ghcr.io/<user>/wrs-server:latest
#
# Example run after build — the container runs as UID 10001, so both host dirs must belong to 10001:10001
# (privkey.pem 600). Arguments after the image replace the default CMD, hence --log-level=full again:
#   docker run -d \
#     --read-only --tmpfs /tmp --cap-drop=ALL --security-opt no-new-privileges --pids-limit 256 \
#     -v /var/lib/wrs/saves:/data \
#     -v /var/lib/wrs/certs:/certs:ro \
#     -p 7778:7778 \
#     wrs-server \
#     --log-level=full --tls-cert=/certs/fullchain.pem --tls-key=/certs/privkey.pem \
#     --token-expiry=604800 --max-sessions=20
#
# LLM AI players (FUT-37) — the reasoning-free llama-server runs on a SEPARATE LAN machine (not this
# container, not the Docker host). Point the server at it with the CLI flag (127.0.0.1 would be the
# container itself, so this is required, not optional):
#   docker run -d -v /var/lib/wrs/saves:/data -p 7778:7778 wrs-server \
#     --log-level=full --tls-cert=... --tls-key=... \
#     --llm-endpoint=http://192.168.1.50:8001/v1/chat/completions
# Optionally `--llm-grammar-endpoint=http://<other>:8002/...` for a separate grammar instance (else it
# follows --llm-endpoint). Env vars WRS_LLM_ENDPOINT / WRS_LLM_GRAMMAR_ENDPOINT also work (docker run -e);
# the CLI flag wins. The llama-server on that machine must listen on a reachable interface — start it with
# `--host 0.0.0.0` (or its LAN IP); the default `--host 127.0.0.1` is NOT reachable from the container.
set -euo pipefail
DIR="$(dirname "$0")"
PUSH=false
TAG="chrbayer/wrs-server:latest"

for arg in "$@"; do
    if [[ "$arg" == "--push" ]]; then
        PUSH=true
    else
        TAG="$arg"
    fi
done

echo "Building server binary…"
"$DIR/build_server.sh"
echo "Building Docker image: $TAG"
docker build -t "$TAG" "$DIR"

if $PUSH; then
    echo "Pushing image: $TAG"
    docker push "$TAG"
    echo "Done. Pull on VPS with: docker pull $TAG"
else
    echo "Done. Run with: docker run -p 7778:7778 $TAG"
    echo "To push to a registry: $0 --push <registry/image:tag>"
fi
