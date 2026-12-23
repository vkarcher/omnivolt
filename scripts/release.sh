#!/bin/bash
# Builds OmniVolt.dmg: Developer ID archive and disk image, notarized and stapled when NOTARY_PROFILE names a notarytool keychain profile.
# Usage: NOTARY_PROFILE=<profile> scripts/release.sh. Without it the image is only signed, which is enough to check the build.
set -euo pipefail
cd "$(dirname "$0")/.."

TEAM_ID=A7Y33JZHW5
IDENTITY=$(security find-identity -v -p codesigning | awk -v team="($TEAM_ID)" '/Developer ID Application/ && index($0, team) { print $2; exit }')
[ -n "$IDENTITY" ] || { echo "no Developer ID Application certificate for team $TEAM_ID" >&2; exit 1; }

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
PROJECT=(-project OmniVolt.xcodeproj -scheme OmniVolt -derivedDataPath "$WORK/DerivedData" -allowProvisioningUpdates -quiet)

xcodebuild archive "${PROJECT[@]}" -configuration Release -archivePath "$WORK/OmniVolt.xcarchive"
cat > "$WORK/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>developer-id</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>$TEAM_ID</string>
</dict>
</plist>
PLIST
xcodebuild -exportArchive -archivePath "$WORK/OmniVolt.xcarchive" -exportOptionsPlist "$WORK/ExportOptions.plist" \
  -exportPath "$WORK/export" -allowProvisioningUpdates -quiet

# The disk image holds the app next to a link to Applications, so installing is one drag.
mkdir -p "$WORK/image/.background"
ditto "$WORK/export/OmniVolt.app" "$WORK/image/OmniVolt.app"
ln -s /Applications "$WORK/image/Applications"
cp scripts/dmg/background.tiff "$WORK/image/.background/background.tiff"
hdiutil create -quiet -volname OmniVolt -srcfolder "$WORK/image" -fs HFS+ -format UDRW -ov "$WORK/OmniVolt-rw.dmg"

# Finder stores the window layout in the image's .DS_Store, so the image is styled while mounted.
[ ! -e /Volumes/OmniVolt ] || { echo "eject the volume named OmniVolt first" >&2; exit 1; }
hdiutil attach -quiet -readwrite -noverify -noautoopen "$WORK/OmniVolt-rw.dmg"
osascript <<'APPLESCRIPT'
tell application "Finder"
  tell disk "OmniVolt"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set pathbar visible of container window to false
    set bounds of container window to {200, 120, 840, 548}
    set options to icon view options of container window
    set arrangement of options to not arranged
    set icon size of options to 112
    set text size of options to 13
    set background picture of options to file ".background:background.tiff"
    set position of item "OmniVolt.app" of container window to {170, 200}
    set position of item "Applications" of container window to {470, 200}
    set extension hidden of item "OmniVolt.app" to true
    update without registering applications
    delay 2
    close
  end tell
end tell
APPLESCRIPT
rm -rf /Volumes/OmniVolt/.fseventsd
# Copied after the Finder pass, which drops it; the custom icon flag makes Finder show it for the mounted image.
cp "$WORK/export/OmniVolt.app/Contents/Resources/AppIcon.icns" /Volumes/OmniVolt/.VolumeIcon.icns
SetFile -a C /Volumes/OmniVolt
sync
hdiutil detach -quiet /Volumes/OmniVolt
hdiutil convert -quiet "$WORK/OmniVolt-rw.dmg" -format UDZO -o "$WORK/OmniVolt.dmg"
codesign --sign "$IDENTITY" --timestamp "$WORK/OmniVolt.dmg"

if [ -n "${NOTARY_PROFILE:-}" ]; then
  # Notarizing the disk image also covers the app inside it.
  xcrun notarytool submit "$WORK/OmniVolt.dmg" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$WORK/OmniVolt.dmg"
fi
mv -f "$WORK/OmniVolt.dmg" OmniVolt.dmg
echo "built: OmniVolt.dmg${NOTARY_PROFILE:+ (notarized)}"
