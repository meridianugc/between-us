#!/bin/zsh
# Archive Between Us and upload it to TestFlight.
# Usage: scripts/testflight.sh [TEAM_ID]
# Needs: Xcode signed in (Settings > Accounts) with the paid team, xcodegen (brew install xcodegen),
# and the app created in App Store Connect with bundle ID com.meridianugc.betweenus.
set -euo pipefail
cd "$(dirname "$0")/.."
TEAM="${1:-H8R2FJ8W2N}"
xcodegen generate >/dev/null
rm -rf build/BetweenUs.xcarchive build/export
xcodebuild -project BetweenUs.xcodeproj -scheme BetweenUs -configuration Release \
  -destination 'generic/platform=iOS' -archivePath build/BetweenUs.xcarchive \
  DEVELOPMENT_TEAM="$TEAM" -allowProvisioningUpdates archive
xcodebuild -exportArchive -archivePath build/BetweenUs.xcarchive -exportPath build/export \
  -exportOptionsPlist scripts/ExportOptions.plist DEVELOPMENT_TEAM="$TEAM" -allowProvisioningUpdates
echo "Uploaded. It shows up in TestFlight after Apple finishes processing (usually 5 to 30 minutes)."
