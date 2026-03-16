#!/usr/bin/env bash
# Build the Weltraumschlacht Android APK.
#
# Usage:
#   ./build_android.sh            # release build → exports/wrs.apk
#   ./build_android.sh --debug    # debug build   → exports/wrs_debug.apk
#
# Keystore (release only) — set via environment variables:
#   WRS_KEYSTORE_PATH     path to .keystore / .jks file
#   WRS_KEYSTORE_ALIAS    key alias inside the keystore
#   WRS_KEYSTORE_PASS     keystore + key password
#
# If WRS_KEYSTORE_PATH is unset the APK is built unsigned (debug or CI).

set -euo pipefail

DIR="$(dirname "$0")"
PROJECT="$DIR/project.godot"
PRESETS="$DIR/export_presets.cfg"
OUT_DIR="$DIR/exports"
mkdir -p "$OUT_DIR"

DEBUG=false
for arg in "$@"; do
    case "$arg" in
        --debug) DEBUG=true ;;
    esac
done

# ── Extract version from ship_types.gd ───────────────────────────────────────
GAME_VERSION=$(grep -oP 'GAME_VERSION: String = "\K[0-9]+\.[0-9]+\.[0-9]+' "$DIR/scripts/ship_types.gd")
# Convert semver to integer versionCode: major*10000 + minor*100 + patch
IFS='.' read -r VER_MAJOR VER_MINOR VER_PATCH <<< "$GAME_VERSION"
VERSION_CODE=$(( VER_MAJOR * 10000 + VER_MINOR * 100 + VER_PATCH ))
echo "Version: $GAME_VERSION  (code $VERSION_CODE)"

# ── Temporarily point the preset at main.tscn (client scene) ─────────────────
ORIGINAL_SCENE=$(grep 'run/main_scene=' "$PROJECT" | sed 's/run\/main_scene="\(.*\)"/\1/')
restore_scene() { sed -i "s|run/main_scene=.*|run/main_scene=\"$ORIGINAL_SCENE\"|" "$PROJECT"; }
trap restore_scene EXIT

sed -i "s|run/main_scene=.*|run/main_scene=\"res://scenes/main.tscn\"|" "$PROJECT"

# ── Optionally inject keystore into preset (patched in-place, restored later) ─
PRESETS_MODIFIED=false

if ! $DEBUG && [[ -n "${WRS_KEYSTORE_PATH:-}" ]]; then
    ALIAS="${WRS_KEYSTORE_ALIAS:-wrs}"
    PASS="${WRS_KEYSTORE_PASS:-}"

    # Backup original preset
    cp "$PRESETS" "$PRESETS.bak"
    PRESETS_MODIFIED=true

    sed -i \
        -e "s|^keystore/release=.*|keystore/release=\"$WRS_KEYSTORE_PATH\"|" \
        -e "s|^keystore/release_user=.*|keystore/release_user=\"$ALIAS\"|" \
        -e "s|^keystore/release_password=.*|keystore/release_password=\"$PASS\"|" \
        -e "s|^package/signed=.*|package/signed=true|" \
        "$PRESETS"
fi

# ── Inject version into preset ────────────────────────────────────────────────
if ! $PRESETS_MODIFIED; then
    cp "$PRESETS" "$PRESETS.bak"
    PRESETS_MODIFIED=true
fi
sed -i \
    -e "s|^version/code=.*|version/code=$VERSION_CODE|" \
    -e "s|^version/name=.*|version/name=\"$GAME_VERSION\"|" \
    "$PRESETS"

restore_presets() {
    restore_scene
    if $PRESETS_MODIFIED; then
        mv "$PRESETS.bak" "$PRESETS"
    fi
}
trap restore_presets EXIT

# ── Export ────────────────────────────────────────────────────────────────────
if $DEBUG; then
    OUT="$OUT_DIR/wrs_debug.apk"
    echo "Building Android DEBUG APK…"
    godot --headless --export-debug "Android" "$OUT"

    # Sign with the Android debug keystore so the APK can be installed
    DEBUG_KS="${ANDROID_DEBUG_KS:-$HOME/.android/debug.keystore}"
    APKSIGNER=$(find "${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}/build-tools" -name apksigner | sort -V | tail -1)
    if [[ -f "$DEBUG_KS" && -n "$APKSIGNER" ]]; then
        echo "Signing with debug keystore…"
        "$APKSIGNER" sign --ks "$DEBUG_KS" --ks-key-alias androiddebugkey \
            --ks-pass pass:android --key-pass pass:android \
            --out "$OUT" "$OUT"
    else
        echo "Warning: debug keystore or apksigner not found — APK may be unsigned"
    fi
else
    OUT="$OUT_DIR/wrs.apk"
    echo "Building Android RELEASE APK…"
    godot --headless --export-release "Android" "$OUT"

    # If no release keystore was provided, sign with the debug key so the APK
    # can be installed for local testing (release optimisations still apply).
    if [[ -z "${WRS_KEYSTORE_PATH:-}" ]]; then
        DEBUG_KS="${ANDROID_DEBUG_KS:-$HOME/.android/debug.keystore}"
        APKSIGNER=$(find "${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}/build-tools" -name apksigner | sort -V | tail -1)
        if [[ -f "$DEBUG_KS" && -n "$APKSIGNER" ]]; then
            echo "No release keystore set — signing with debug keystore for local testing…"
            "$APKSIGNER" sign --ks "$DEBUG_KS" --ks-key-alias androiddebugkey \
                --ks-pass pass:android --key-pass pass:android \
                --out "$OUT" "$OUT"
        else
            echo "Warning: no release keystore and no debug keystore found — APK will be unsigned"
        fi
    fi
fi

echo "Done: $OUT"

# ── Upload APK to web server (same directory as the web client) ───────────────
DEPLOY_HOST="${WRS_DEPLOY_HOST:-criby.de}"
DEPLOY_USER="${WRS_DEPLOY_USER:-chrbayer}"
DEPLOY_PATH="${WRS_DEPLOY_PATH:-/srv/http/main_ssl/wrs}"
echo "Uploading $(basename "$OUT") to $DEPLOY_USER@$DEPLOY_HOST:$DEPLOY_PATH/ …"
rsync -av "$OUT" "$DEPLOY_USER@$DEPLOY_HOST:$DEPLOY_PATH/"
echo "Available at https://$DEPLOY_HOST/$(basename "$OUT")"
