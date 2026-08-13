---
name: project-manager
description: Use this skill whenever the user wants to find, list, search, run, or open a local coding project from their projects folder, or asks what's changed in a project since last time. Triggers on phrases like "list my projects", "find the X project", "run the chat-app project", "open Y in VS Code", "what changed in Z", "sync my projects", "refresh project list". Covers scanning /projects (or a configured directory), maintaining a manifest of each project's type and run command, launching a project's dev/start command, opening it in a new VS Code window, and reporting changes since the last scan.
---

# Project Manager

Helps the user manage local projects that live under a projects directory
(default: `/projects`, falling back to `~/projects`, overridable with the
`PROJECT_MANAGER_DIR` environment variable).

All logic lives in shell scripts under `scripts/` so behavior is
deterministic — always call the scripts rather than re-implementing their
logic inline.

## Available scripts

- `scripts/scan_projects.sh [--dir <path>] [--quiet]`
  Scans the projects directory, detects each project's stack (node, python,
  rust, go, java, php, etc.) and a likely run command, and writes
  `~/.project-manager/manifest.json`. Also keeps the previous manifest as
  `manifest.prev.json` for diffing. Run this whenever the user asks to list,
  search, or refresh/sync their projects.

- `scripts/diff_manifest.sh`
  Compares the current manifest to the previous one and prints new
  projects, removed projects, and projects with git/file changes since the
  last scan. Run this right after `scan_projects.sh` whenever the user asks
  "what changed" or after running/opening a project, so you can report back
  on changes.

- `scripts/run_project.sh <project-name> [--no-vscode] [--command "<cmd>"]`
  Looks the project up in the manifest (exact match, then substring match),
  starts its run command in the background with output logged to
  `~/.project-manager/logs/<project>.log`, and opens the project in a *new*
  VS Code window via `code -n <path>` (so it doesn't reuse the current
  window). Use `--command` to override the auto-detected run command if the
  user tells you the right one, or if detection said "unknown".

## Workflow

1. **List / search**: run `scan_projects.sh`, then present the projects
   (name, type, path, git status, one-line summary) as a readable list. If
   the user gave a search term, filter to matching names before presenting.
2. **Run + open**: once the user picks a project, run
   `run_project.sh <name>`. Report the run command used, the log file path,
   and confirm the new VS Code window was opened. If `code` isn't on PATH,
   tell the user how to fix that (the script prints instructions).
3. **Report changes**: after scanning, or whenever asked "what changed",
   run `diff_manifest.sh` and summarize its output in plain language —
   new projects, projects with uncommitted changes, and what the last
   commit was for anything that changed.
4. **Keep it current**: prefer re-running `scan_projects.sh` before listing
   or running a project rather than trusting a stale manifest, since the
   user's projects folder can change between sessions. This is what keeps
   "project details" auto-updated.

## Notes

- These scripts assume a Unix-like shell (macOS/Linux, or WSL/Git-Bash on
  Windows) and require `python3` for JSON handling — both used because they
  avoid extra dependencies.
- Never invent a run command for an `unknown` project type — ask the user
  what command starts it, then pass it via `--command`.
- If several projects match a search substring, list them and ask the user
  to pick one rather than guessing.
