#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
test "$(uname -sm)" = 'Darwin arm64' || { echo 'Apple Silicon macOS is required.'; exit 1; }
bash scripts/prepare-mpv-macos.sh
mkdir -p .tools/downloads .tools/ffmpeg/bin .tools/ffmpeg/licenses
base=https://ffmpeg.martin-riedl.de/download/macos/arm64/1795207104_9.1
stage=$(mktemp -d "$PWD/.tools/ffmpeg/prepare.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
for tool in ffmpeg ffprobe; do
  case "$tool" in
    ffmpeg) hash=1f66e9a690a7f1c9e60b012379f8869c11818d1797f45b21dbb2f2564ba61ae1 ;;
    ffprobe) hash=6ef2df5f575042923a28537ab37adf936f28bf3e7b85de23a1447ed447ec1dbd ;;
  esac
  archive=".tools/downloads/$tool-9.1-macos-arm64.zip"
  if [ ! -f "$archive" ]; then
    curl -fLsS "$base/$tool.zip" -o "$stage/$tool.zip"
    echo "$hash  $stage/$tool.zip" | shasum -a 256 -c -
    mv "$stage/$tool.zip" "$archive"
  fi
  echo "$hash  $archive" | shasum -a 256 -c -
  unzip -p "$archive" "$tool" > "$stage/$tool"
  chmod 755 "$stage/$tool"
  codesign --verify --strict "$stage/$tool"
done
curl -fsSL https://raw.githubusercontent.com/FFmpeg/FFmpeg/n9.1/COPYING.GPLv3 -o "$stage/COPYING.GPLv3"
echo "8ceb4b9ee5adedde47b31e975c1d90c73ad27b6b165a1dcd80c7c545eb65b903  $stage/COPYING.GPLv3" | shasum -a 256 -c -
mv "$stage/ffmpeg" "$stage/ffprobe" .tools/ffmpeg/bin/
mv "$stage/COPYING.GPLv3" .tools/ffmpeg/licenses/
.tools/ffmpeg/bin/ffmpeg -version > .tools/ffmpeg/licenses/build-configuration.txt
.tools/ffmpeg/bin/ffmpeg -L > .tools/ffmpeg/licenses/license.txt 2>&1
printf '%s\n' "$base" 'FFmpeg source: https://github.com/FFmpeg/FFmpeg/tree/n9.1' \
  'Build recipes: https://git.martin-riedl.de/ffmpeg/build-script' \
  > .tools/ffmpeg/licenses/source.txt
