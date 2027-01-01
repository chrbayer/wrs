#!/usr/bin/env bash
# Runs everything that has to be fine before a commit, at the same time where
# possible. Exit code 1 if anything failed.
set -u
cd "$(dirname "$0")"
logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT
[ -e frame/pubspec.yaml ] || {
  echo "The shared frame is missing: git submodule update --init" >&2
  exit 1
}
flutter pub get >"$logs/get" 2>&1 || { cat "$logs/get"; exit 1; }

run() { # name, folder, command...
  local name=$1 folder=$2
  shift 2
  (cd "$folder" && timeout 180 "$@") >"$logs/$name" 2>&1
  echo $? >"$logs/$name.code"
}
run format . dart format --output=none --set-exit-if-changed app/lib app/test app/tool packages server &
run analyze . flutter analyze --no-pub &
run core packages/wrs_core dart test -r failures-only &
run core-web packages/wrs_core dart test -p node -r failures-only &
run ai packages/wrs_ai dart test -r failures-only &
run protocol packages/wrs_protocol dart test -r failures-only &
run server server dart test -r failures-only &
run app app flutter test --no-pub --timeout 40s -r failures-only &
wait

failed=0
for name in format analyze core core-web ai protocol server app; do
  if [ "$(cat "$logs/$name.code")" = 0 ]; then
    echo "ok      $name"
  else
    echo "FAILED  $name"
    tail -60 "$logs/$name"
    failed=1
  fi
done
exit $failed
