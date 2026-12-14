#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="build/Headwind Bar.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
if [ ! -f build/AppIcon.icns ] || [ render-icon.swift -nt build/AppIcon.icns ] || [ Sources/HeadwindIcon.swift -nt build/AppIcon.icns ]; then
    mkdir -p build/AppIcon.iconset
    swiftc -parse-as-library Sources/HeadwindIcon.swift render-icon.swift -o build/render-icon
    build/render-icon build/icon.png
    for size in 16 32 128 256 512; do
        sips -z "$size" "$size" build/icon.png --out "build/AppIcon.iconset/icon_${size}x${size}.png" >/dev/null
        double=$((size * 2))
        sips -z "$double" "$double" build/icon.png --out "build/AppIcon.iconset/icon_${size}x${size}@2x.png" >/dev/null
    done
    iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns
fi
swiftc -swift-version 5 -O -parse-as-library -target arm64-apple-macosx13.0 \
    Sources/FanProtocol.swift Sources/WindowLayout.swift Sources/ConnectionSearch.swift Sources/FanController.swift Sources/LoginItem.swift Sources/GlobalHotKeys.swift Sources/SpeedToast.swift Sources/HeadwindIcon.swift Sources/HeadwindBarApp.swift \
    -o "$app/Contents/MacOS/HeadwindBar" \
    -framework AppKit -framework SwiftUI -framework Combine -framework CoreBluetooth -framework ServiceManagement -framework Carbon
cp Info.plist "$app/Contents/Info.plist"
cp build/AppIcon.icns "$app/Contents/Resources/HeadwindProfile.icns"
rm -f "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - --identifier it.traininglife.HeadwindBar "$app"
codesign --verify --strict "$app"
file "$app/Contents/MacOS/HeadwindBar"
printf '%s\n' "Built: $app"
