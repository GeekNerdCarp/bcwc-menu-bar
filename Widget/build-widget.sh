#!/bin/sh
# Builds the BCWC desktop widget (a WidgetKit extension) and puts it in the given app bundle at
# Contents/PlugIns/BCWCWidget.appex. Called by build-app.sh before signing; build-app.sh signs it.
# Usage: Widget/build-widget.sh "BCWC Menu Bar.app"
set -e
APP="$1"
DIR="$(cd "$(dirname "$0")" && pwd)"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$APP/Contents/Info.plist")
APPEX="$APP/Contents/PlugIns/BCWCWidget.appex"
# The SDK keys Xcode writes; macOS skips widget extensions that lack them.
SDK_VERSION=$(xcrun --sdk macosx --show-sdk-version)
SDK_BUILD=$(xcrun --sdk macosx --show-sdk-build-version)
XCODE_BUILD=$(xcodebuild -version | awk '/Build version/ {print $3}')
OS_BUILD=$(sw_vers -buildVersion)
rm -rf "$APPEX"
mkdir -p "$APPEX/Contents/MacOS"
xcrun swiftc -O -parse-as-library -application-extension \
    -target "$(uname -m)-apple-macos14.0" \
    -module-name BCWCWidget \
    -Xlinker -e -Xlinker _NSExtensionMain \
    "$DIR/BCWCWidget.swift" "$DIR/WidgetData.swift" "$DIR/WidgetViews.swift" \
    -o "$APPEX/Contents/MacOS/BCWCWidget"
cat > "$APPEX/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>BCWCWidget</string>
    <key>CFBundleDisplayName</key><string>BCWC Weather</string>
    <key>CFBundleExecutable</key><string>BCWCWidget</string>
    <key>CFBundleIdentifier</key><string>cloud.bcwc.menubar.widget</string>
    <key>CFBundlePackageType</key><string>XPC!</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$BUILD</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleSupportedPlatforms</key><array><string>MacOSX</string></array>
    <key>BuildMachineOSBuild</key><string>$OS_BUILD</string>
    <key>DTCompiler</key><string>com.apple.compilers.llvm.clang.1_0</string>
    <key>DTPlatformName</key><string>macosx</string>
    <key>DTPlatformVersion</key><string>$SDK_VERSION</string>
    <key>DTPlatformBuild</key><string>$SDK_BUILD</string>
    <key>DTSDKName</key><string>macosx$SDK_VERSION</string>
    <key>DTSDKBuild</key><string>$SDK_BUILD</string>
    <key>DTXcodeBuild</key><string>$XCODE_BUILD</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSExtension</key>
    <dict>
        <key>NSExtensionPointIdentifier</key><string>com.apple.widgetkit-extension</string>
    </dict>
</dict>
</plist>
PLIST
echo "Built $APPEX"
