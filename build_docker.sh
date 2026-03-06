#!/usr/bin/env bash
# Build server binary then Docker image, and optionally push to a registry.
# Usage: ./build_docker.sh [--push] [TAG]
#   TAG defaults to "wrs-server"
#   --push  pushes the image to the registry after building
#
# Example — build and push to ghcr.io:
#   ./build_docker.sh --push ghcr.io/<user>/wrs-server:latest
#
# Example run after build:
#   docker run -d \
#     -v /opt/wrs/saves:/data \
#     -v /etc/letsencrypt/live/wrs.criby.de:/certs:ro \
#     -p 7778:7778 \
#     wrs-server \
#     -- --tls-cert=/certs/fullchain.pem --tls-key=/certs/privkey.pem \
#        --token-expiry=604800 --max-sessions=20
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
    echo "Done. Run with: docker run -p 7777:7777 $TAG"
    echo "To push to a registry: $0 --push <registry/image:tag>"
fi
