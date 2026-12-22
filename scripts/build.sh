#!/bin/zsh
# Build, sign and package Ellide.app.  Usage: scripts/build.sh [release|debug]
# Settings (environment, or a git-ignored local.env in the project folder):
#   ELLIDE_BUILD_DIR  build folder (default: .build)
#   ELLIDE_SIGN_ID    code signing identity (default: ad-hoc)
# Keep one identity across updates: with ad-hoc signing macOS may ask users for access again.
set -e
R=${0:a:h:h}; [ -f $R/local.env ] && source $R/local.env
B=${ELLIDE_BUILD_DIR:-$R/.build}; ID=${ELLIDE_SIGN_ID:--}; C=${1:-release}; V=$(<$R/VERSION)
# Release builds run on both Apple silicon and Intel; debug builds only on this Mac.
ARCHS=(--arch arm64 --arch x86_64); [ $C = debug ] && ARCHS=(--arch $(uname -m))
swift build --package-path $R --scratch-path $B -c $C $ARCHS
BIN=$(swift build --package-path $R --scratch-path $B -c $C $ARCHS --show-bin-path)
A=$B/dist/$C/Ellide.app; rm -rf "${B:?}/dist/$C/Ellide.app"; mkdir -p $A/Contents/MacOS $A/Contents/Resources
cp $BIN/Ellide $A/Contents/MacOS/; [ $C = release ] && strip -S -x $A/Contents/MacOS/Ellide  # drop debug info: it holds this Mac’s folder paths
cp -R $R/Resources/*.lproj $R/Resources/AppIcon.icns $A/Contents/Resources/
cat > $A/Contents/Info.plist <<X
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Ellide</string><key>CFBundleIdentifier</key><string>com.ellapuede.ellide</string>
<key>CFBundleName</key><string>Ellide</string><key>CFBundleDisplayName</key><string>Ellide</string><key>LSHasLocalizedDisplayName</key><true/>
<key>CFBundleIconFile</key><string>AppIcon</string><key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleDevelopmentRegion</key><string>en</string><key>CFBundleLocalizations</key><array><string>en</string><string>zh-Hans</string></array>
<key>CFBundleShortVersionString</key><string>$V</string><key>CFBundleVersion</key><string>$V</string>
<key>LSApplicationCategoryType</key><string>public.app-category.utilities</string><key>NSHumanReadableCopyright</key><string>© 2026 EllaPuede. GPL-3.0.</string>
<key>LSMinimumSystemVersion</key><string>15.0</string><key>LSUIElement</key><true/><key>NSHighResolutionCapable</key><true/>
</dict></plist>
X
codesign -f -s "$ID" --options runtime $A 2>&1 | grep -v 'replacing existing' || true; codesign --verify --strict $A; echo "Built $A"
