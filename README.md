# 🏛️ Universal AI Skill Pack — Claude Code + Antigravity

> **Design Principle**: Project-agnostic. The pack is never edited inside a project; each project declares its own facts in its root `AGENTS.md`.
> **Format**: Every skill is a folder with a `SKILL.md` (YAML frontmatter `name` + `description`), following the [Agent Skills](https://agentskills.io) standard. Both Claude Code and Antigravity load skills on demand from their descriptions.

---

## 📐 How It Fits Together

| Layer | Lives in | Loaded | Owner |
|:---|:---|:---|:---|
| Always-on rules (project context, trust boundary, hard rules) | Project root `AGENTS.md` | Every turn | Project (from `templates/AGENTS.md`) |
| Claude Code entry | Project root `CLAUDE.md` = `@AGENTS.md` | Every turn | Project |
| Skills (workflows, standards) | `.claude/skills/<name>/` and `.agents/skills/<name>/` | On demand | **Pack** (copied by install) |
| Glossary | `docs/glossary.md` | When an agent meets an unknown term | Project |
| Hard enforcement (Claude Code) | `.claude/settings.json` permissions | Always | Project (from `templates/claude-settings.json`) |

### What each tool reads

| | Claude Code | Antigravity |
|:---|:---|:---|
| Entry file | `CLAUDE.md` (imports `AGENTS.md`) | `AGENTS.md` |
| Skills | `.claude/skills/<name>/SKILL.md` | `.agents/skills/<name>/SKILL.md` |
| Hard enforcement | `.claude/settings.json` deny/ask rules | Terminal command allow/deny settings in the IDE |

- Claude Code reads `AGENTS.md` directly only when **no** `CLAUDE.md` / `CLAUDE.local.md` exists in the working directory or above it. The one-line `CLAUDE.md` makes loading reliable either way.
- Claude Code never reads anything under `.agents/`, and Antigravity never reads `.claude/`. That is why skills are installed twice.
- Antigravity truncates any rule file over **24KB**, and Claude Code adherence drops past ~200 lines. Keep `AGENTS.md` short; move task-specific material into skills.
- Rules written in Markdown are requests, not guarantees. Put anything that must never happen into `.claude/settings.json` (Claude Code) and the Antigravity terminal policy.

---

## 🚀 Install / Upgrade

Keep this pack anywhere (e.g. `~/ai-skill-pack`), then run from the project root:

```powershell
# Windows PowerShell
powershell -ExecutionPolicy Bypass -File C:\path\to\ai-skill-pack\install.ps1 -Target .
```

```bash
# macOS / Linux / Git Bash
bash ~/ai-skill-pack/install.sh .
```

- **Skills** are replaced on every run → re-run to upgrade after changing the pack.
- **Project files** (`AGENTS.md`, `CLAUDE.md`, `docs/glossary.md`, `.claude/settings.json`) are created only if missing and never overwritten. When they exist, install reports what the templates added since (see Upgrading below).
- A skill deleted from the pack is **not** removed from projects; delete it there by hand.
- Changes to skills are made and committed **in this pack's repo only**, never in a project.

### Keeping the pack out of the project's version control

Add this to the project's `.gitignore` so skill history stays in the pack's own repo:

```gitignore
# the pack itself, if cloned inside the project
.ai/
# installed copies
.claude/skills/
.agents/
```

> `.gitignore` has no trailing comments — `# ...` must sit on its own line, or it becomes part of the pattern.

Each clone of the project then needs one install run to get the skills back.
`AGENTS.md`, `CLAUDE.md`, `docs/glossary.md` and `.claude/settings.json` hold project-specific content: commit them with the project, or ignore them too if the project should carry no agent files at all.

After the first install, fill in every `[...]` placeholder in `AGENTS.md` and `docs/glossary.md`.

### Upgrading projects that were installed earlier

Install never overwrites `AGENTS.md` or `.claude/settings.json`, so rule changes in `templates/` do **not** reach existing projects. Re-running install tells you when a project is behind:

- **`AGENTS.md`** — the template carries a `<!-- pack-template: vX.Y -->` marker. If the project's marker differs (or is missing), install warns; read the Version History rows since that version, merge the rules by hand, then update the project's marker.
- **`.claude/settings.json`** — install lists every template permission rule the project's file does not contain, with its list (`allow` / `deny` / `ask`). A rule found in any list counts as present.

To see the full text differences, diff the template against the project's copy:

```bash
git diff --no-index ~/ai-skill-pack/templates/AGENTS.md AGENTS.md
git diff --no-index ~/ai-skill-pack/templates/claude-settings.json .claude/settings.json
```

### Machine-wide rules (user level)

Some rules protect the machine, not a project — e.g. Hard Rule 7 (never expose the real IP to restricted sites). Put those in the **user-level** Claude Code files as well, so they apply in every folder, including projects that never ran install and this pack's own repo:

| File | Holds |
|:---|:---|
| `~/.claude/CLAUDE.md` | The rule text (loaded in every session) |
| `~/.claude/settings.json` | The `ask` rules for `curl` / `wget` / `Invoke-WebRequest` / `Invoke-RestMethod` / `ssh` / `scp` / `rsync` |

Antigravity has no user-level equivalent: keep the rule in each project's `AGENTS.md` and add `curl` / `wget` / `Invoke-WebRequest` / `ssh` to its terminal deny list.

---

## 📑 Skill Index

### 🔴 Governance

| Skill | Core Responsibility |
|:---|:---|
| `architecture` | Directory Rules, SoC, DB/No-DB Branches |
| `coding-standards` | Layered Architecture, SRP, Naming, Error Handling |
| `security-guidelines` | Data Masking, Secrets Management, CORS, Rate Limiting |
| `danger-zone` | Prohibited Terminal / Git / DB Operations |
| `logging` | Log Levels, Structured JSON, PII Masking, Error Code Design |

The trust boundary, approval keywords and working style (formerly `sop.md`) are always-on and live in `templates/AGENTS.md`.

### 🟡 Workflows

| Skill | Core Responsibility |
|:---|:---|
| `git-commit` | Commitizen Format, Confirmation Flow, Anti-automation |
| `create-pull-request` | Branch Push, PR Title/Body Generation, Confirmation Flow |
| `testing` | Decision Tree, Test Execution, Debug Workflows, Coverage |
| `ci-fix` | CI Log Diagnosis, Test/Lint/Build/Env Fixes |
| `web-performance-audit` | Lighthouse / CWV Audit, Bundle Analysis, Fix Patterns |

There is no routing index anymore: both tools show agents each skill's `description` and load the full `SKILL.md` when a task matches. A skill's `description` is therefore its trigger — keep it specific.

---

## 🗂️ Pack Layout

```
ai-skill-pack/
├── CLAUDE.md                     ← rules for editing the pack itself (not installed)
├── README.md
├── install.ps1 / install.sh
├── skills/
│   └── <skill-name>/SKILL.md     ← name in frontmatter must match the folder name
└── templates/
    ├── AGENTS.md                 ← always-on rules + Project Context placeholders
    ├── CLAUDE.md                 ← "@AGENTS.md"
    ├── glossary.md               ← installed to docs/glossary.md
    └── claude-settings.json      ← installed to .claude/settings.json
```

---

## 🔁 Version History

| Version | Date | Description |
|:---|:---|:---|
| v1.0 – v1.4 | 2026-08-18 – 2026-08-21 | Early iterations (exact dates per version not recorded): frontmatter on all skills; added create-pull-request, ci-fix, web-performance-audit, logging, glossary template, INDEX routing; cross-file de-duplication |
| v2.0 | 2026-10-16 | Restructured for Claude Code + Antigravity: skills moved to `skills/<name>/SKILL.md`; `sop.md` and `.cursorrules` merged into `templates/AGENTS.md`; INDEX routing replaced by native skill discovery; project placeholders moved to `AGENTS.md`; added install scripts and Claude Code permission template |
| v2.1 | 2026-11-26 | Hard Rule 7 (real-IP protection) + danger-zone 6.2; testing guards against non-test DBs and blocks real network; SSRF + schema validation in security; auth token modes in architecture; cross-shell commit / PR commands; stricter git and `.env` permission rules; removed leftover `sop.md` / `INDEX.md`; user-level rules section |
| v2.2 | 2026-11-26 | Hard Rule 7 changed from "ask and wait for VPN" to "notify, remind about the VPN, wait for the go-ahead"; own servers (ssh without notice) split from network targets in `AGENTS.md` Section 2; reputation judged by who runs a site, not its host; rule applies only on the user's computer. Unlisted changes default to Yellow; approval keywords scoped to the plan just proposed; `.env` never edited by the agent; secret values never printed; `git reset --hard` / `git branch -D` allowed after the user agrees (deny → ask); npm aliases, `npm ci` and `npx` of uninstalled packages need approval; `ssh` / `scp` / `rsync` are `ask` rules; `.env` deny rules cover subdirectories. Testing: one DB per Jest worker, name must end with `_test`. "push" alone means push only (then ask about a PR); pushing to the default branch allowed after the user agrees. Install reports a `pack-template` marker mismatch in `AGENTS.md` and template rules missing from `.claude/settings.json`. `X-Server-Id` restart detection replaced by a deploy version check (`architecture` 3-C, `X-App-Version` from `APP_VERSION`): one-release projects reject outdated clients with `409` and reload once, keeping the login; separate frontend teams only receive the version header |
