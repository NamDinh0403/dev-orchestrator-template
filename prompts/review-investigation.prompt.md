---
name: review-investigation
description: Review gate (/review-investigation). Records APPROVE, REQUEST_CHANGES, or REJECT on an investigation report into approval.md. Never modifies source.
argument-hint: <path-to-investigation.md> <APPROVE|REQUEST_CHANGES|REJECT> [comments] [conditions]
agent: Development Orchestrator
---

# /review-investigation

Record a developer's formal review decision on an `investigation.md` report.

Input: `$ARGUMENTS` (path to `investigation.md`, decision: `APPROVE | REQUEST_CHANGES | REJECT`, optional comments).

## Rules
1. Never modify application source code, configuration, or tests.
2. Follow `review-investigation` skill (`~/.copilot/skills/review-investigation/SKILL.md`).
3. Check that the report has no blocking questions and source revision has not materially changed.
4. Write `approval.md` to `~/.copilot/project-memory/projects/<PROJECT-KEY>/investigations/active/<slug>/approval.md`:
   - **APPROVE:** Record `Decision: APPROVED_FOR_IMPLEMENTATION`. Recommend `/implement-card <path>`.
   - **REQUEST_CHANGES:** Record `Decision: CHANGES_REQUESTED`. Set gate to `NEEDS_REINVESTIGATION`.
   - **REJECT:** Record `Decision: REJECTED`. Move folder to `completed/<slug>/`.
