---
name: project-bootstrap
description: Create isolated Project Memory for a repository the agent has not seen before — generate a stable project key, build a verified project profile, register it, and initialize the memory namespace. Use only when the current project is not in the registry.
---

# Skill — Project Bootstrap

First-time initialization of an isolated Project Memory namespace. Invoked by the orchestrator or
`task-intake` when the current repository is not registered.

## Trigger
Current project key is absent from `~/.copilot/project-memory/registry.md`.
**Non-trigger:** project already registered (load its namespace instead).

## Procedure
1. Generate the stable project key (see `task-intake`, section C). Ensure it distinguishes
   same-named folders and contains no credentials/paths/tokens.
2. Create the namespace scaffold that is actually used from task start:
   `projects/<KEY>/{project-profile.md, recent-activity.md, improvement-backlog.md, index/{memory-index.md,
   component-index.md, decision-index.md, task-index.md}, tasks/active/}`.
   Do **not** pre-create empty category subfolders (`pitfalls/*`, `decisions/*`, etc.) — those are created lazily on the first real entry.
3. **Automated Codebase Survey (token-efficient onboarding):**
   - Inspect repository manifests (`package.json`, `pyproject.toml`, `*.sln`, `Cargo.toml`, etc.) to confirm tech stack, package manager, and exact test/build commands.
   - Scan `git log -n 30 --oneline` to capture recent initiatives and active branch context.
   - Write `project-profile.md` starting with a **Compact Snapshot Header** (≤10 lines) designed for ultra-fast multi-session boots, followed by verified repository facts.
4. Register the project in `registry.md`: key, repo name, normalized local root, sanitized remote (no credentials), default branch, detected stack, registration date, last-accessed date.
5. Initialize `recent-activity.md` from `shared-brain/templates/recent-activity-template.md` (empty rolling log, max 5 entries).
6. Initialize the four `index/` files from their templates — empty tables, no fake entries.
7. Initialize `improvement-backlog.md` from `shared-brain/templates/improvement-backlog-template.md`.

## Output
An isolated, registered Project Memory namespace ready for the task.

## Memory
- Reads: repository manifests, `git remote`.
- Writes: new `projects/<KEY>/**` + a `registry.md` row.

## Failure behavior
If repository identity is ambiguous, create a separate namespace rather than merging with an
existing project.
