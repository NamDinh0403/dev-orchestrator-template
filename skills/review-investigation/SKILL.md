---
name: review-investigation
description: Review developer gate (/review-investigation). Validates investigation report against source code and records APPROVE / REQUEST_CHANGES / REJECT in approval.md.
allowed-tools: ['read', 'edit', 'execute']
---

# Skill — Review Investigation (REVIEW_APPROVAL mode)

Records a developer's formal review decision on an investigation report before any implementation begins. **Never modifies application source code.**

## Inputs
- Path to `investigation.md` (required)
- Decision: `APPROVE | REQUEST_CHANGES | REJECT` (required)
- Optional: review comments, scope constraints, approval conditions

## Procedure

1. **Verify Report Readiness:**
   - Confirm status is `PENDING_DEVELOPER_REVIEW`.
   - Ensure no blocking open questions remain.
2. **Revalidate Freshness:**
   - Compare current working tree/commit against investigated commit.
   - If files changed materially, reject approval: set `NEEDS_REINVESTIGATION` and prompt `/investigate-issue`.
3. **Record Decision in `approval.md`:**
   Write to `~/.copilot/project-memory/projects/<PROJECT-KEY>/investigations/active/<slug>/approval.md`:
   - **APPROVE:** Set `Decision: APPROVED_FOR_IMPLEMENTATION`. Restate approved scope, root cause, and exclusions.
   - **REQUEST_CHANGES:** Set `Decision: CHANGES_REQUESTED`. Update investigation gate to `NEEDS_REINVESTIGATION`.
   - **REJECT:** Set `Decision: REJECTED`. Move folder to `investigations/completed/<slug>/`.

## Next Step
- If APPROVED: Recommend `/implement-card <path-to-investigation.md>`.
- If CHANGES: Recommend `/investigate-issue <path-to-investigation.md>`.
- If REJECTED: Stop.
