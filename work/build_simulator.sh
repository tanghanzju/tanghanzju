#!/bin/sh
set -eu

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

if xcrun --find simctl >/dev/null 2>&1; then
  DEVELOPER_DIR_VALUE=""
elif [ -x /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild ] && [ -x /Applications/Xcode.app/Contents/Developer/usr/bin/simctl ]; then
  DEVELOPER_DIR_VALUE="/Applications/Xcode.app/Contents/Developer"
else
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

if [ -n "$DEVELOPER_DIR_VALUE" ]; then
  export DEVELOPER_DIR="$DEVELOPER_DIR_VALUE"
fi

xcodebuild \
  -project SkillDouDiZhu.xcodeproj \
  -scheme SkillDouDiZhu \
  -destination "$DESTINATION" \
  -derivedDataPath work/DerivedData \
  build
