---
name: investigate-issue
description: Read-only investigation (/investigate-issue) for Deep tasks. Produces investigation.md stopping at a developer review gate. Never modifies source.
argument-hint: <card-url-or-id | pasted requirements | path-to-investigation.md>
agent: Development Orchestrator
---

# /investigate-issue

Run the **INVESTIGATE** mode of the investigation approval gate for Deep tasks (or escalated Fast/Standard tasks). Routine Fast/Standard tasks implement directly without this command.

Input: `$ARGUMENTS` (card/issue URL, pasted requirements, or path to `investigation.md`).

## Rules
1. Read-only: never edit source code, run migrations, commit, or implement.
2. Follow `investigate-issue` skill (`~/.copilot/skills/investigate-issue/SKILL.md`).
3. Search codebase progressively (manifests, symbols, call sites) and check `memory-index.md` only for matching pitfalls.
4. Write or update `investigation.md` in `~/.copilot/project-memory/projects/<PROJECT-KEY>/investigations/active/<slug>/` using `investigation-template.md`.
5. Set gate status to `PENDING_DEVELOPER_REVIEW`.
6. Report path and recommend `/review-investigation <report-path>`. **Do not implement.**
