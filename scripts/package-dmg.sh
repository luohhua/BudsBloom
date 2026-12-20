#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export BLOOM_ARCH="${1:?Usage: package-dmg.sh arm64 or x86_64}"
bash scripts/build.sh
app=".build/bloom-$BLOOM_ARCH/BudsBloom.app"
for binary in MacOS/BudsBloom PlugIns/BudsBloomBattery.appex/Contents/MacOS/BudsBloomBattery; do
  test "$(lipo -archs "$app/Contents/$binary")" = "$BLOOM_ARCH"
done
if [[ "$BLOOM_ARCH" == "$(uname -m)" ]]; then
  bash scripts/bloom.sh quicktest
fi
mkdir -p .build/dist
stage=$(mktemp -d "$PWD/.build/stage.XXXXXX")
trap 'rm -rf "$stage"' EXIT
ditto "$app" "$stage/BudsBloom.app"
codesign --verify --strict --deep "$stage/BudsBloom.app"
ln -s /Applications "$stage/Applications"
dmg=".build/dist/BudsBloom-$BLOOM_ARCH.dmg"
hdiutil create -ov -quiet -format UDZO -volname BudsBloom -srcfolder "$stage" "$dmg"
hdiutil verify "$dmg"
