#!/bin/zsh
# 编译 → 组装 摇奖机.app → 打包 摇奖机.dmg
set -euo pipefail
cd "$(dirname "$0")"
APP="build/摇奖机.app"
rm -rf build/摇奖机.app build/dmg build/icon.iconset && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/icon.iconset

# 图标
swiftc -O icon.swift -o build/mkicon
build/mkicon build/icon1024.png
for sz in 16 32 128 256 512; do
  sips -z $sz $sz build/icon1024.png --out build/icon.iconset/icon_${sz}x${sz}.png >/dev/null
  sips -z $((sz*2)) $((sz*2)) build/icon1024.png --out build/icon.iconset/icon_${sz}x${sz}@2x.png >/dev/null
done
iconutil -c icns build/icon.iconset -o "$APP/Contents/Resources/AppIcon.icns"

# 主程序(arm64 + x86_64 通用)
for arch in arm64 x86_64; do
  swiftc -O -parse-as-library -target $arch-apple-macos14.0 Sources/main.swift -o build/Lottery-$arch
done
lipo -create build/Lottery-arm64 build/Lottery-x86_64 -output "$APP/Contents/MacOS/Lottery"

cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>摇奖机</string>
  <key>CFBundleDisplayName</key><string>摇奖机</string>
  <key>CFBundleExecutable</key><string>Lottery</string>
  <key>CFBundleIdentifier</key><string>local.lottery-machine</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
</dict></plist>
EOF

codesign --force --deep -s - "$APP"

# DMG:只有 ./build.sh dmg 才打包
if [[ "${1:-}" != "dmg" ]]; then echo "OK → $(pwd)/$APP"; exit 0; fi
mkdir -p build/dmg && cp -R "$APP" build/dmg/ && ln -s /Applications build/dmg/Applications
hdiutil create -volname "摇奖机" -srcfolder build/dmg -ov -format UDZO "build/摇奖机.dmg" >/dev/null
echo "OK → $(pwd)/build/摇奖机.dmg"
