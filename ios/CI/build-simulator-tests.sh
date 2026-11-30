#!/usr/bin/env bash
set -euo pipefail

xcodebuild build-for-testing -project Schoolity.xcodeproj -scheme Schoolity \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath DerivedData \
  -enableCodeCoverage "${CI_TEST_COVERAGE:-NO}" COMPILER_INDEX_STORE_ENABLE=NO \
  ARCHS="$(uname -m)" CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual
tar -C DerivedData/Build/Products -czf "$RUNNER_TEMP/simulator-tests.tar.gz" .
