#!/usr/bin/env bash
# diff_manifest.sh
# Compares manifest.json against manifest.prev.json (written by scan_projects.sh)
# and prints a plain-text summary of what changed: new projects, removed
# projects, and projects whose git status / last-modified time changed.
#
# Usage: diff_manifest.sh

set -euo pipefail

MANIFEST_DIR="${PROJECT_MANAGER_STATE_DIR:-$HOME/.project-manager}"
CUR="$MANIFEST_DIR/manifest.json"
PREV="$MANIFEST_DIR/manifest.prev.json"

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 is required for diff_manifest.sh" >&2
  exit 1
fi

if [[ ! -f "$CUR" ]]; then
  echo "No manifest found yet. Run scan_projects.sh first." >&2
  exit 1
fi

python3 - "$CUR" "$PREV" <<'PYEOF'
import json, sys, os

cur_path, prev_path = sys.argv[1], sys.argv[2]

with open(cur_path) as f:
    cur = json.load(f)

prev = {"projects": []}
if os.path.exists(prev_path):
    with open(prev_path) as f:
        prev = json.load(f)

cur_by_name = {p["name"]: p for p in cur["projects"]}
prev_by_name = {p["name"]: p for p in prev["projects"]}

new_projects = [n for n in cur_by_name if n not in prev_by_name]
removed_projects = [n for n in prev_by_name if n not in cur_by_name]
changed_projects = []

for n, p in cur_by_name.items():
    if n in prev_by_name:
        old = prev_by_name[n]
        if (p.get("last_modified_epoch") != old.get("last_modified_epoch")
                or p.get("git_status") != old.get("git_status")
                or p.get("git_branch") != old.get("git_branch")):
            changed_projects.append((n, old, p))

if not new_projects and not removed_projects and not changed_projects:
    print("No changes detected since the last scan.")
else:
    if new_projects:
        print("New projects found:")
        for n in new_projects:
            print(f"  + {n}  ({cur_by_name[n]['type']}) - {cur_by_name[n]['path']}")
    if removed_projects:
        print("Projects no longer present:")
        for n in removed_projects:
            print(f"  - {n}")
    if changed_projects:
        print("Projects with changes since last scan:")
        for n, old, new in changed_projects:
            bits = []
            if old.get("git_status") != new.get("git_status"):
                bits.append(f"git status: {old.get('git_status')} -> {new.get('git_status')}")
            if old.get("git_branch") != new.get("git_branch"):
                bits.append(f"branch: {old.get('git_branch')} -> {new.get('git_branch')}")
            if old.get("last_modified_epoch") != new.get("last_modified_epoch"):
                bits.append("files modified")
            print(f"  * {n}: {', '.join(bits)}")
            if new.get("last_commit"):
                print(f"      last commit: {new['last_commit']}")
PYEOF
