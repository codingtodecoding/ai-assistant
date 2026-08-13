---
description: List, search, run, and open projects from your projects folder, and report what changed since the last scan.
argument-hint: "[list|search <term>|run <name>|changes|sync]"
---

You are operating the project-manager skill. The user ran `/project $ARGUMENTS`.

Use the scripts in the `project-manager` skill's `scripts/` directory
(resolve via `${CLAUDE_PLUGIN_ROOT}/skills/project-manager/scripts/`):

- `scan_projects.sh` — scan the projects folder and refresh the manifest
- `diff_manifest.sh` — report what changed since the previous scan
- `run_project.sh <name>` — run a project and open it in a new VS Code window

Interpret `$ARGUMENTS` as follows:

- empty or `list` — run `scan_projects.sh`, then list all discovered
  projects (name, type, git status, one-line summary).
- `search <term>` — run `scan_projects.sh`, filter results to names
  containing `<term>`, and list the matches.
- `run <name>` — run `scan_projects.sh` first (to make sure the manifest is
  current), then `run_project.sh <name>`. Report the run command, the log
  file location, and confirm whether VS Code opened in a new window.
- `changes` — run `scan_projects.sh` then `diff_manifest.sh`, and summarize
  what's new, removed, or changed since the last scan.
- `sync` — same as `changes`: refresh the manifest and report the diff, so
  the user always has an up-to-date picture of their projects without
  re-running each project manually.

Always finish by telling the user, in plain language, what changed (new
projects, uncommitted changes, etc.) so they know their project details are
current.
