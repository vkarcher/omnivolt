#!/bin/bash
# Builds OmniVolt in Release, signed for development, and installs it in ~/Applications for daily use on this Mac.
set -euo pipefail
cd "$(dirname "$0")/.."

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
xcodebuild build -project OmniVolt.xcodeproj -scheme OmniVolt -configuration Release -derivedDataPath "$WORK" -allowProvisioningUpdates -quiet
rm -rf "$HOME/Applications/OmniVolt.app"
ditto "$WORK/Build/Products/Release/OmniVolt.app" "$HOME/Applications/OmniVolt.app"
echo "installed: $HOME/Applications/OmniVolt.app"
