#!/usr/bin/env bash
# Packs the finished Linux version into one file, an AppImage.
#
#   app/linux/appimage/build.sh <folder with the program> <file.AppImage>
#
# GTK and GStreamer are not inside, they come from the system.
set -euo pipefail

bundle="$1" out="$2"
here="$(cd "$(dirname "$0")" && pwd)"
id=de.criby.weltraumschlacht
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

fetch() { # name, address, SHA-256
  curl -fsSL --retry 3 -o "$work/$1" "https://github.com/AppImage/$2"
  echo "$3  $work/$1" | sha256sum --check --quiet
}
fetch tool appimagetool/releases/download/1.9.1/appimagetool-x86_64.AppImage \
  ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0
# The start of every AppImage. It brings its own FUSE library.
fetch runtime type2-runtime/releases/download/20251108/runtime-x86_64 \
  2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d
chmod +x "$work/tool"

dir="$work/AppDir"
cp -r "$bundle" "$dir"
ln -s weltraumschlacht "$dir/AppRun"
cp "$here/$id.desktop" "$dir/"
cp "$here/../../web/icons/Icon-512.png" "$dir/$id.png"
ln -s "$id.png" "$dir/.DirIcon"
icons="$dir/usr/share/icons/hicolor/512x512/apps"
mkdir -p "$icons" "$dir/usr/share/applications"
cp "$dir/$id.png" "$icons/"
cp "$dir/$id.desktop" "$dir/usr/share/applications/"

ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 "$work/tool" --no-appstream \
  --runtime-file "$work/runtime" "$dir" "$out"
chmod +x "$out"
