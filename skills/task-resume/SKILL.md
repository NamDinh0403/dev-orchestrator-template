---
name: task-resume
description: Resume an interrupted task from the correct phase — resolve project identity, load only the current project's active task, reconcile it against the current branch/HEAD/working tree, invalidate stale evidence, and continue without repeating valid work. Use when the developer resumes a task or an active task record exists.
---

# Skill — Task Resume

Continue an interrupted task safely from the correct phase.

## Trigger
An **explicit** resume request (e.g. `/resume <task-id>`, "continue task X", or recovering after an interrupted session for that specific task).
**Non-triggers:** opening a new chat session for a new question, ad-hoc diagnosis, or different card (use `task-intake` ephemeral/direct mode). Having active tasks from another concurrent session in the same project must **not** hijack a new session.

## Procedure
1. Resolve the current project identity (fast snapshot).
2. If multiple tasks are active in `tasks/active/` and no task ID was specified, list the active task IDs (1 line) and ask the user to specify which task to resume.
3. Look up the specific task in `index/task-index.md` or `tasks/active/<TASK-ID>.md`. Load **only** that one task file.
3. Check the current branch, Git HEAD, working-tree status, and diff.
4. Compare repository state with the saved task state; classify each plan step as **completed,
   pending, stale, or invalidated**.
5. Preserve previous decisions; mark invalidated ones (do not delete). Re-validate evidence for
   files that changed since it was recorded — changed source invalidates old investigation
   evidence. Revalidation triggers and freshness statuses:
   `~/.copilot/shared-brain/workflows/memory-evidence-policy.md` §8.
6. Continue from the correct phase without repeating valid completed work; re-run validation
   affected by source changes; keep the task active until completion requirements are met.

## Output
An updated, reconciled active task record and a continuation from the correct phase.

## Memory
- Reads: project `index/task-index.md`, the one task file it points to, Git state.
- Writes: reconciled task record (state, invalidated evidence/decisions marked); update the task's
  row in `index/task-index.md` if its bucket changed.
