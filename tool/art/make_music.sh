#!/usr/bin/env bash
# Makes the music of the start page from any recording:
#   tool/art/make_music.sh <file>
# The app plays it as soon as the files are there. It goes round without a
# gap, so the end of the recording has to lead into its beginning.
set -euo pipefail
source=$(realpath "$1")
cd "$(dirname "$0")/../.."
make() {
  # As loud as the music of Fogfront, and without the name of its maker.
  ffmpeg -v error -y -i "$source" -af "volume=${gain}dB" -vn -ar 44100 \
    -map_metadata -1 -fflags +bitexact -flags:a +bitexact "$@"
}
loud=$(ffmpeg -hide_banner -i "$source" -af ebur128 -f null - 2>&1 |
  awk '/^ +I:/ { value = $2 } END { print value }')
gain=$(awk -v loud="$loud" 'BEGIN { print -20 - loud }')
make -c:a libvorbis -q:a 4 app/assets/music/ogg/title.ogg
make -c:a libmp3lame -q:a 4 app/assets/music/mp3/title.mp3
ls -l app/assets/music/*/title.*
