#!/usr/bin/env bash
# scan_projects.sh
# Scans the projects directory, detects each project's type + run command,
# and writes/updates a JSON manifest that tracks state between scans so we
# can report what changed since the last scan.
#
# Usage: scan_projects.sh [--dir <path>] [--quiet]

set -euo pipefail

QUIET=0
DIR_OVERRIDE=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dir) DIR_OVERRIDE="$2"; shift 2 ;;
    --quiet) QUIET=1; shift ;;
    *) shift ;;
  esac
done

# Resolve the projects directory:
# 1. --dir flag  2. PROJECT_MANAGER_DIR env var  3. /projects  4. ~/projects
if [[ -n "$DIR_OVERRIDE" ]]; then
  PROJECTS_DIR="$DIR_OVERRIDE"
elif [[ -n "${PROJECT_MANAGER_DIR:-}" ]]; then
  PROJECTS_DIR="$PROJECT_MANAGER_DIR"
elif [[ -d "/projects" ]]; then
  PROJECTS_DIR="/projects"
else
  PROJECTS_DIR="$HOME/projects"
fi

MANIFEST_DIR="${PROJECT_MANAGER_STATE_DIR:-$HOME/.project-manager}"
MANIFEST_FILE="$MANIFEST_DIR/manifest.json"
PREV_MANIFEST_FILE="$MANIFEST_DIR/manifest.prev.json"
mkdir -p "$MANIFEST_DIR"

if [[ ! -d "$PROJECTS_DIR" ]]; then
  echo "ERROR: projects directory not found: $PROJECTS_DIR" >&2
  echo "Set PROJECT_MANAGER_DIR or pass --dir <path>." >&2
  exit 1
fi

# Keep the previous manifest around so we can diff against it.
if [[ -f "$MANIFEST_FILE" ]]; then
  cp "$MANIFEST_FILE" "$PREV_MANIFEST_FILE"
fi

detect_type_and_cmd() {
  local dir="$1"
  if [[ -f "$dir/package.json" ]]; then
    local pm="npm"
    [[ -f "$dir/pnpm-lock.yaml" ]] && pm="pnpm"
    [[ -f "$dir/yarn.lock" ]] && pm="yarn"
    if grep -q '"dev"' "$dir/package.json" 2>/dev/null; then
      echo "node|$pm run dev"
    elif grep -q '"start"' "$dir/package.json" 2>/dev/null; then
      echo "node|$pm start"
    else
      echo "node|$pm install"
    fi
  elif [[ -f "$dir/manage.py" ]]; then
    echo "python-django|python manage.py runserver"
  elif [[ -f "$dir/pyproject.toml" ]]; then
    echo "python|poetry run python main.py"
  elif [[ -f "$dir/requirements.txt" ]]; then
    echo "python|python main.py"
  elif [[ -f "$dir/Cargo.toml" ]]; then
    echo "rust|cargo run"
  elif [[ -f "$dir/pom.xml" ]]; then
    echo "java-maven|mvn spring-boot:run"
  elif [[ -f "$dir/build.gradle" || -f "$dir/build.gradle.kts" ]]; then
    echo "java-gradle|./gradlew bootRun"
  elif [[ -f "$dir/go.mod" ]]; then
    echo "go|go run ."
  elif [[ -f "$dir/composer.json" ]]; then
    echo "php|php artisan serve"
  else
    echo "unknown|"
  fi
}

json_escape() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  printf '%s' "$s"
}

entries=()
shopt -s nullglob
for dir in "$PROJECTS_DIR"/*/; do
  dir="${dir%/}"
  name="$(basename "$dir")"
  [[ "$name" == .* ]] && continue

  type_cmd="$(detect_type_and_cmd "$dir")"
  ptype="${type_cmd%%|*}"
  runcmd="${type_cmd#*|}"

  git_branch=""
  git_status="clean"
  last_commit=""
  if [[ -d "$dir/.git" ]]; then
    git_branch="$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")"
    if [[ -n "$(git -C "$dir" status --porcelain 2>/dev/null)" ]]; then
      git_status="uncommitted-changes"
    fi
    last_commit="$(git -C "$dir" log -1 --format='%h %s (%cr)' 2>/dev/null || echo "")"
  fi

  mtime="$(find "$dir" -type f -not -path '*/.git/*' -not -path '*/node_modules/*' \
            -printf '%T@\n' 2>/dev/null | sort -n | tail -1 || echo "0")"
  mtime="${mtime%%.*}"
  [[ -z "$mtime" ]] && mtime="0"

  readme_line=""
  for rf in "$dir/README.md" "$dir/readme.md" "$dir/Readme.md"; do
    if [[ -f "$rf" ]]; then
      readme_line="$(grep -m1 -v '^\s*$' "$rf" | sed 's/^#*\s*//' || echo "")"
      break
    fi
  done

  entries+=("{\"name\":\"$(json_escape "$name")\",\"path\":\"$(json_escape "$dir")\",\"type\":\"$(json_escape "$ptype")\",\"run_command\":\"$(json_escape "$runcmd")\",\"git_branch\":\"$(json_escape "$git_branch")\",\"git_status\":\"$(json_escape "$git_status")\",\"last_commit\":\"$(json_escape "$last_commit")\",\"last_modified_epoch\":$mtime,\"summary\":\"$(json_escape "$readme_line")\"}")
done

{
  printf '{\n  "scanned_at": "%s",\n  "projects_dir": "%s",\n  "projects": [\n' \
    "$(date -Iseconds)" "$(json_escape "$PROJECTS_DIR")"
  for i in "${!entries[@]}"; do
    printf '    %s' "${entries[$i]}"
    if [[ $i -lt $((${#entries[@]} - 1)) ]]; then printf ','; fi
    printf '\n'
  done
  printf '  ]\n}\n'
} > "$MANIFEST_FILE"

[[ "$QUIET" -eq 1 ]] || cat "$MANIFEST_FILE"
