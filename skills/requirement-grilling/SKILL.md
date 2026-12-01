---
name: requirement-grilling
description: Resolve material ambiguities in complex requirements through targeted clarification questions before planning or implementation.
allowed-tools: ['read', 'search']
---

# Skill — Requirement Grilling

Evidence-first resolution of material unknowns for complex or ambiguous Deep tasks. Never turn clear or localized tasks into an interview.

## Triggers & Non-Triggers
- **Trigger:** Genuine ambiguity in security/authorization, breaking API contracts, data migrations, or irreversible business logic.
- **Non-Trigger:** Routine tasks, style choices, or anything answerable by inspecting repository source and tests.

## Procedure
1. **Source Inspection First:** Attempt to resolve ambiguity by reading current code, tests, and config.
2. **Targeted Decision Tree:** If material unknowns remain, ask targeted questions (one at a time) with concrete options and recommended answers.
3. **Stop Promptly:** Resume planning/implementation the moment requirements are actionable.
