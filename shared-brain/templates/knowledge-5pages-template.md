<!--
Template — 5 Living Knowledge Pages (inspired by Hindsight taxonomy)
Location: ~/.copilot/project-memory/projects/<PROJECT-KEY>/knowledge/
Purpose: Standardized, living synthesis pages (rebuilt/updated over time) that prevent
an explosion of fragmented markdown files while giving agents instant, token-efficient (<1KB each)
answers to architectural, convention, and decision questions.
-->

# Living Knowledge Pages Taxonomy

Instead of creating dozens of micro-files that clog context, project knowledge is organized into 5 standardized living pages under `project-memory/projects/<KEY>/knowledge/`:

## 1. `component-map.md` (Architecture & Module Responsibilities)
- **Scope:** Main subsystems, libraries, and services in this codebase.
- **Contents:**
  - Map of components and their primary ownership/boundary.
  - Directional dependency flows (e.g. Core -> API -> UI).
  - External integration boundaries (DB, queues, external APIs).

## 2. `core-concepts.md` (Domain Abstractions & Project Vocabulary)
- **Scope:** The ubiquitous language a developer or agent must understand to work in this repo.
- **Contents:**
  - Key domain entities and what they represent.
  - Non-obvious project terminology and acronyms.
  - Data lifecycle states (e.g. Draft -> Pending -> Approved -> Terminal).

## 3. `conventions-and-patterns.md` (Code Style, Testing, & Idioms)
- **Scope:** Established ways of doing things in THIS repository.
- **Contents:**
  - Testing patterns: assertions, fixtures, mocks, test naming.
  - Error handling conventions: Result<T> vs exceptions, custom error types.
  - Logging, tracing, and configuration idioms.

## 4. `key-decisions.md` (Settled Technical Decisions & Invariants)
- **Scope:** Rationale behind significant engineering choices (durable "why we do it this way").
- **Contents:**
  - Table of active decisions (`DEC-YYYYMMDD-###` or title).
  - Rationale and explicitly rejected alternatives.
  - Constraints that future changes must not violate.

## 5. `initiatives.md` (Active Features & Ongoing Changes)
- **Scope:** What the team/developer is currently building or evolving.
- **Contents:**
  - In-flight work streams, feature flags, or refactorings.
  - Settled goals vs deferred scope for current milestones.
