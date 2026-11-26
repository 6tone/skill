# Skill Pack — Maintainer Instructions

This repo **is** the shared skill pack. It is not a project that installs it: `templates/AGENTS.md` and `templates/claude-settings.json` are templates, not rules for this repo.

## Rules while editing the pack

- **Git**: never `git add`, `git commit`, `git push` without an explicit instruction. Commit messages follow the `git-commit` skill (Commitizen, Traditional Chinese subject for behaviour changes, no AI trailers).
- **Real IP**: the machine-wide rule in `~/.claude/CLAUDE.md` applies here too — before contacting a restricted or unknown site from this machine, tell the user and wait for their go-ahead.
- **Skill format**: one folder per skill, `skills/<name>/SKILL.md`, frontmatter `name` equal to the folder name and a specific `description` (it is the trigger).
- **Keep skills project-agnostic**: no domain words from a real project (bets, settlements, game IDs, internal helper names). Use the generic e-commerce model (orders, products, refunds).
- **Cross-shell commands**: every command a skill tells an agent to run must work in Windows PowerShell 5.1 or have a PowerShell variant next to the bash one.
- **One source of truth**: a rule lives in one skill; others link to it by skill name and section.
- After a change that alters rules, add a row to the README version history, set the `pack-template` marker in `templates/AGENTS.md` to the new version, and remind the user that installed projects need `AGENTS.md` / `.claude/settings.json` merged by hand (README → Upgrading).
