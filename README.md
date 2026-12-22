# 🏛️ Universal AI Skill Pack

> **Design Principles**
> - **Project-agnostic**: the pack is never edited inside a project; each project declares its own facts in its root `AGENTS.md`.
> - **Tool- and model-agnostic**: skills and templates name no AI tool or model. Everything tool-specific lives in an optional adapter under `adapters/<tool>/`.
>
> **Format**: every skill is a folder with a `SKILL.md` (YAML frontmatter `name` + `description`), following the [Agent Skills](https://agentskills.io) standard. Tools that support it load skills on demand from their descriptions; for other tools, `AGENTS.md` tells the agent where to open them.

---

## 📐 How It Fits Together

| Layer | Lives in the project at | Loaded | Owner |
|:---|:---|:---|:---|
| Always-on rules (project context, trust boundary, hard rules) | `AGENTS.md` | Every turn | Project (from `templates/AGENTS.md`) |
| Skills (workflows, standards) | `.agents/skills/<name>/SKILL.md` | On demand | **Pack** (copied by install) |
| Project skills (the project's own rules for some tasks) | Source: `docs/agent-skills/project-<name>/SKILL.md`; copies next to the pack skills | On demand | Project (copied by install) |
| Glossary | `docs/glossary.md` | When an agent meets an unknown term | Project (from `templates/glossary.md`) |
| Tool adapter (entry file, own skills folder, permission rules) | Depends on the tool — see its adapter | Depends on the tool | Project (from `adapters/<tool>/`) |
| Machine-wide rules | The tool's user-level instructions | Every session on this machine | User (from `templates/machine-rules.md`) |

- Rules written in Markdown are requests, not guarantees. Anything that must never happen also belongs in the tool's own enforcement (permission rules, terminal deny list) — each adapter README says how, and **What enforces each rule** below lists where every kind of rule stands.
- Keep `AGENTS.md` short (target < 150 lines, 24KB at most): some tools truncate or follow long rule files poorly. Move task-specific material into skills.

### Adapters

| Adapter | What it adds |
|:---|:---|
| [`claude-code`](adapters/claude-code/README.md) | `CLAUDE.md` = `@AGENTS.md`, a skills copy in `.claude/skills/`, `.claude/settings.json` permission rules |
| [`antigravity`](adapters/antigravity/README.md) | Nothing to install (reads `AGENTS.md` and `.agents/skills/` natively); a terminal deny list to set in the IDE |

Another tool: add an adapter (see **Adding an adapter** below) — `skills/` and `templates/` stay as they are.

---

## 🚀 Install / Upgrade

Keep this pack anywhere (e.g. `~/ai-skill-pack`), then run from the project root:

```powershell
# Windows PowerShell — all adapters
powershell -ExecutionPolicy Bypass -File C:\path\to\ai-skill-pack\install.ps1 -Target .

# Only some adapters
powershell -ExecutionPolicy Bypass -File C:\path\to\ai-skill-pack\install.ps1 -Target . -Tools claude-code
```

```bash
# macOS / Linux / Git Bash — all adapters
bash ~/ai-skill-pack/install.sh .

# Only some adapters
bash ~/ai-skill-pack/install.sh . --tools claude-code,antigravity
```

- **Core** (always): skills → `.agents/skills/`; `AGENTS.md`; `docs/glossary.md`.
- **Adapters**: every adapter unless `-Tools` / `--tools` names a subset.
- **Skills** are replaced on every run → re-run to upgrade after changing the pack. A skill deleted or renamed in the pack is **not** removed from projects: install lists every skill folder that is in neither the pack nor `docs/agent-skills/`; delete the stale ones by hand. An unknown option or a second target directory stops install with an error.
- **Project skills** in `docs/agent-skills/` are copied next to the pack skills on every run (see **Extending the pack in a project** below).
- **Project files** (`AGENTS.md`, `docs/glossary.md`, adapter files such as an entry file or a permission rules file) are created only if missing and never overwritten. When they exist, install reports what the templates added since (see Upgrading below).
- Changes to **pack** skills are made and committed **in this pack's repo only**, never in a project.

### Keeping the pack out of the project's version control

Add this to the project's `.gitignore` so skill history stays in the pack's own repo:

```gitignore
# the pack itself, if cloned inside the project
.ai/
# installed skills (core)
.agents/
# installed skills copies made by adapters (see each adapter README)
.claude/skills/
```

> `.gitignore` has no trailing comments — `# ...` must sit on its own line, or it becomes part of the pattern.

Each clone of the project then needs one install run to get the skills back.
`AGENTS.md`, `docs/glossary.md`, `docs/agent-skills/` and the adapter's project files hold project-specific content: commit them with the project, or ignore them too if the project should carry no agent files at all.

After the first install, fill in every `[...]` placeholder in `AGENTS.md` and `docs/glossary.md`.

### Upgrading projects that were installed earlier

Install never overwrites project files, so rule changes in `templates/` or `adapters/` do **not** reach existing projects. Re-running install tells you when a project is behind:

- **`AGENTS.md`** — the template carries a `<!-- pack-template: vX.Y -->` marker. If the project's marker differs (or is missing), install warns; read the Version History rows since that version, merge the rules by hand, then update the project's marker.
- **Adapter rules files** (e.g. `.claude/settings.json`) — install lists every template rule the project's file does not contain, with its list (`allow` / `deny` / `ask`). A template `deny` rule counts as present only in the project's `deny` list, so a rule the pack tightened (e.g. moved from `ask` to `deny`) keeps being reported until you move it. Any other rule counts as present in any list — a project may make it stricter on purpose.
- **Required lines** (e.g. `@AGENTS.md` in `CLAUDE.md`) — install warns when one is missing.

To see the full text differences, diff the template against the project's copy:

```bash
git diff --no-index "$HOME/ai-skill-pack/templates/AGENTS.md" AGENTS.md
git diff --no-index "$HOME/ai-skill-pack/adapters/claude-code/settings.json" .claude/settings.json
```

### Extending the pack in a project

Pack skills stay generic. A project's own rules go in one of three places, chosen by **how many tasks need them**, then by length:

| Rule | Goes in |
|:---|:---|
| Every task must follow it, 1–2 lines (e.g. "amounts are integers in the smallest currency unit") | `AGENTS.md` Section 2 |
| Only some tasks need it, or it has steps, states or checklists (e.g. the refund flow) | A project skill: `docs/agent-skills/project-<name>/SKILL.md` |
| A term | `docs/glossary.md` |

Review Section 2 when it passes about 10–15 lines or `AGENTS.md` nears 150 lines. When a second project needs the same project skill, move its general part into the pack (generic e-commerce examples, as for every pack skill) and keep only the project's part.

Project skills:

- Start from `templates/project-skill.md`. The folder name and frontmatter `name` start with `project-`.
- `docs/agent-skills/` is the only copy to edit; commit it with the project. Install copies each skill into `.agents/skills/` and every adapter's skills folder, adding a "generated copy" note after the frontmatter. After editing, re-run install.
- List each one in `AGENTS.md` Section 6 with its source path, so tools that do not load skills by themselves open the source. Keep its key invariants in Section 2 as well.
- Install stops when a project skill has a pack skill's name, warns when a name lacks the `project-` prefix or the frontmatter `name` differs from the folder name, and skips (with a warning) files and folders without a `SKILL.md`. It never edits `docs/agent-skills/`.
- Adding, changing, moving or deleting a project skill or an `AGENTS.md` rule is Red zone: the agent proposes it and waits for approval.

A project may tighten any pack rule. Relaxing one goes **only in `AGENTS.md` Section 2** (always loaded — a project skill is not loaded for every task), naming the skill, section and reason. Hard Rules (and the `danger-zone` sections that restate them) are never relaxed; the agent never proposes relaxing `danger-zone`, `testing` Section 12 or `security-guidelines` — only the user may. Without such a line, the stricter rule applies.

**Write `project-verify` first.** It is the most useful project skill: how to start the app, create test data, exercise the change and what evidence to show, so the agent can prove its own work instead of leaving that to you. Start from `templates/project-verify.md` as soon as the app runs locally. `AGENTS.md` (Validation) and `testing` Section 13 make the agent follow it before reporting a behaviour change as done.

### What enforces each rule

A written rule can be missed, go stale and costs context on every task. When a mistake keeps coming back, move the fix up instead of adding a sentence: a design that makes it impossible → a type, lint, hook or permission rule → a test → written rules.

| Rule | Enforced by | To make it stronger |
|:---|:---|:---|
| No force push, `git add .` / `-A`, `git commit -a`; no reading or editing `.env`; no editing `.vscode/` or files inside `.git/`; no remote shells | Permission rules: `deny` | Branch protection on the Git host |
| Commits, package changes, builds, deletes (`rm -r`, any `Remove-Item`), `git reset --hard`, `curl` and similar need approval | Permission rules: `ask` | — |
| Tests never touch a real database or network | Test setup code from the `testing` skill, once the project has it | — |
| Project skill names; projects behind the pack | Install checks and warnings | — |
| Commit message format | Written rule | A `commit-msg` hook (e.g. commitlint) |
| No secrets in commits | Written rule, `ask` on `git add` | `.gitignore`, a secret scanner in a pre-commit hook or CI |
| No suppression comments, no `skip` / `only` in tests | Written rule | Lint rules in CI |
| No production database; ask before destructive statements | Written rule | Credentials that reach dev / test only, a database account without `DROP` / `TRUNCATE`, tool rules for the connector (claude-code adapter README) |
| When to ask, trust zones for code changes, naming, assertion quality | Written rule | Needs judgement: stays written |

Permission rules are those of the `claude-code` adapter; for `antigravity` the terminal deny list is set by hand, and a tool without an adapter has only the written rules. Hooks, linters and CI checks belong to the project: adding them needs approval there (packages and CI config are Red zone).

### Giving the agent a task

For a larger change, or a task handed to a new chat or another agent, state:

| Item | Example |
|:---|:---|
| Goal | Customers can refund part of an order |
| Done condition (pass / fail) | After refunding one item the order total is reduced by its price and the status is `PARTIALLY_REFUNDED` |
| Evidence | Test output, plus the response of one real API call |
| What you know | The logic is in `refundService.js`; the payment provider supports partial refunds |
| Limits | No schema change; do not touch `paymentService` |

Leave out the order of steps, guesses about the cause (or mark them as guesses) and vague endings such as "until it works". Small changes need none of this.

### Machine-wide rules (user level)

Some rules protect the machine, not a project — Hard Rule 7 (never expose the real IP to restricted sites) and Hard Rule 8 (no remote shells). `templates/machine-rules.md` holds them in tool-neutral form. Copy it into each AI tool's **user-level** instructions so it applies in every folder, including projects that never ran install and this pack's own repo. Where that file lives, and any matching user-level enforcement, is in each adapter README.

### Adding an adapter

Create `adapters/<tool>/` with:

- `README.md` — what the tool reads, what install adds, how to enforce the hard rules, where machine-wide rules go, tool notes (plan / summary features, length limits).
- `install.txt` — one action per line (`#` starts a comment). Paths in the first argument are relative to the adapter folder, destinations relative to the project:

| Action | Meaning |
|:---|:---|
| `skills <dir>` | Copy every pack skill and every project skill (`docs/agent-skills/`) into `<dir>/<name>/` (same-name skills replaced) — for tools that do not read `.agents/skills/` |
| `file <src> <dest>` | Copy `<src>` to `<dest>` if `<dest>` is missing |
| `rules <src> <dest>` | Like `file`; if `<dest>` exists, list the template's rules it lacks (one quoted rule per line in `<src>`) |
| `require-line <file> <text>` | Warn if the project's `<file>` has no line starting with `<text>` |
| `note <text>` | Print a reminder after install |

Both `install.ps1` and `install.sh` read the same file; an unknown action stops the install.

---

## 📑 Skill Index

### 🔴 Governance

| Skill | Core Responsibility |
|:---|:---|
| `architecture` | Directory Rules, SoC, DB/No-DB Branches, Deploy Version Consistency |
| `coding-standards` | Layered Architecture, SRP, Naming, Error Handling |
| `security-guidelines` | Data Masking, Secrets Management, CORS, Rate Limiting, SSRF |
| `danger-zone` | Prohibited Terminal / Git / DB Operations, Real-IP Protection |
| `logging` | Log Levels, Structured JSON, PII Masking, Error Code Design |

The trust boundary, approval keywords and working style are always-on and live in `templates/AGENTS.md`.

### 🟡 Workflows

| Skill | Core Responsibility |
|:---|:---|
| `git-commit` | Commitizen Format, Confirmation Flow, Anti-automation |
| `create-pull-request` | Branch Push, PR Title/Body Generation, Confirmation Flow |
| `testing` | Decision Tree, Test Execution, Debug Workflows, Coverage |
| `ci-fix` | CI Log Diagnosis, Test/Lint/Build/Env Fixes |
| `web-performance-audit` | Lighthouse / CWV Audit, Bundle Analysis, Fix Patterns |

There is no routing index: a skill's `description` is its trigger, so keep it specific. `AGENTS.md` Section 6 also lists every skill with when to use it, for tools that do not load skills by themselves.

---

## 🗂️ Pack Layout

```
ai-skill-pack/
├── AGENTS.md                     ← rules for editing the pack itself (not installed)
├── CLAUDE.md                     ← "@AGENTS.md" so Claude Code also reads those rules
├── README.md
├── install.ps1 / install.sh      ← core install + adapters
├── .githooks/commit-msg          ← checks this repo's commit messages (not installed)
├── scripts/check.sh              ← checks the pack itself (not installed)
├── scripts/check-commits.sh      ← runs the commit hook on existing commits (used by CI)
├── .github/workflows/check.yml   ← CI: runs both scripts on every push
├── skills/
│   └── <skill-name>/SKILL.md     ← name in frontmatter must match the folder name
├── templates/                    ← tool-neutral
│   ├── AGENTS.md                 ← always-on rules + Project Context placeholders
│   ├── glossary.md               ← installed to docs/glossary.md
│   ├── project-skill.md          ← starting point for a project skill (not installed)
│   ├── project-verify.md         ← starting point for the project-verify skill (not installed)
│   └── machine-rules.md          ← copied by hand into each tool's user-level instructions
└── adapters/                     ← tool-specific, optional
    └── <tool>/
        ├── README.md
        ├── install.txt           ← what install does for this tool
        └── ...                   ← files it installs (e.g. claude-code: CLAUDE.md, settings.json)
```

The commit hook is for maintaining the pack and is off in a new clone. Turn it on once per clone:

```bash
git config core.hooksPath .githooks
```

Before committing a change to the pack, check it from the repo root. It only reads the repo and lists every problem it finds:

```bash
sh scripts/check.sh
```

```powershell
# Windows PowerShell: use the sh that comes with Git
& "C:\Program Files\Git\bin\sh.exe" scripts/check.sh
```

CI runs the same check on every push, and runs the commit hook again on the pushed commits, because `--no-verify` skips it locally.

---

## 🔁 Version History

| Version | Date | Description |
|:---|:---|:---|
| v1.0 – v1.4 | 2026-08-18 – 2026-08-21 | Early iterations (exact dates per version not recorded): frontmatter on all skills; added create-pull-request, ci-fix, web-performance-audit, logging, glossary template, INDEX routing; cross-file de-duplication |
| v2.0 | 2026-10-16 | Restructured for Claude Code + Antigravity: skills moved to `skills/<name>/SKILL.md`; `sop.md` and `.cursorrules` merged into `templates/AGENTS.md`; INDEX routing replaced by native skill discovery; project placeholders moved to `AGENTS.md`; added install scripts and Claude Code permission template |
| v2.1 | 2026-11-26 | Hard Rule 7 (real-IP protection) + danger-zone 6.2; testing guards against non-test DBs and blocks real network; SSRF + schema validation in security; auth token modes in architecture; cross-shell commit / PR commands; stricter git and `.env` permission rules; removed leftover `sop.md` / `INDEX.md`; user-level rules section |
| v2.2 | 2026-11-26 | Hard Rule 7 changed from "ask and wait for VPN" to "notify, remind about the VPN, wait for the go-ahead"; own servers (ssh without notice) split from network targets in `AGENTS.md` Section 2; reputation judged by who runs a site, not its host; rule applies only on the user's computer. Unlisted changes default to Yellow; approval keywords scoped to the plan just proposed; `.env` never edited by the agent; secret values never printed; `git reset --hard` / `git branch -D` allowed after the user agrees (deny → ask); npm aliases, `npm ci` and `npx` of uninstalled packages need approval; `ssh` / `scp` / `rsync` are `ask` rules; `.env` deny rules cover subdirectories. Testing: one DB per Jest worker, name must end with `_test`. "push" alone means push only (then ask about a PR); pushing to the default branch allowed after the user agrees. Install reports a `pack-template` marker mismatch in `AGENTS.md` and template rules missing from `.claude/settings.json`. `X-Server-Id` restart detection replaced by a deploy version check (`architecture` 3-C, `X-App-Version` from `APP_VERSION`): one-release projects reject outdated clients with `409` and reload once, keeping the login; separate frontend teams only receive the version header |
| v2.3 | 2026-11-26 | Tool- and model-agnostic: skills and `templates/` name no AI tool; tool-specific files moved to `adapters/<tool>/` (`claude-code`: `CLAUDE.md`, `settings.json` — formerly `templates/CLAUDE.md` and `templates/claude-settings.json`; `antigravity`: terminal deny list). `.agents/skills/` is the core skills location; adapters add tool-specific copies. Install applies all adapters by default, `-Tools` / `--tools` picks a subset; adapter actions declared in `install.txt`. New `templates/machine-rules.md` for user-level rules. Pack maintainer rules moved from `CLAUDE.md` to `AGENTS.md`. git-commit bans every AI tool's signature, not one tool's |
| v2.4 | 2026-11-26 | `AGENTS.md`: scope check before the trust zones (analyse / review / explain / discuss authorizes reading and reporting only); agreeing with a finding is not approval to fix it; within a task, ask again when the action, target or impact changes; Rule 4 separates editing `.git/` files from git commands; Rule 7 states a VPN never lifts the production ban (also in `machine-rules.md` and danger-zone 6.2); workspace cleanup limited to files the agent created; new Validation rule. Adopted from a reviewed draft; its removal of the big-site exemption and of the approval keyword list was not adopted |
| v2.5 | 2026-11-26 | Hard Rule 7 / `machine-rules.md` / danger-zone 6.2: mention the exit region when a site needs one; on 403, 429, CAPTCHA or region block stop and report — no retries, no IP / proxy / region changes. Rule 5 and danger-zone 6.1 cover every tool, not just the terminal. Red zone lists package updates (any package manager) and build / release commands; Rule 2 and danger-zone Section 1 cover every package manager and one-off runners (`pnpm dlx`, `yarn dlx`, `pipx run`). `git checkout .` and `git stash drop` / `clear` need asking. danger-zone Section 5 no longer tells the agent to write `.env`. `AGENTS.md` Section 6 triggers fixed (git-commit only on an explicit request; danger-zone includes network commands); an unfilled glossary is not relied on. testing: `afterAll` re-checks the live database name before dropping; nock ≥ 14 for native `fetch`. create-pull-request: push-only runs all pre-flight steps. security: CORS example supports cookie mode (`credentials`, CSRF header). logging: Pino redacts top-level `password` / `token` and cookies; Pino argument order. web-performance-audit: INP cannot be measured by a plain Lighthouse run. ci-fix: PowerShell variants for `head`. claude-code adapter: deny `.vscode/` edits, ask for `git checkout .` / `git stash drop` / `clear` and the full pnpm family; antigravity deny list updated. New Hard Rule 8 / danger-zone 6.3 / `machine-rules.md`: the agent never runs `ssh` / `scp` / `sftp` / `rsync` — it writes server-side commands for the user; claude-code adapter moves them from `ask` to `deny`. `AGENTS.md` Section 2 "Own servers" replaced by "Test endpoints" (local, dev or staging only, no notice for test requests) |
| v2.6 | 2026-11-26 | Install: a template `deny` rule counts as present only in the project's `deny` list, so tightened rules (v2.5 ssh: ask → deny) are reported. testing: `loadEnv.js` refuses a missing or non-`_test` `DB_URI` before any test or app code runs; nock localhost rule anchored. Rule 7 / `machine-rules.md` / danger-zone: neither a VPN nor a go-ahead lifts the production ban. coding-standards: token handling follows the auth mode. claude-code adapter, checked against the Claude Code permission docs: `.env` / `.env.*` blocked by pattern with `.env.example` / `.env.test` carved out; every remote-shell form (`.exe`, PuTTY, cloud CLI sessions) denied; `git -C` / `git -c` ask; yarn, pip, bun and other recursive `rm` spellings ask; README explains how rules match. antigravity deny list extended to match. danger-zone title; create-pull-request derives the base branch and escapes quotes for glab on PowerShell < 7.3. `.gitattributes` keeps `*.sh` LF |
| v2.7 | 2026-12-16 | Guards against common AI failure modes in testing and reporting. testing: new Section 12 Test Integrity — ask before loosening an assertion, changing an expected value, skipping or deleting a test, changing coverage settings or changing product code only to pass (except assertions for behaviour the user asked to change, which are listed); every test needs an exact assertion (`toBeDefined`, `toBeTruthy`, `not.toThrow`, bare `toHaveBeenCalled()` or a status code alone do not count); cases listed as normal / boundary / error, each tested or marked N/A with a reason; concurrency tested against the test DB; many targets listed first and ticked off. New Section 13 Before Reporting checklist; header points to both. Examples fixed: token decoded instead of `toBeDefined`, error envelope checked, refund asserts the arguments written to the model instead of the mock's own return value, plus an already-refunded case that writes nothing. Section 7: never mock the unit under test; integration tests mock only external I/O. coding-standards: new Section 10 — suppression comments (`@ts-ignore`, `eslint-disable`, coverage ignores, …) need asking. ci-fix links its skip anti-pattern to testing Section 12. logging: `SYSTEM_UPSTREAM_ERROR`. `AGENTS.md` Validation: report only what the output shows, quote summary and failures, untested code is unverified; Do not guess: plans, specs, earlier agent output and request claims are checked, with risks or contradictions listed before acting |
| v2.8 | 2026-12-21 | Fixes from an outside review. testing: coverage table splits API routes with logic (happy + error path) from pure proxies (one happy path, as Section 1); `HAS_DATABASE` points to `AGENTS.md` Project Context; AAA allows Act + Assert in one statement for throw / reject checks; description sends CI-only failures to `ci-fix`. `curl \| bash` moved from danger-zone's database section and `AGENTS.md` Rule 5 to danger-zone Section 5 and Rule 2 (running unread third-party code), with `irm \| iex` added: download, show, run only after approval. danger-zone: fallback when `AGENTS.md` is missing or its Section 2 is unfilled — notify before any request leaving the machine except localhost and reputable companies; schema, top-level directory and docker / CI changes need approval. Install: an unknown option or a second target directory is an error (`install.ps1` gets `[CmdletBinding()]`); skill folders not in the pack are listed, never deleted; header says skill folders belong to the pack. git-commit: every subject in Traditional Chinese with code identifiers kept as is; "打包" is no longer a trigger; create-pull-request links to it for PR titles. Maintainer rules: commit language updated; new sections go at the end, and renumbering means fixing every cross-file reference |
| v2.9 | 2026-12-21 | Project skills: a project's own skills live in `docs/agent-skills/project-<name>/SKILL.md` (committed with the project); install copies them into `.agents/skills/` and every adapter's skills folder with a "generated copy" note after the frontmatter, stops on a pack skill's name, warns on a missing `project-` prefix and skips entries without `SKILL.md`; the stale-skill warning now covers both sources. `AGENTS.md`: Section 6 separates pack skills (edit in the pack) from project skills (edit the source, re-run install, list with source path) and says what goes in Section 2 vs a project skill; Section 2 is the only place to relax a pack rule (skill, section, reason; Hard Rules never; the agent never proposes relaxing `danger-zone`, `testing` Section 12 or `security-guidelines`); changing agent rules (`AGENTS.md`, project skills) is Red. New `templates/project-skill.md`; README section "Extending the pack in a project" |
| v2.10 | 2026-12-21 | Fixes from an outside review. create-pull-request: the `refactor` example subject is in Traditional Chinese like the others; `glab mr create` no longer passes `--remove-source-branch` (deleting the branch after merge is the repository's or the user's choice). security-guidelines: the SSRF example also checks that the resolved path stays under the upstream base path (`/admin` or `../admin` left `/v1/` on the same host) and passes a message to `AppError`; logging lists `SYSTEM_UPSTREAM_FORBIDDEN`. logging: `maskEmail` returns `[REDACTED]` for an empty, non-string or `@`-less value instead of throwing or printing `undefined`. testing: note that multi-host (replica set) URIs fail `new URL()` in `loadEnv.js` / `setup.js`. `bunx` listed with the other one-off runners in danger-zone Section 1 and `AGENTS.md` Rule 2; claude-code adapter asks for `pnpm build *` (Bash and PowerShell) |
| v2.11 | 2026-12-22 | Asking and verifying. `AGENTS.md` Section 5: "Do not guess" now says when to ask (look it up first; ask when answers would change behaviour, scope or data, and always for money, permissions, deletion or business rules; otherwise state the assumption) and how (all at once, lettered options, one recommendation); its second half is now "Check inputs"; new "Done condition" and "Repeated mistakes" (fix by design, then type / lint / hook / permission rule, then test, written rules last); Validation follows the project's `project-verify` skill when it has one, else says the change was not checked in the running app. Section 6 gets a `project-verify` row. New `templates/project-verify.md`; `testing` Section 13 checks it. Install warns when a project skill's frontmatter `name` differs from its folder name. README: "What enforces each rule" and "Giving the agent a task". Fixes from an outside review — claude-code adapter denies `Edit(**/.git/**)`; the antigravity deny list matches it again and names Hard Rule 8; `install.sh` no longer reports present `deny` rules as missing when a project rule contains `]`. danger-zone: production DB ban covers every tool, destructive statements on other databases need asking (SQL examples added), deleting `node_modules` needs telling, not approval, `bun` listed. `AGENTS.md` Rule 7: give the exact command; a go-ahead covers that request only. git-commit: formatting and lint fixes are `chore`, as in ci-fix. security-guidelines: the global handler must map `ZodError` to `400`. logging: `SYSTEM_CLIENT_OUTDATED`, more fields in the Pino redact list. testing: flaky tests also need DB and cache cleanup |
| v2.12 | 2026-12-22 | Database connections. `AGENTS.md` Rule 5 bans production databases including reads, matching danger-zone Section 4 (v2.11 only changed the latter); a connection that is neither listed nor the project's own database on this machine, or whose environment is unclear, counts as production. Section 2 gets a "Dev / test databases" list, connectors such as MCP servers included: no notice, reads free, writes within the task are reported, destructive statements ask first (danger-zone Section 4; Rule 7, danger-zone 6.2 and `machine-rules.md` exempt them from the IP notice). danger-zone's description triggers on any production database access. claude-code adapter README: how to limit an MCP database server |
