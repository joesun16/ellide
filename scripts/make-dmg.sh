#!/bin/zsh
# Build a release and pack it into dist/Ellide-<version>.dmg.  Usage: scripts/make-dmg.sh
# Optional: ELLIDE_NOTARY_PROFILE, a `notarytool store-credentials` profile. Needs a Developer ID signature.
set -e
R=${0:a:h:h}; [ -f $R/local.env ] && source $R/local.env
B=${ELLIDE_BUILD_DIR:-$R/.build}; V=$(<$R/VERSION); D=$B/dist/Ellide-$V.dmg; T=$(mktemp -d)
$R/scripts/build.sh release
cp -R $B/dist/release/Ellide.app $T/; ln -s /Applications $T/Applications; cp $R/Resources/INSTALL.txt "$T/安装说明 Install.txt"
rm -f $D; hdiutil create -quiet -volname "Ellide $V" -srcfolder $T -fs APFS -format ULFO $D; rm -rf "${T:?}"
hdiutil verify -quiet $D
if [ -n "$ELLIDE_NOTARY_PROFILE" ]; then xcrun notarytool submit $D --keychain-profile "$ELLIDE_NOTARY_PROFILE" --wait; xcrun stapler staple $D; fi
echo "Built $D"; shasum -a 256 $D
