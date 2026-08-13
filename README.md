# Project Manager (Claude Code plugin)

Scans a projects folder, lists/searches your projects, runs a chosen one,
opens it in a **new VS Code window**, and tells you what's changed since
the last scan — auto-refreshing every time you start a Claude Code session.

## What it does

- `scan_projects.sh` walks your projects folder (default `/projects`, then
  `~/projects`, or set `PROJECT_MANAGER_DIR`) and builds a manifest with
  each project's name, path, detected stack (Node/Python/Rust/Go/Java/PHP),
  a guessed run command, git branch/status, last-modified time, and a
  one-line summary from its README.
- `run_project.sh <name>` starts that run command in the background (output
  logged to `~/.project-manager/logs/`) and opens the project folder in a
  **new** VS Code window (`code -n <path>`), so your current window is
  untouched.
- `diff_manifest.sh` compares the current manifest to the previous scan and
  reports new projects, removed projects, and anything with uncommitted
  git changes or modified files — this is the "changes have been provided"
  report.
- A `SessionStart` hook re-scans quietly every time you launch Claude Code,
  so the project list and each project's details stay current automatically.

## Install

1. Copy this `project-manager/` folder somewhere Claude Code can load it
   from, e.g. `~/.claude/plugins/project-manager` (or keep it in a repo and
   point Claude Code at the local path).
2. Make the scripts executable:
   ```bash
   chmod +x project-manager/skills/project-manager/scripts/*.sh
   ```
3. In Claude Code, load it as a local plugin, e.g.:
   ```bash
   claude plugin add ~/.claude/plugins/project-manager
   ```
   (Exact install command may vary by Claude Code version — run
   `claude plugin --help` if it differs, or ask Claude Code itself: "install
   the local plugin at ~/.claude/plugins/project-manager".)
4. Make sure the VS Code `code` CLI is on your PATH (in VS Code:
   Cmd/Ctrl+Shift+P → "Shell Command: Install 'code' command in PATH").
5. (Optional) Set your projects directory if it isn't `/projects` or
   `~/projects`:
   ```bash
   export PROJECT_MANAGER_DIR="$HOME/dev/projects"
   ```

## Use

Once installed, either:

- Type natural language — Claude will invoke the `project-manager` skill
  automatically: *"list my projects"*, *"find the chat-app project"*,
  *"run the api-server project and open it in VS Code"*, *"what changed in
  my projects since yesterday?"*
- Or use the explicit slash command:
  ```
  /project                  # list all projects
  /project search chat      # search by name
  /project run chat-app     # run + open in a new VS Code window
  /project changes          # report what changed since last scan
  /project sync             # refresh manifest + report changes
  ```

Every session start also silently refreshes the manifest, so project
details (git status, last modified, etc.) stay up to date without you
having to remember to sync.

## Files

```
project-manager/
├── .claude-plugin/plugin.json      # plugin manifest
├── commands/project.md             # /project slash command
├── skills/project-manager/
│   ├── SKILL.md                    # tells Claude when/how to use this
│   └── scripts/
│       ├── scan_projects.sh        # scan + build manifest
│       ├── diff_manifest.sh        # report changes since last scan
│       └── run_project.sh          # run a project + open new VS Code window
├── hooks/hooks.json                # auto-refresh manifest on session start
└── README.md
```

## Notes / limitations

- Requires a Unix-like shell (macOS, Linux, or WSL/Git Bash on Windows) and
  `python3` (used only for JSON parsing/diffing, no extra packages).
- Run-command detection is heuristic (based on `package.json`,
  `pyproject.toml`, `Cargo.toml`, etc.). For anything it can't classify,
  tell Claude the right command and it will pass `--command "..."` to
  `run_project.sh`.
- "Changes" are detected via git status + file modification time, not a
  live filesystem watcher — the manifest refreshes on each scan / session
  start / `/project sync`, not continuously in real time.
