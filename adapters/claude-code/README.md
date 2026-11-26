# Adapter: Claude Code

## What install adds

| `install.txt` action | Result in the project | Why |
|:---|:---|:---|
| `skills .claude/skills` | `.claude/skills/<name>/`, a copy of `.agents/skills/` | Claude Code loads skills only from `.claude/skills/` and never reads `.agents/` |
| `file CLAUDE.md` | `CLAUDE.md` containing `@AGENTS.md` (only if missing) | Claude Code reads `AGENTS.md` by itself only when no `CLAUDE.md` / `CLAUDE.local.md` exists in the folder or above it; the one-line import makes loading reliable either way |
| `require-line CLAUDE.md @AGENTS.md` | Warning if the project's `CLAUDE.md` lacks that line | Without it Claude Code skips the shared rules |
| `rules settings.json` | `.claude/settings.json` (only if missing); otherwise a list of template rules the project's file lacks | Hard enforcement — see below |

Add `.claude/skills/` to the project's `.gitignore` (installed copies). Commit `CLAUDE.md` and `.claude/settings.json` with the project.

## Enforcement: `settings.json`

Rules in `AGENTS.md` are requests; permission rules are enforced by Claude Code itself.

| List | Covers |
|:---|:---|
| `deny` | Force push (flag in any position, `+refspec`), staging everything (`git add .` / `-A` / `--all`, `git commit -a`), reading or editing `.env` files (any folder) |
| `ask` | Other git writes, `git reset --hard` / `git branch -D` / `git clean` / `git restore`, the npm install family and `npm run build`, `rm -rf` / `Remove-Item`, and every network command of Hard Rule 7 (`curl`, `wget`, `Invoke-WebRequest`, `Invoke-RestMethod`, `ssh`, `scp`, `rsync`) |
| `allow` | WebFetch for big-company documentation domains |

- A rule cannot tell hosts apart: `ssh` to an own server still shows the permission prompt.
- `Read` / `Edit` deny rules cover Claude Code's file tools. Shell commands such as `cat .env` are only partly covered by the `Bash(...)` / `PowerShell(...)` rules.
- **Not yet verified** against the current Claude Code permission docs: `**/.env` patterns, `*` in the middle of a rule, and whether `Bash(npm i *)` also matches a bare `npm i` (the file lists bare forms separately to be safe).

## Machine-wide rules

Claude Code loads user-level files in every session, including folders that never ran install:

| File | Put there |
|:---|:---|
| `~/.claude/CLAUDE.md` | The text of `templates/machine-rules.md` |
| `~/.claude/settings.json` | The network `ask` rules below |

```json
{
  "permissions": {
    "ask": [
      "Bash(curl *)", "Bash(curl.exe *)", "Bash(wget *)",
      "Bash(ssh *)", "Bash(scp *)", "Bash(rsync *)",
      "PowerShell(curl *)", "PowerShell(curl.exe *)", "PowerShell(wget *)",
      "PowerShell(Invoke-WebRequest *)", "PowerShell(iwr *)",
      "PowerShell(Invoke-RestMethod *)", "PowerShell(irm *)",
      "PowerShell(ssh *)", "PowerShell(scp *)"
    ]
  }
}
```

If `~/.claude/settings.json` already exists, merge the `ask` entries into it instead of replacing the file.

## Tool notes

- **Plans** (`AGENTS.md` Section 3): plan mode, or a short plan in chat.
- **Length**: adherence drops past roughly 200 lines of always-on instructions — keep `AGENTS.md` short.
