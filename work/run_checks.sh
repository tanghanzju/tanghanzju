#!/bin/sh
set -eu

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

mkdir -p work/module-cache
CHECK_OUTPUT_DIR="${TMPDIR:-/tmp}/skill-doudizhu-checks-$$"
mkdir -p "$CHECK_OUTPUT_DIR"

echo "Typechecking app sources..."
swiftc -module-cache-path work/module-cache -typecheck SkillDouDiZhu/*.swift

echo "Running rules smoke test..."
swiftc -module-cache-path work/module-cache \
  SkillDouDiZhu/Models.swift \
  SkillDouDiZhu/GameEngine.swift \
  SkillDouDiZhu/AIPlayer.swift \
  work/RulesSmokeTest.swift \
  -o "$CHECK_OUTPUT_DIR/rules-smoke-test"
"$CHECK_OUTPUT_DIR/rules-smoke-test"

echo "Running auto game smoke test..."
swiftc -module-cache-path work/module-cache \
  SkillDouDiZhu/Models.swift \
  SkillDouDiZhu/GameEngine.swift \
  SkillDouDiZhu/AIPlayer.swift \
  work/AutoGameSmokeTest.swift \
  -o "$CHECK_OUTPUT_DIR/auto-game-smoke-test"
"$CHECK_OUTPUT_DIR/auto-game-smoke-test"

echo "Running layout smoke test..."
swiftc -parse-as-library -module-cache-path work/module-cache \
  work/LayoutSmokeTest.swift \
  -o "$CHECK_OUTPUT_DIR/layout-smoke-test"
"$CHECK_OUTPUT_DIR/layout-smoke-test"

echo "Running project config smoke test..."
swiftc -parse-as-library -module-cache-path work/module-cache \
  work/ProjectConfigSmokeTest.swift \
  -o "$CHECK_OUTPUT_DIR/project-config-smoke-test"
"$CHECK_OUTPUT_DIR/project-config-smoke-test"

echo "Running preview state smoke test..."
swiftc -parse-as-library -module-cache-path work/module-cache \
  SkillDouDiZhu/Models.swift \
  SkillDouDiZhu/GameEngine.swift \
  SkillDouDiZhu/AIPlayer.swift \
  work/PreviewStateSmokeTest.swift \
  -o "$CHECK_OUTPUT_DIR/preview-state-smoke-test"
"$CHECK_OUTPUT_DIR/preview-state-smoke-test"

echo "Running bidding smoke test..."
swiftc -parse-as-library -module-cache-path work/module-cache \
  SkillDouDiZhu/Models.swift \
  work/BiddingSmokeTest.swift \
  -o "$CHECK_OUTPUT_DIR/bidding-smoke-test"
"$CHECK_OUTPUT_DIR/bidding-smoke-test"

echo "Running round display smoke test..."
swiftc -parse-as-library -module-cache-path work/module-cache \
  SkillDouDiZhu/Models.swift \
  work/RoundDisplaySmokeTest.swift \
  -o "$CHECK_OUTPUT_DIR/round-display-smoke-test"
"$CHECK_OUTPUT_DIR/round-display-smoke-test"

echo "Running hand sort smoke test..."
swiftc -parse-as-library -module-cache-path work/module-cache \
  SkillDouDiZhu/Models.swift \
  work/HandSortSmokeTest.swift \
  -o "$CHECK_OUTPUT_DIR/hand-sort-smoke-test"
"$CHECK_OUTPUT_DIR/hand-sort-smoke-test"

echo "Running score reset smoke test..."
swiftc -parse-as-library -module-cache-path work/module-cache \
  SkillDouDiZhu/Models.swift \
  work/ScoreResetSmokeTest.swift \
  -o "$CHECK_OUTPUT_DIR/score-reset-smoke-test"
"$CHECK_OUTPUT_DIR/score-reset-smoke-test"

echo "Running scoring smoke test..."
swiftc -parse-as-library -module-cache-path work/module-cache \
  SkillDouDiZhu/Models.swift \
  work/ScoringSmokeTest.swift \
  -o "$CHECK_OUTPUT_DIR/scoring-smoke-test"
"$CHECK_OUTPUT_DIR/scoring-smoke-test"

echo "All checks passed."
