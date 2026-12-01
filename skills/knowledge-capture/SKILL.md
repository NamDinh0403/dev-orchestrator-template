---
name: knowledge-capture
description: Capture or promote verified engineering patterns, pitfalls, and conventions to Project Memory or Shared Brain with evidence and invalidation rules.
allowed-tools: ['read', 'edit']
---

# Skill — Knowledge Capture

Classifies and routes verified findings to durable memory at task completion. Discards routine implementation noise.

## Routing Rules
1. **Recent Activity (Fast & Standard):** Append 1 line to `projects/<KEY>/recent-activity.md` (capped at 5 rolling lines).
2. **Project Memory Knowledge:** Add new verified pitfalls or conventions to `projects/<KEY>/knowledge/` or living pages (`component-map.md`, `conventions-and-patterns.md`). Update `index/component-index.md`.
3. **Shared Brain Promotion (Cross-Project):** Promote to `shared-brain/engineering/` (SB-PAT, SB-PIT, SB-CST) **only** when:
   - Not client-specific.
   - Verified by test or source evidence.
   - Sanitized (all paths, tokens, and client identifiers removed).
   - Has explicit `applies_when` and invalidation conditions.
   - **Hypotheses and unconfirmed assumptions are NEVER durable.**

## Secret Scrubbing
Scan text for API keys, bearer tokens, or connection strings before writing. Redact or abort write if detected.
