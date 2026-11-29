#!/usr/bin/env bash
set -euo pipefail

suite=$1
log=$2
shift 2
result="TestResults/$suite.xcresult"

xcodebuild test-without-building -xctestrun "$XCTESTRUN" \
  -destination "platform=iOS Simulator,id=$SIMULATOR_ID" \
  -resultBundlePath "$result" -parallel-testing-enabled NO \
  "$@" | tee "build/$log.log"

xcrun xcresulttool get test-results summary --path "$result" --format json |
  python3 -c 'import json, sys
data = json.load(sys.stdin)
passed = data.get("passedTests", 0)
print(f"{sys.argv[1]}: {passed} tests passed.")
if not passed:
    raise SystemExit("Xcode reported no passing tests in the requested suite.")
' "$suite"
