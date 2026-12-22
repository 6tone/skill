---
name: project-verify
description: Start this project locally and prove that a change works in the running app, with real output as evidence. Use after changing behaviour (API, business logic, UI, configuration) and before reporting the change as done.
---

<!--
Template for a project's verification skill. It is not installed: copy it to
docs/agent-skills/project-verify/SKILL.md in the project, fill it in, delete this comment,
re-run install and keep its row in AGENTS.md Section 6.

- Tests prove that functions and routes are correct; this skill proves that the feature works
  when the whole app runs (configuration loaded, routes wired, UI calling the right API).
- Write exact commands, ports and expected results. The agent should not have to guess.
- Run every step once by hand before relying on it, and fix it when the project changes.
- Move repeated steps into a script in the project and call the script from here.
-->

# Verify — [PROJECT_NAME]

> Local or test environment only, never production (`AGENTS.md` Rule 5). Requests go only to localhost or the test endpoints in `AGENTS.md` Section 2.

---

## 1. Start

| Step | Command | Ready when |
|:---|:---|:---|
| Services | [e.g. `docker compose up -d db`] | [e.g. port 5432 accepts connections] |
| App | [e.g. `npm run dev`, in the background] | [e.g. `GET http://localhost:3000/health` returns 200] |

If a step fails, stop and report its output. Do not change configuration or `.env` to get past it.

## 2. Test Data

- Before writing anything, confirm the database is dev / test (`danger-zone` skill, Section 4): [how, e.g. the name ends in `_test` or `_dev`].
- Create data: [e.g. `npm run seed:dev` — one test user and three orders]
- Test account: [the variable names that hold it, never the values]

## 3. Checks

Run the rows the change can affect, plus the smoke row every time. Add a row when a new feature has none.

| Area | Do | Expect |
|:---|:---|:---|
| Smoke | [e.g. log in, open the order list] | [e.g. three orders, no errors in the console or the log] |
| [e.g. Refunds] | [e.g. `POST /api/refunds` for a paid order] | [e.g. 201; one new `refunds` row; the order is `REFUNDED`; the order page shows it] |
| [e.g. Refunds, error case] | [e.g. send the same refund again] | [e.g. 409; no new row] |

## 4. Evidence

Show for each check: what was run, the actual result (response, query result, log line or screenshot) and pass / fail. "Verified" without output does not count. Mask secrets and personal data. List every check that was skipped, with the reason.

## 5. Stop

[e.g. stop the dev server, `docker compose stop db`.] Stop only what this run started, and remove only the data it created.
