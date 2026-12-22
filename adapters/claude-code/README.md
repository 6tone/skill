# Adapter: Claude Code

## What install adds

| `install.txt` action | Result in the project | Why |
|:---|:---|:---|
| `skills .claude/skills` | `.claude/skills/<name>/`, a copy of `.agents/skills/` (pack skills and the project skills from `docs/agent-skills/`) | Claude Code loads skills only from `.claude/skills/` and never reads `.agents/` |
| `file CLAUDE.md` | `CLAUDE.md` containing `@AGENTS.md` (only if missing) | Claude Code reads `AGENTS.md` by itself only when no `CLAUDE.md` / `CLAUDE.local.md` exists in the folder or above it; the one-line import makes loading reliable either way |
| `require-line CLAUDE.md @AGENTS.md` | Warning if the project's `CLAUDE.md` lacks that line | Without it Claude Code skips the shared rules |
| `rules settings.json` | `.claude/settings.json` (only if missing); otherwise a list of template rules the project's file lacks | Hard enforcement — see below |

Add `.claude/skills/` to the project's `.gitignore` (installed copies). Commit `CLAUDE.md` and `.claude/settings.json` with the project.

## Enforcement: `settings.json`

Rules in `AGENTS.md` are requests; permission rules are enforced by Claude Code itself.

| List | Covers |
|:---|:---|
| `deny` | Force push (flag in any position, `+refspec`), staging everything (`git add .` / `-A` / `--all`, `git commit -a`), reading or editing `.env` / `.env.*` in any folder (except `.env.example` and `.env.test`), editing `.vscode/` and files inside `.git/`, every remote shell of Hard Rule 8 (`ssh`, `scp`, `sftp`, `rsync`, their `.exe` forms, `plink` / `pscp` / `psftp`, `aws ssm start-session`, `gcloud compute ssh`, `az ssh`) |
| `ask` | Other git writes, `git reset --hard` / `git branch -D` / `git clean` / `git restore` / `git checkout .` / `git checkout --` / `git stash drop` / `clear`, `git -C` / `git -c` (they slip past `git push *`-style rules), the npm / pnpm / yarn / pip (`pip3`, `python -m pip`, `py -m pip`) / bun install families, `pipx install` and one-off runners (`pnpm dlx`, `yarn dlx`, `pipx run`, `bunx`), builds, recursive `rm` in Bash, every `Remove-Item` in PowerShell (recursive or not, so deleting one temporary file also asks), and the network commands of Hard Rule 7 (`curl`, `wget`, `Invoke-WebRequest`, `Invoke-RestMethod`) |
| `allow` | WebFetch for big-company documentation domains |

- A rule cannot tell hosts apart: `curl` to a test endpoint still shows the permission prompt.
- The `deny` on remote shells only stops the agent; your own terminal is not affected.
- `npx` is not in the file on purpose: running an installed package (`npx jest`) needs no approval, and a rule cannot tell installed from not installed. The text rule in `AGENTS.md` Rule 2 covers it.

### Database connectors (MCP)

The template has no rules for MCP tools: their names differ per project, and the `Bash` / `PowerShell` rules do not apply to them. For a database server:

1. Give it credentials that reach dev / test only. This is the real protection; a permission rule cannot see which environment a call goes to.
2. If the server has separate read and write tools, add the destructive ones to the project's `ask` list by full name, `mcp__<server>__<tool>` (e.g. `"mcp__orders-db-dev__drop_table"`). `mcp__<server>__*` covers every tool of a server.
3. If one tool runs any SQL, a settings rule cannot separate `SELECT` from `DROP`: rules in settings files match the tool name only, and an `mcp__` rule with parentheses is skipped. Either ask for every call, or rely on the database account's privileges (no `DROP` / `TRUNCATE`).
4. A production server should not be configured at all. If one has to exist, put `mcp__<server>__*` in `deny`.

Checked against the permission docs on 2026-12-22.

### How the rules match

Checked against the [Claude Code permission docs](https://code.claude.com/docs/en/permissions) on 2026-11-26:

- **Precedence**: deny, then ask, then allow — the first match wins, and a deny at any settings level cannot be allowed elsewhere.
- **Paths** (`Read` / `Edit`) follow gitignore syntax. A bare name or `**/` matches at any depth, so `Read(**/.env)` also covers the project root. A deny or ask pattern starting with `!` carves paths out of the earlier rules in the same list — that is how `.env.example` and `.env.test` stay usable.
- **Wildcards** (`Bash` / `PowerShell`): `*` may appear anywhere. A space before a trailing `*` matters (`Bash(ls *)` does not match `lsof`), and a trailing ` *` that is the rule's only wildcard also matches the bare command — the bare entries such as `Bash(npm i)` are redundant but harmless.
- **Shell reads**: `Read` deny rules also apply to `cat`, `head`, `tail`, `sed`, `tee` and redirections in Bash commands Claude Code can analyse, but not to `grep -r` or to scripts (Python, Node) that read files themselves. For OS-level enforcement, enable the sandbox and turn off its unsandboxed retry.
- **PowerShell** rules are case-insensitive and canonicalize aliases: `PowerShell(Remove-Item *)` also covers `rm`, `del`, `ri`.
- **Compound commands** (`&&`, `;`, `|`, …) are split and each part is checked. A command prefix such as `git -C dir push` is not matched by `Bash(git push *)` — hence the `git -C` / `git -c` ask rules.

## Machine-wide rules

Claude Code loads user-level files in every session, including folders that never ran install:

| File | Put there |
|:---|:---|
| `~/.claude/CLAUDE.md` | The text of `templates/machine-rules.md` |
| `~/.claude/settings.json` | The network `ask` rules and remote-shell `deny` rules below |

```json
{
  "permissions": {
    "deny": [
      "Bash(ssh *)", "Bash(scp *)", "Bash(sftp *)", "Bash(rsync *)",
      "Bash(ssh.exe *)", "Bash(scp.exe *)", "Bash(sftp.exe *)",
      "Bash(plink *)", "Bash(plink.exe *)", "Bash(pscp *)", "Bash(pscp.exe *)",
      "Bash(psftp *)", "Bash(psftp.exe *)",
      "Bash(aws ssm start-session *)", "Bash(gcloud compute ssh *)", "Bash(az ssh *)",
      "PowerShell(ssh *)", "PowerShell(scp *)", "PowerShell(sftp *)", "PowerShell(rsync *)",
      "PowerShell(ssh.exe *)", "PowerShell(scp.exe *)", "PowerShell(sftp.exe *)",
      "PowerShell(plink *)", "PowerShell(plink.exe *)", "PowerShell(pscp *)", "PowerShell(pscp.exe *)",
      "PowerShell(psftp *)", "PowerShell(psftp.exe *)",
      "PowerShell(aws ssm start-session *)", "PowerShell(gcloud compute ssh *)", "PowerShell(az ssh *)"
    ],
    "ask": [
      "Bash(curl *)", "Bash(curl.exe *)", "Bash(wget *)",
      "PowerShell(curl *)", "PowerShell(curl.exe *)", "PowerShell(wget *)",
      "PowerShell(Invoke-WebRequest *)", "PowerShell(iwr *)",
      "PowerShell(Invoke-RestMethod *)", "PowerShell(irm *)"
    ]
  }
}
```

If `~/.claude/settings.json` already exists, merge the `deny` and `ask` entries into it instead of replacing the file.

## Tool notes

- **Plans** (`AGENTS.md` Section 3): plan mode, or a short plan in chat.
- **Length**: adherence drops past roughly 200 lines of always-on instructions — keep `AGENTS.md` short.
