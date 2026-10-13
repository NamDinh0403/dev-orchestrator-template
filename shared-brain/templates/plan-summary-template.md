<!--
Template — plan-summary-template.md
Location: ~/.copilot/plans/<task-id>/plan-index.md (and rendered in chat)
Rule: STRICT HARD CAP UNDER 50 LINES. Designed for a 30-second human review.
-->

# Plan Summary: <Task Title> (<task-id>)

> **Objective:** <1-2 lines on the concrete outcome and user-observable result>  
> **Scope Boundary:** <In-scope vs out-of-scope in 1 line>  
> **Memory Citation:** > 🧠 **From Memory (<id>)** — <settled rationale, if any>

## Phase Roadmap

| Phase | Target Components | Concrete Delta | Verification Gate | Sub-Plan |
| :--- | :--- | :--- | :--- | :--- |
| **Phase 1** | `<files/module>` | `<what changes in 1 sentence>` | `<command/test>` | [`phase-1.md`](./phase-1.md) |
| **Phase 2** | `<files/module>` | `<what changes in 1 sentence>` | `<command/test>` | [`phase-2.md`](./phase-2.md) |
| **Phase 3** | `<files/module>` | `<what changes in 1 sentence>` | `<command/test>` | [`phase-3.md`](./phase-3.md) |

## Critical Invariants & Abort Trigger
- **Key Invariant:** <core architectural or security constraint to preserve>
- **Abort Trigger:** <exact failure condition that immediately stops work and triggers rollback>
