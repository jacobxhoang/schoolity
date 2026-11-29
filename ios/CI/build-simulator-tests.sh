#!/usr/bin/env bash
set -euo pipefail
bash CI/prepare-xcode.sh

xcodebuild build-for-testing -project Schoolity.xcodeproj -scheme Schoolity \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath DerivedData \
  ARCHS="$(uname -m)" CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual
tar -C DerivedData/Build/Products -czf "$RUNNER_TEMP/simulator-tests.tar.gz" .
