#!/bin/bash
# UI tests. Screenshots are kept in build/ui.xcresult.
set -euo pipefail
cd "$(dirname "$0")/.."
xcodegen generate --quiet
# By id, because a second simulator with the same name makes the name ambiguous.
device=$(xcrun simctl list devices available | grep -E '^ +iPhone 17 \(' | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
xcrun simctl bootstatus "$device" -b >/dev/null
rm -rf build/ui.xcresult
xcodebuild -project Focus.xcodeproj -scheme Focus -destination "platform=iOS Simulator,id=$device" \
  -derivedDataPath build -resultBundlePath build/ui.xcresult -parallel-testing-enabled NO \
  ${1:+-only-testing:FocusUITests/FlowUITests/$1} test 2>&1 | xcbeautify --quieter
