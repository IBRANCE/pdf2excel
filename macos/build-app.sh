#!/usr/bin/env bash
# 构建 macOS 应用「格式转换工具.app」：纯 Blood 单进程应用（7 种格式互转，不依赖第三方转换引擎）
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/macos/build"
APP_NAME="格式转换工具"
APP_DIR="$ROOT_DIR/$APP_NAME.app"
CONTENTS="$APP_DIR/Contents"

export PATH="$HOME/.blood/bin:/opt/homebrew/bin:$PATH"

echo "==> 1/3 编译纯 Blood 多格式转换与原生 GUI 二进制"
mkdir -p "$BUILD_DIR"
cd "$ROOT_DIR"
blood check
blood test
blood build -o "$BUILD_DIR/pdf2excel"

rm -rf "$APP_DIR"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"
cp "$BUILD_DIR/pdf2excel" "$CONTENTS/MacOS/pdf2excel"
chmod +x "$CONTENTS/MacOS/pdf2excel"

echo "==> 2/3 生成图标与 Info.plist"
MASTER_PNG="$BUILD_DIR/icon_1024.png"
ICONSET="$BUILD_DIR/AppIcon.iconset"
python3 "$ROOT_DIR/macos/make_icon.py" "$MASTER_PNG"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for sz in 16 32 128 256 512; do
  sips -z "$sz" "$sz" "$MASTER_PNG" --out "$ICONSET/icon_${sz}x${sz}.png" >/dev/null
  dbl=$((sz * 2))
  sips -z "$dbl" "$dbl" "$MASTER_PNG" --out "$ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$CONTENTS/Resources/AppIcon.icns"
printf 'APPL????' > "$CONTENTS/PkgInfo"

cat > "$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>格式转换工具</string>
    <key>CFBundleExecutable</key>
    <string>pdf2excel</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.blood.formatconverter</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>格式转换工具</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>PDF Document</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSItemContentTypes</key>
            <array><string>com.adobe.pdf</string></array>
            <key>CFBundleTypeExtensions</key>
            <array><string>pdf</string></array>
        </dict>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Office &amp; Text Documents</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>org.openxmlformats.wordprocessingml.document</string>
                <string>org.openxmlformats.spreadsheetml.sheet</string>
                <string>public.comma-separated-values-text</string>
                <string>public.json</string>
                <string>net.daringfireball.markdown</string>
                <string>public.plain-text</string>
            </array>
            <key>CFBundleTypeExtensions</key>
            <array><string>docx</string><string>xlsx</string><string>csv</string><string>json</string><string>md</string><string>txt</string></array>
        </dict>
    </array>
</dict>
</plist>
PLIST

echo "==> 3/3 Ad-hoc 签名并注册 LaunchServices"
codesign --force --sign - --timestamp=none "$CONTENTS/MacOS/pdf2excel"
codesign --force --sign - --timestamp=none "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"
/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister -f "$APP_DIR" 2>/dev/null || true

echo "完成：$APP_DIR"
