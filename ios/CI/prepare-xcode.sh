#!/usr/bin/env bash
set -euo pipefail
if [[ -z "${DEVELOPER_DIR:-}" ]]; then
  source CI/select-xcode.sh
fi

# Keep the generator and its presets together, including on clean hosted runners.
version=2.48.0
checksum=620c9f0dc10849f94728ab5df52d225ebab8187439dd6fee1925e59e80dff892
directory=$(mktemp -d)
trap 'rm -rf "$directory"' EXIT
curl --fail --silent --show-error --location --retry 3 \
  "https://github.com/yonaskolb/XcodeGen/releases/download/$version/xcodegen.zip" \
  --output "$directory/xcodegen.zip"
(cd "$directory" && echo "$checksum  xcodegen.zip" | shasum -a 256 -c - && unzip -q xcodegen.zip)
"$directory/xcodegen/bin/xcodegen" generate --spec project.yml
