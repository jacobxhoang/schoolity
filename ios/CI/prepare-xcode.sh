#!/usr/bin/env bash
set -euo pipefail
source CI/select-xcode.sh
# The checked-in Xcode project opens the app. CI generates the project with
# both XCTest schemes/targets from project.yml.
if ! command -v xcodegen >/dev/null; then
  HOMEBREW_NO_AUTO_UPDATE=1 brew install xcodegen
fi
xcodegen generate --spec project.yml
