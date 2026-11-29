#!/usr/bin/env bash
set -euo pipefail

# Keep the known CI toolchain while it is present on the hosted runner.
preferred=/Applications/Xcode_26.3.app/Contents/Developer
if [[ -x "$preferred/usr/bin/xcodebuild" ]]; then
  export DEVELOPER_DIR="$preferred"
else
  DEVELOPER_DIR=$(python3 - <<'PY'
from pathlib import Path
import re

installed = []
for app in Path("/Applications").glob("Xcode_*.app"):
    version = re.fullmatch(r"Xcode_([0-9.]+)\.app", app.name)
    developer = app / "Contents" / "Developer"
    if version and (developer / "usr/bin/xcodebuild").is_file():
        installed.append((tuple(map(int, version[1].split("."))), developer))
if not installed:
    raise SystemExit("No stable Xcode installed on this runner.")
print(max(installed)[1])
PY
  )
  export DEVELOPER_DIR
  echo "::warning::Xcode 26.3 is unavailable. Using $DEVELOPER_DIR."
fi
echo "DEVELOPER_DIR=$DEVELOPER_DIR" >> "$GITHUB_ENV"
xcodebuild -version
