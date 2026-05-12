#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT/build"
WORKFLOW_DIR="$BUILD_DIR/CraftBridge.workflow"
PACKAGE="$BUILD_DIR/CraftBridge.alfredworkflow"

cd "$ROOT"

swift build -c release --product craftbridge --arch arm64 --arch x86_64
BIN_DIR="$(swift build -c release --product craftbridge --arch arm64 --arch x86_64 --show-bin-path)"

rm -rf "$WORKFLOW_DIR" "$PACKAGE"
mkdir -p "$WORKFLOW_DIR"

cp "$ROOT/Workflow/info.plist" "$WORKFLOW_DIR/info.plist"
cp "$ROOT/Workflow/README.md" "$WORKFLOW_DIR/README.md"
if [[ -f "$ROOT/Workflow/icon.png" ]]; then
  cp "$ROOT/Workflow/icon.png" "$WORKFLOW_DIR/icon.png"
fi
cp "$BIN_DIR/craftbridge" "$WORKFLOW_DIR/craftbridge"

chmod +x "$WORKFLOW_DIR/craftbridge"
plutil -lint "$WORKFLOW_DIR/info.plist" >/dev/null

(
  cd "$WORKFLOW_DIR"
  /usr/bin/zip -qry "$PACKAGE" .
)

printf '%s\n' "$PACKAGE"
