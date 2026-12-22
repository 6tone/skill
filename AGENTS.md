# Skill Pack — Maintainer Instructions

This repo **is** the shared skill pack. It is not a project that installs it: everything under `templates/` and `adapters/` is a template for projects, not a rule for this repo. (`CLAUDE.md` here only points Claude Code at this file.)

## Rules while editing the pack

- **Git**: never `git add`, `git commit`, `git push` without an explicit instruction. Commit messages follow the `git-commit` skill (Commitizen, Traditional Chinese subject for every type, no AI trailers). Unrelated changes go in separate commits.
- **Real IP**: the machine-wide rule (`templates/machine-rules.md`) applies here too — before contacting a restricted or unknown site from this machine, tell the user and wait for their go-ahead.
- **Tool- and model-agnostic**: `skills/` and `templates/` name no AI tool or model and rely on no tool-only feature. Say "the agent", "web-fetch tools", "the tool's plan feature". Anything tool-specific — install paths, entry files, permission configs, user-level rule locations — lives in `adapters/<tool>/`. A tool name may appear elsewhere only as a neutral example in a list.
- **Skill format**: one folder per skill, `skills/<name>/SKILL.md`, frontmatter `name` equal to the folder name and a specific `description` (it is the trigger).
- **Keep skills project-agnostic**: no domain words from a real project (bets, settlements, game IDs, internal helper names). Use the generic e-commerce model (orders, products, refunds).
- **Cross-shell commands**: every command a skill tells an agent to run must work in Windows PowerShell 5.1 or have a PowerShell variant next to the bash one. `install.ps1` stays ASCII-only (PowerShell 5.1 misreads UTF-8 without a BOM).
- **Enforce before writing**: before adding a rule, check whether a permission rule, an install check or example test code can enforce it; write it only for the rest. Keep the README table "What enforces each rule" in step.
- **One source of truth**: a rule lives in one skill; others link to it by skill name and section. Exception: Hard Rules 7 and 8 exist twice on purpose — `templates/AGENTS.md` (per project) and `templates/machine-rules.md` (per machine). Change both together.
- **Section numbers are referenced across files** (e.g. "the `testing` skill, Section 12", "`architecture` skill 3-B-2", "`AGENTS.md` Section 2"). Add a new section at the end rather than inserting one. If a section is renumbered or removed, search `skills/`, `templates/`, `adapters/` and `README.md` for references to that file (e.g. `` `testing` skill ``, `danger-zone 6.2`) and fix every one in the same commit.
- **Adapters**: one folder per tool with `install.txt` (what install does) and `README.md` (what the tool reads, enforcement, where machine-wide rules go). A new tool needs only a new folder — never a change to `skills/` or `templates/`. The `install.txt` actions are documented in the README (Adding an adapter); both install scripts must support the same actions.
- After a change that alters rules, add a row to the README version history, set the `pack-template` marker in `templates/AGENTS.md` to the new version, and remind the user that installed projects need `AGENTS.md` and adapter rule files (e.g. `.claude/settings.json`) merged by hand (README → Upgrading).
