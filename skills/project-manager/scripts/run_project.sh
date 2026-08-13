#!/usr/bin/env bash
# run_project.sh
# Looks up a project by name in the manifest, runs its detected run command
# in the background (logging output to a file), and opens the project in a
# new VS Code window.
#
# Usage: run_project.sh <project-name> [--no-vscode] [--command "<override command>"]

set -euo pipefail

MANIFEST_DIR="${PROJECT_MANAGER_STATE_DIR:-$HOME/.project-manager}"
MANIFEST_FILE="$MANIFEST_DIR/manifest.json"
LOG_DIR="$MANIFEST_DIR/logs"
mkdir -p "$LOG_DIR"

NAME="${1:-}"
shift || true
OPEN_VSCODE=1
OVERRIDE_CMD=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-vscode) OPEN_VSCODE=0; shift ;;
    --command) OVERRIDE_CMD="$2"; shift 2 ;;
    *) shift ;;
  esac
done

if [[ -z "$NAME" ]]; then
  echo "Usage: run_project.sh <project-name> [--no-vscode] [--command \"...\"]" >&2
  exit 1
fi

if [[ ! -f "$MANIFEST_FILE" ]]; then
  echo "No manifest found. Run scan_projects.sh first." >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 is required for run_project.sh" >&2
  exit 1
fi

read -r PROJ_PATH PROJ_CMD < <(python3 - "$MANIFEST_FILE" "$NAME" <<'PYEOF'
import json, sys
manifest_file, name = sys.argv[1], sys.argv[2]
with open(manifest_file) as f:
    data = json.load(f)
match = None
for p in data["projects"]:
    if p["name"].lower() == name.lower():
        match = p
        break
if not match:
    for p in data["projects"]:
        if name.lower() in p["name"].lower():
            match = p
            break
if not match:
    print("__NOTFOUND__ __NOTFOUND__")
else:
    print(f"{match['path']} {match['run_command'] or '__NONE__'}")
PYEOF
)

if [[ "$PROJ_PATH" == "__NOTFOUND__" ]]; then
  echo "No project matching '$NAME' found in the manifest. Run scan_projects.sh, or check the name." >&2
  exit 1
fi

RUN_CMD="$OVERRIDE_CMD"
[[ -z "$RUN_CMD" && "$PROJ_CMD" != "__NONE__" ]] && RUN_CMD="$PROJ_CMD"

if [[ -z "$RUN_CMD" ]]; then
  echo "Could not auto-detect a run command for '$NAME'. Pass one with --command \"...\"." >&2
  exit 1
fi

LOG_FILE="$LOG_DIR/$(basename "$PROJ_PATH").log"
echo "Starting '$NAME' at $PROJ_PATH"
echo "Command: $RUN_CMD"
echo "Logs: $LOG_FILE"

( cd "$PROJ_PATH" && nohup bash -c "$RUN_CMD" > "$LOG_FILE" 2>&1 & echo $! > "$LOG_DIR/$(basename "$PROJ_PATH").pid" )

if [[ "$OPEN_VSCODE" -eq 1 ]]; then
  if command -v code >/dev/null 2>&1; then
    code -n "$PROJ_PATH"
    echo "Opened '$NAME' in a new VS Code window."
  else
    echo "NOTE: 'code' CLI not found on PATH, so VS Code was not opened." >&2
    echo "In VS Code: Cmd/Ctrl+Shift+P -> 'Shell Command: Install code command in PATH'." >&2
  fi
fi
