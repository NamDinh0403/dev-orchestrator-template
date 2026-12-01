---
name: implement-card
description: Implement an approved investigation report (/implement-card) after verifying approval.md status and scope. Redirects to /investigate-issue if unapproved.
argument-hint: <path-to-investigation.md | issue-slug>
agent: Development Orchestrator
---

# /implement-card

Execute the gated implementation for an approved Deep task. Fast and Standard tasks implement directly via the Development Orchestrator without this command.

Input: `$ARGUMENTS` (path to `investigation.md` or issue slug).

## Rules
1. Verify `approval.md` exists and contains `Decision: APPROVED_FOR_IMPLEMENTATION`.
2. Confirm source revision has not materially changed since the investigation. If stale or unapproved, refuse and redirect: `/investigate-issue <card>`.
3. Follow the `implement-card` skill (`~/.copilot/skills/implement-card/SKILL.md`).
4. Implement strictly within approved scope and exclusions.
5. Execute targeted tests, build/lint checks, and diff review.
6. Write `implementation.md` using `~/.copilot/shared-brain/templates/implementation-template.md` and move folder to `completed/`.
