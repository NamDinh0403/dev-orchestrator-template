<!--
Template — plan-phase-template.md
Location: ~/.copilot/plans/<task-id>/phase-<N>-<slug>.md
Rule: Read by the agent ONLY while executing this specific phase. Keeps active context lean.
-->

# Phase <N>: <Phase Title>

- **Parent Index:** [`plan-index.md`](./plan-index.md)
- **Status:** `pending | in_progress | completed | blocked`
- **Objective:** <1 line description of what this phase achieves>

## Step-by-Step Delta
1. **`<path/to/file>`** (`<symbol/function>`):
   - Action: <precise edit or implementation detail>
2. **`<path/to/test-file>`**:
   - Action: <test assertions to add or update>

## Verification Gate
- **Pre-check:** <clean tree or build check before starting>
- **Gate Command:** `<exact build/test command that MUST pass to complete this phase>`

## Completion Criteria
- [ ] Code changes applied cleanly within approved scope.
- [ ] Gate command executed and passed with 0 errors.
