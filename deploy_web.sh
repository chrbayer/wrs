#!/usr/bin/env bash
# Deploy the Weltraumschlacht Web client to wrs.criby.de.
#
# Usage:
#   ./deploy_web.sh [--no-build]
#
# Configuration — override via environment variables:
#   WRS_DEPLOY_HOST   SSH host        (default: wrs.criby.de)
#   WRS_DEPLOY_USER   SSH user        (default: deploy)
#   WRS_DEPLOY_PATH   Remote web root (default: /var/www/wrs)
#
# Requirements on the server (Apache virtual host for wrs.criby.de):
#
#   <VirtualHost *:443>
#     ServerName wrs.criby.de
#     DocumentRoot /var/www/wrs
#     <Directory /var/www/wrs>
#         Options -Indexes
#         Header always set Cross-Origin-Opener-Policy  "same-origin"
#         Header always set Cross-Origin-Embedder-Policy "require-corp"
#     </Directory>
#     # ... SSL config (certbot / Let's Encrypt) ...
#   </VirtualHost>
#
# Enable mod_headers if not already active:
#   a2enmod headers && systemctl reload apache2

set -euo pipefail

DIR="$(dirname "$0")"
HOST="${WRS_DEPLOY_HOST:-criby.de}"
USER="${WRS_DEPLOY_USER:-chrbayer}"
REMOTE_PATH="${WRS_DEPLOY_PATH:-/srv/http/main_ssl/wrs}"

BUILD=true
for arg in "$@"; do
    [[ "$arg" == "--no-build" ]] && BUILD=false
done

if $BUILD; then
    echo "Building Web release…"
    "$DIR/build_web.sh"
fi

echo "Deploying to $USER@$HOST:$REMOTE_PATH …"
rsync -az --delete --info=progress2 \
    "$DIR/exports/web/" \
    "$USER@$HOST:$REMOTE_PATH/"

echo "Done. Live at https://$HOST/"
