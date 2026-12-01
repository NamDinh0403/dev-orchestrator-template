---
name: decision-capture
description: Record an architectural, technology, or trade-off decision into a durable DEC-YYYYMMDD-### record with rationale and rejected alternatives.
allowed-tools: ['read', 'edit']
---

# Skill — Decision Capture

Preserves engineering decisions with rationale, rejected alternatives, and consequences. Used only for meaningful architectural choices, trade-offs, or migrations (not routine code mechanics).

## Qualification
- Choice between valid alternative implementations.
- Backwards compatibility or breaking API choices.
- Trade-offs with long-term consequences.

## Storage
- **Standard tasks:** Inline in chat / recent activity summary (1-2 sentences).
- **Deep tasks:** Standalone record at `~/.copilot/project-memory/projects/<KEY>/decisions/active/DEC-YYYYMMDD-###.md` (using `shared-brain/templates/decision-template.md`). Register in `index/decision-index.md`.
