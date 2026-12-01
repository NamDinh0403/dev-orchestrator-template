---
name: project-bootstrap
description: Initialize isolated Project Memory for a new repository. Surveys tech stack, registers project key, and sets up rolling activity log.
allowed-tools: ['read', 'search', 'edit', 'execute']
---

# Skill — Project Bootstrap

First-time initialization of an isolated Project Memory namespace. Invoked only when the current repository is absent from `~/.copilot/project-memory/registry.md`.

## Procedure

1. **Compute Project Key:**
   - Sanitized `<remote-owner>--<repo-name>` → `<folder-name>--<path-hash>` → `<folder-name>`.
2. **Survey Codebase (Automated & Token-Efficient):**
   - Check manifests (`package.json`, `Cargo.toml`, `*.sln`, `pyproject.toml`) for tech stack, package manager, and build/test commands.
   - Run `git log -n 15 --oneline` for recent branch context.
3. **Initialize Namespace:**
   Create in `~/.copilot/project-memory/projects/<KEY>/`:
   - `project-profile.md` (starts with a ≤10-line compact snapshot header of stack and test/build commands).
   - `recent-activity.md` (empty rolling log from `shared-brain/templates/recent-activity-template.md`).
   - `improvement-backlog.md` (from `shared-brain/templates/improvement-backlog-template.md`).
   - `index/` directory with `memory-index.md`, `component-index.md`, `decision-index.md`, and `task-index.md`.
   - *Do not pre-scaffold empty category folders (`pitfalls/`, `decisions/`).*
4. **Register:**
   Append the project entry to `~/.copilot/project-memory/registry.md`:
   `| <KEY> | <repo-name> | <normalized-path> | <sanitized-remote> | <default-branch> | <stack> | <date> |`
