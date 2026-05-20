#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="mjig"
BUNDLE_ID="com.local.mjig"
APP_BUNDLE="build/${APP_NAME}.app"
BIN_DIR="build/bin"
BIN_PATH="${BIN_DIR}/${APP_NAME}"
TARGET="arm64-apple-macos13.0"

mkdir -p "$BIN_DIR" "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

echo ">> Compiling..."
swiftc -O \
    -target "$TARGET" \
    -parse-as-library \
    Sources/mjig/*.swift \
    -framework SwiftUI \
    -framework AppKit \
    -framework Combine \
    -framework CoreGraphics \
    -framework IOKit \
    -framework ServiceManagement \
    -framework ApplicationServices \
    -o "$BIN_PATH"

echo ">> Assembling $APP_BUNDLE ..."
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>          <string>${BUNDLE_ID}</string>
    <key>CFBundleName</key>                <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>         <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>          <string>${APP_NAME}</string>
    <key>CFBundleShortVersionString</key>  <string>1.0</string>
    <key>CFBundleVersion</key>             <string>1</string>
    <key>CFBundlePackageType</key>         <string>APPL</string>
    <key>LSMinimumSystemVersion</key>      <string>13.0</string>
    <key>LSUIElement</key>                 <true/>
    <key>NSHighResolutionCapable</key>     <true/>
    <key>NSAccessibilityUsageDescription</key>
        <string>mjig needs Accessibility permission to post mouse-move events.</string>
</dict>
</plist>
EOF

printf 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"

# Ad-hoc sign so SMAppService and TCC behave on modern macOS.
echo ">> Ad-hoc signing..."
codesign --force --sign - --timestamp=none "$APP_BUNDLE"

echo
echo "Built: $APP_BUNDLE"
echo
echo "Install with:"
echo "  cp -R $APP_BUNDLE /Applications/"
echo "Then open with:"
echo "  open /Applications/${APP_NAME}.app"
