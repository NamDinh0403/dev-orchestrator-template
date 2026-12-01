---
name: task-resume
description: Resume an interrupted or handed-off task by inspecting active task state, working tree status, and remaining checklist items.
allowed-tools: ['read', 'search', 'edit', 'execute']
---

# Skill — Task Resume

Safely resumes an interrupted task without re-running valid completed work or hijacking concurrent sessions.

## Trigger & Non-Triggers
- **Trigger:** Explicit resume request (`/resume <task-id>`, "continue task X").
- **Non-Trigger:** Starting a new chat session for a different question or card.

## Procedure
1. Load **only** the specified active task file from `projects/<KEY>/tasks/active/<TASK-ID>.md`.
2. Inspect `git status`, HEAD commit, and active diffs.
3. Mark completed steps, re-check stale assumptions, and resume execution from the active phase.
