#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
ARCH="${BLOOM_ARCH:-$(uname -m)}"
case "$ARCH" in arm64|x86_64) ;; *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;; esac
B="$PWD/.build/bloom${BLOOM_ARCH:+-$ARCH}"
A="$B/BudsBloom.app/Contents"
mkdir -p "$A/MacOS" "$A/Resources"
export SDKROOT="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
if [[ "$(swiftc --version)" == *"6.1."* && -d /Library/Developer/CommandLineTools/SDKs/MacOSX15.5.sdk ]]; then
 export SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX15.5.sdk
fi
echo 'import Foundation
extension Bundle { static var module: Bundle { .main } }' > "$B/Resource.swift"
compile() {
 swiftc -swift-version 5 -target "$ARCH-apple-macosx14.0" -sdk "$SDKROOT" -module-cache-path "$B/cache" -package-name HeyBuds -I "$B" -whole-module-optimization "$@"
}
for name in HeyBudsProtocol HeyBudsBluetooth; do
 if [[ "${1:-}" != app && "${1:-}" != quicktest && "${1:-}" != widget ]]; then
 compile -parse-as-library -emit-module -emit-module-path "$B/$name.swiftmodule" -emit-library -static -module-name "$name" Sources/$name/*.swift "$B/Resource.swift" -o "$B/lib$name.a"
 fi
done
cp -R LICENSE THIRD_PARTY_NOTICES.md Licenses "$A/Resources/"
cp Sources/HeyBudsProtocol/Resources/* Sources/HeyBuds/Resources/* "$A/Resources/"
if [[ "${1:-}" == *test ]]; then
 cp Sources/HeyBudsProtocol/Resources/* "$B/"
 compile -parse-as-library scripts/RoseCheck.swift -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker scripts/Bloom.plist -L "$B" -lHeyBudsBluetooth -lHeyBudsProtocol -o "$B/check"
 compile -parse-as-library Sources/HeyBuds/WidgetSnapshot.swift scripts/WidgetCheck.swift -L "$B" -lHeyBudsProtocol -o "$B/widgetcheck"
 "$B/widgetcheck"
 compile -parse-as-library Sources/HeyBuds/WidgetRegistration.swift scripts/RegistrationCheck.swift -o "$B/registrationcheck"
 "$B/registrationcheck"
 compile -parse-as-library Sources/HeyBuds/{SystemAudio,ListeningPolicy,ListeningShortcuts,ListeningTools}.swift scripts/ListeningCheck.swift -L "$B" -lHeyBudsBluetooth -lHeyBudsProtocol -o "$B/listeningcheck"
 "$B/listeningcheck"
 "$B/check" "${2:-}"
 exit
fi
if [[ "${1:-}" != widget ]]; then
swiftc -swift-version 5 -sdk "$SDKROOT" -module-cache-path "$B/cache" "$PWD/scripts/make-icon.swift" -o "$B/make-icon"
"$B/make-icon" "$B/BudsBloom.iconset"
cp "$B/BudsBloom.icns" "$A/Resources/"
compile ${BLOOM_FLAGS:-} -parse-as-library -module-name HeyBuds Sources/HeyBuds/*.swift "$B/Resource.swift" -L "$B" -lHeyBudsBluetooth -lHeyBudsProtocol -o "$A/MacOS/BudsBloom"
fi
cp scripts/Bloom.plist "$A/Info.plist"
W="$A/PlugIns/BudsBloomBattery.appex"
mkdir -p "$W/Contents/MacOS"
cp scripts/BatteryWidget.plist "$W/Contents/Info.plist"
compile -application-extension -Xlinker -e -Xlinker _NSExtensionMain -parse-as-library -module-name BudsBloomBattery Sources/HeyBuds/BloomColors.swift Sources/HeyBuds/WidgetSnapshot.swift Sources/BudsBloomWidget/*.swift -o "$W/Contents/MacOS/BudsBloomBattery"
codesign -s - --force --entitlements scripts/BatteryWidget.entitlements "$W"
codesign -s - --force "$B/BudsBloom.app"
codesign --verify --deep --strict "$B/BudsBloom.app"
touch "$W" "$B/BudsBloom.app"
