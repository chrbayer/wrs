#!/usr/bin/env bash
# Builds one Android APK for each kind of processor, as F-Droid does, and
# publishes them if wanted. How to make a new version: RELEASE.md
#
#   ./build_android.sh            build only, into build/deliver
#   ./build_android.sh --github   also publish as GitHub release v<version>
#
# Signing:
#   WRS_KEYSTORE_PATH    the .jks file
#   WRS_KEYSTORE_PASS    password of the file and the key
#   WRS_KEYSTORE_ALIAS   default: wrs
#
# Without WRS_KEYSTORE_PATH the debug key is used; --github refuses that.
set -euo pipefail

root="$(cd "$(dirname "$0")" && pwd)"
app="$root/app"
fail() { echo "ERROR: $*" >&2; exit 1; }

github=false
for arg in "$@"; do
  case "$arg" in
    --github) github=true ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

full=$(sed -n 's/^version: *//p' "$app/pubspec.yaml" | tr -d '[:space:]')
version="${full%%+*}" code="${full##*+}" tag="v${full%%+*}"
echo "Weltraumschlacht $full"

want=$(tr -d '[:space:]' < "$root/.flutter-version")
have=$(flutter --version --machine 2>/dev/null \
  | sed -n 's/.*"frameworkVersion": *"\([^"]*\)".*/\1/p')

# Everything is checked before the first build.
if $github; then
  [[ -n "${WRS_KEYSTORE_PATH:-}" && -n "${WRS_KEYSTORE_PASS:-}" ]] \
    || fail "WRS_KEYSTORE_PATH and WRS_KEYSTORE_PASS have to be set."
  command -v gh >/dev/null || fail "gh (GitHub CLI) is not installed."
  # F-Droid builds the tagged commit with this very Flutter in this very
  # folder, and only accepts our signature if every byte is the same.
  [[ "$have" == "$want" ]] \
    || fail "Flutter $have is installed, .flutter-version says $want."
  [[ "$root" == /home/chrbayer/wrs ]] \
    || fail "Has to be built in /home/chrbayer/wrs, as F-Droid will do."
  [[ -z "$(git -C "$root" status --porcelain)" ]] \
    || fail "There are changes that are not committed."
  # Otherwise nobody else could build this version.
  git -C "$root/frame" fetch -q origin
  [[ -n "$(git -C "$root/frame" branch -r --contains HEAD)" ]] \
    || fail "The commit of the shared frame in frame/ is not on GitHub yet."
  commit=$(git -C "$root" rev-parse -q --verify "$tag^{commit}" || true)
  [[ -n "$commit" ]] || fail "There is no tag $tag."
  [[ "$(git -C "$root" rev-parse HEAD)" == "$commit" ]] || fail "HEAD is not $tag."
  git -C "$root" ls-remote --exit-code --tags origin "refs/tags/$tag" >/dev/null \
    || fail "$tag is not on GitHub yet: git push origin $tag"
elif [[ "$have" != "$want" ]]; then
  echo "WARNING: Flutter $have is installed, .flutter-version says $want." >&2
fi
if [[ -n "${WRS_KEYSTORE_PATH:-}" ]]; then
  [[ -f "$WRS_KEYSTORE_PATH" ]] || fail "No such file: $WRS_KEYSTORE_PATH"
  # Tells a wrong password now instead of after minutes.
  export WRS_KEYSTORE_PASS="${WRS_KEYSTORE_PASS:-}"
  keytool -list -keystore "$WRS_KEYSTORE_PATH" \
    -alias "${WRS_KEYSTORE_ALIAS:-wrs}" \
    -storepass:env WRS_KEYSTORE_PASS >/dev/null 2>&1 \
    || fail "The password or the alias is wrong."
  properties="$app/android/key.properties"
  trap 'rm -f "$properties"' EXIT
  (
    umask 077
    # Backslashes mean something in this format.
    password="${WRS_KEYSTORE_PASS//\\/\\\\}"
    printf 'storeFile=%s\nstorePassword=%s\nkeyPassword=%s\nkeyAlias=%s\n' \
      "$WRS_KEYSTORE_PATH" "$password" "$password" \
      "${WRS_KEYSTORE_ALIAS:-wrs}" > "$properties"
  )
fi

# As for F-Droid, where the packages lie in the project to be scanned.
export PUB_CACHE="$root/.pub-cache"
cd "$app"
flutter pub get --enforce-lockfile >/dev/null
out="$root/build/deliver"
mkdir -p "$out"
signer=$(find "${ANDROID_HOME:-$HOME/Android/Sdk}/build-tools" -mindepth 2 \
  -maxdepth 2 -name apksigner | sort -V | tail -1)
[[ -n "$signer" ]] || fail "apksigner was not found."
# Or Gradle may pack old texts and licenses again.
rm -rf "$root/app/build/app/intermediates/flutter"
files=()
for pair in armeabi-v7a:android-arm arm64-v8a:android-arm64 x86_64:android-x64; do
  abi="${pair%%:*}"
  flutter build apk --release --split-per-abi --target-platform="${pair##*:}"
  file="$out/wrs-$version-$abi.apk"
  cp -f "build/app/outputs/flutter-apk/app-$abi-release.apk" "$file"
  by=$("$signer" verify --print-certs "$file" 2>/dev/null)
  echo "$(basename "$file"): $(sed -n 's/.*certificate DN: //p' <<< "$by" | head -1)"
  if [[ -n "${WRS_KEYSTORE_PATH:-}" && "$by" == *'Android Debug'* ]]; then
    fail "$(basename "$file") is signed with the debug key."
  fi
  files+=("$file")
done
sed -n 's/.*SHA-256 digest: /Key: /p' <<< "$by" | head -1
# Flutter names its own folder, seen from app/.
printf '\nDone:\n'
printf '  %s\n' "${files[@]}"

$github || exit 0
cd "$root"
if ! gh release view "$tag" >/dev/null 2>&1; then
  gh release create "$tag" --verify-tag --title "Weltraumschlacht $version" \
    --notes-file "$root/fastlane/metadata/android/en-US/changelogs/${code}1.txt"
fi
# Never replaces anything: F-Droid compares with these very files.
gh release upload "$tag" "${files[@]}"
gh release view "$tag" --json url -q .url
