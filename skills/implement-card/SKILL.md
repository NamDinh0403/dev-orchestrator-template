---
name: implement-card
description: Gated implementation runner (/implement-card). Verifies approved investigation status, executes planned changes, validates against tests, and writes implementation.md.
allowed-tools: ['read', 'edit', 'search', 'execute']
---

# Skill — Implement Card (Gated Implementation Runner)

Executes source changes only after a developer's formal approval on the Deep or gated path. Fast and Standard tasks implement directly via the Development Orchestrator without this skill.

## 1. Approval Preconditions (Check Before Source Edits)

Input: Path to `investigation.md` or issue slug.
1. Locate `approval.md` in the same investigation directory (`.../investigations/active/<slug>/`).
2. Verify decision is strictly `Decision: APPROVED_FOR_IMPLEMENTATION`.
3. Confirm approval references the current investigation version and recent source revision.
4. Compare current working tree against approved revision. If material code changes occurred in affected files, declare stale and redirect to `/investigate-issue`.
5. Restate approved scope and explicit exclusions.

**Stop & Refuse Conditions:**
Refuse to edit code and redirect with `/investigate-issue <card>` if:
- `approval.md` is missing, rejected, inconclusive, or pending review.
- Source changes make the investigation stale.
- Planned work exceeds approved scope or introduces new unapproved risks.

---

## 2. Execution & Hierarchical Planning

1. **Active Phase Only:** For multi-phase Deep tasks (`~/.copilot/plans/<task-id>/`), load **only the active phase sub-plan** (`phase-1.md`). Never load all phase files into context at once.
2. **Execute:** Edit source files strictly within the approved boundary. Do not perform unrelated refactoring.
3. **Rollback Trigger:** If unexpected breakages or schema conflicts arise, stop and evaluate the 1-line rollback strategy.

---

## 3. Verification & Diff Review

1. Declare **VERIFY** mode.
2. Execute targeted test commands, typechecking, and project build.
3. Review git diff (`git diff --stat` followed by targeted hunk review) to ensure:
   - Only approved files and symbols were modified.
   - No leftover debug logs, credentials, or test artifacts remain.
4. If security/auth logic was touched, run `security-review`.

---

## 4. Durable Capture & Completion

1. Write `implementation.md` in the investigation folder using `shared-brain/templates/implementation-template.md`.
2. Move the investigation folder from `investigations/active/<slug>/` to `investigations/completed/<slug>/`.
3. Append a 1-line completion record to `~/.copilot/project-memory/projects/<PROJECT-KEY>/recent-activity.md`:
   `- [YYYY-MM-DD] <slug>: Implemented and verified (<changed files>)`
4. Report final response: Task summary, Changes implemented, Files changed, Executed validation, Known limitations.
