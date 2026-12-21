---
name: project-[topic]
description: [What this skill covers and when to use it, specific enough to be its trigger, e.g. "Rules for order payment and refund code in this project. Use when changing payment, refund or fee calculation code, payment provider webhooks, or their tests."]
---

<!--
Template for a project skill. It is not installed: copy it to
docs/agent-skills/project-<topic>/SKILL.md in the project, fill it in and delete this comment.

- The folder name and `name` above must match and start with `project-`.
- Edit only the copy in docs/agent-skills/, then re-run install: the skills folders
  (.agents/skills/ and each tool's own) hold generated copies.
- List the skill in AGENTS.md Section 6 with its source path.
- Keep the one-line invariants every task needs (e.g. "amounts are integers in the
  smallest currency unit") in AGENTS.md Section 2 as well.
- A rule that relaxes a pack skill goes in AGENTS.md Section 2, not here.
- Terms go in docs/glossary.md; refer to them here instead of redefining them.
- Adding, changing, moving or deleting a project skill is Red zone (AGENTS.md Section 3).
- When a second project needs the same content, move its general part into the pack.
-->

# [Topic] — Project Rules

> Scope: [which code, e.g. `services/payment/`, `routes/refunds.js`]. Terms: `docs/glossary.md`.

---

## 1. Invariants

[Rules that must always hold, e.g. "a refund never exceeds the captured amount minus earlier refunds".]

## 2. States and Transitions

[States and the allowed transitions, e.g. `PENDING → PAID → PARTIALLY_REFUNDED → REFUNDED`; what triggers each one and what may never happen.]

## 3. Procedures

[Step-by-step flows, e.g. handling a provider webhook: verify the signature, look up the order, ignore duplicates by event ID, apply the transition.]

## 4. Required Tests

[Cases every change here must cover, on top of the `testing` skill, e.g. duplicate webhook, refund above the remaining amount, provider timeout.]
