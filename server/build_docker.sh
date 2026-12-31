#!/usr/bin/env bash
# Builds the server with the web app and packs both into a Docker image.
# Usage: server/build_docker.sh [--push] [TAG]
#   TAG     defaults to chrbayer/wrs-server:flutter
#   --push  also uploads the image to its registry
# The tag "latest" still belongs to the server of the Godot version.
# How to run it: docs/server.md
set -euo pipefail

cd "$(dirname "$0")/.."
tag=chrbayer/wrs-server:flutter
push=false
for arg in "$@"; do
  case "$arg" in
    --push) push=true ;;
    -*) echo "Unknown option: $arg" >&2; exit 64 ;;
    *) tag="$arg" ;;
  esac
done

context=build/docker
rm -rf "$context"
mkdir -p "$context"

(cd server && dart build cli --target bin/server.dart --output "../$context/dart")
mv "$context/dart/bundle" "$context/server"
rm -rf "$context/dart"

# Without the option, browsers would load files from Google's servers.
(cd app && flutter build web --release --no-web-resources-cdn)
cp -r app/build/web "$context/web"

docker build -f server/Dockerfile -t "$tag" "$context"
if $push; then docker push "$tag"; fi
echo "Done: $tag"
