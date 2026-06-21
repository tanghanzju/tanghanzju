#!/bin/sh
set -eu

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

if ! xcrun --find simctl >/dev/null 2>&1; then
  cat <<'MESSAGE'
Full Xcode simulator tools were not found.

To build and run the iPhone Simulator version:
1. Install/open full Xcode.
2. Select it with:
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
3. Re-run:
   sh work/build_simulator.sh
MESSAGE
  exit 2
fi

DESTINATION="${1:-generic/platform=iOS Simulator}"

xcodebuild \
  -project SkillDouDiZhu.xcodeproj \
  -scheme SkillDouDiZhu \
  -destination "$DESTINATION" \
  build
