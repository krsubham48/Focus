#!/bin/bash
# Builds Focus for TestFlight and the App Store.
#   scripts/testflight.sh            a signed package in build/export, nothing sent
#   scripts/testflight.sh --upload   the same, sent to App Store Connect
set -euo pipefail
cd "$(dirname "$0")/.."

team=$(sed -n 's/^DEVELOPMENT_TEAM *= *\([A-Z0-9]*\).*/\1/p' Config/Local.xcconfig)
[ -n "$team" ] || { echo "Put DEVELOPMENT_TEAM in Config/Local.xcconfig first." >&2; exit 1; }
destination=export
[ "${1:-}" = "--upload" ] && destination=upload
# Every upload needs a higher build number than the last; the time gives one.
build=$(date +%Y%m%d%H%M)

xcodegen generate --quiet
xcodebuild -project Focus.xcodeproj -scheme Focus -destination 'generic/platform=iOS' \
  -derivedDataPath build -archivePath build/Focus.xcarchive -allowProvisioningUpdates \
  CURRENT_PROJECT_VERSION="$build" archive 2>&1 | xcbeautify --quieter

cat > build/ExportOptions.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>$destination</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>$team</string>
</dict></plist>
PLIST

rm -rf build/export
if ! xcodebuild -exportArchive -archivePath build/Focus.xcarchive -exportOptionsPlist build/ExportOptions.plist \
  -exportPath build/export -allowProvisioningUpdates > build/export.log 2>&1; then
  grep -iE "error" build/export.log | head -20
  echo "Failed; the full log is build/export.log" >&2
  exit 1
fi
echo "Build $build: $destination succeeded."
