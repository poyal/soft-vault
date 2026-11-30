#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=1.5.2
hash=59f72c0ce3d70f929ced4e4343124705db55fb2aa1acf46d7c8dd1e5b7134b17
assets="$PWD/.tools/downloads"
plugin="$PWD/packages/media_kit_libs_macos_video/macos"
mkdir -p "$assets" "$plugin/Frameworks/.symlinks/mpv"
stage=$(mktemp -d "$PWD/.tools/mpv.XXXXXXXX")
mount="$stage/volume"
mounted=false
cleanup() {
  if $mounted; then hdiutil detach "$mount" >/dev/null || return 1; fi
  rm -rf -- "$stage"
}
trap cleanup EXIT
image="$assets/IINA.v$version.dmg"
if [[ ! -f "$image" ]]; then
  curl -fLsS "https://github.com/iina/iina/releases/download/v$version/IINA.v$version.dmg" -o "$stage/iina.dmg"
  echo "$hash  $stage/iina.dmg" | shasum -a 256 -c -
  mv "$stage/iina.dmg" "$image"
fi
echo "$hash  $image" | shasum -a 256 -c -
mkdir "$mount"
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$image" >/dev/null
mounted=true
codesign --verify --deep --strict "$mount/IINA.app"
python3 scripts/bundle-mpv-macos.py "$mount/IINA.app/Contents/Frameworks" "$stage/Mpv.framework"
dest="$plugin/Frameworks/Mpv.framework"
if [[ -e "$dest" || -L "$dest" ]]; then mv "$dest" "$stage/previous.framework"; fi
if ! mv "$stage/Mpv.framework" "$dest"; then
  if [[ -e "$stage/previous.framework" ]]; then mv "$stage/previous.framework" "$dest"; fi
  exit 1
fi
# media_kit_video's Podspec uses this search path when linking the renderer.
ln -sfn ../.. "$plugin/Frameworks/.symlinks/mpv/macos"
