---
name: start-card
description: Create/checkout the feature branch from a Trello card URL, auto-classify risk (Fast/Standard/Deep), and implement or stop at the Deep investigation gate.
argument-hint: <trello-card-url> [base-branch]
agent: Development Orchestrator
---

# /start-card

Start work on a Trello card with automatic branch setup and risk-scoped execution.

Input: `$ARGUMENTS` (Trello card URL, plus optional base branch such as `development` or `master`).

## Steps
1. Run `powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.copilot\scripts\start-trello-branch.ps1" -Url "<url>"` (append `-BaseBranch <branch>` if given). If exit code is `2` (`DIRTY_WORKTREE`), stop and ask whether to commit/stash or re-run with `-Worktree`.
2. Load `trello-mcp-use` if needed and call `trelloReadCard` (`action: "get"`) on the card URL.
3. Follow the `Development Orchestrator` risk classification (`Fast`, `Standard`, or `Deep`) and execute automatically (stopping at the Investigation Approval Gate only when Deep triggers apply).
