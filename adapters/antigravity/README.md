# Adapter: Antigravity

## What install adds

Nothing beyond the core install. Antigravity reads `AGENTS.md` and `.agents/skills/<name>/SKILL.md` natively (pack skills and the project skills install copies from `docs/agent-skills/`), and never reads `.claude/`. Its `install.txt` only prints a reminder about the terminal policy.

## Limits

- Rule files over **24KB** are truncated — keep `AGENTS.md` short and move task-specific material into skills.

## Enforcement: terminal policy

The pack has no project-level permission file for Antigravity. Add these commands to the terminal command deny list in the IDE settings, once per machine, so they are never run on the agent's own initiative. Check in your version whether the list blocks a command or asks you first.

| Group | Commands |
|:---|:---|
| Git history and staging | `git push --force`, `git push -f`, `git push --force-with-lease`, `git add .`, `git add -A`, `git add --all`, `git commit -a`, `git reset --hard`, `git branch -D`, `git clean`, `git restore`, `git checkout .`, `git checkout --`, `git stash drop`, `git stash clear`, `git -C`, `git -c` |
| Packages and builds | `npm install`, `npm i`, `npm ci`, `npm add`, `npm uninstall`, `npm un`, `npm remove`, `npm rm`, `npm update`, `npm up`, `npm run build`, `pnpm install`, `pnpm i`, `pnpm add`, `pnpm remove`, `pnpm rm`, `pnpm update`, `pnpm up`, `pnpm dlx`, `pnpm build`, `pnpm run build`, `yarn`, `yarn install`, `yarn add`, `yarn remove`, `yarn upgrade`, `yarn up`, `yarn dlx`, `yarn build`, `yarn run build`, `pip install`, `pip uninstall`, `pip3 install`, `pip3 uninstall`, `python -m pip`, `python3 -m pip`, `py -m pip`, `pipx`, `bun install`, `bun add`, `bun remove`, `bun update`, `bun build`, `bun run build`, `bunx` |
| Deletion | `rm -rf`, `rm -r`, `rm -fr`, `Remove-Item`, `rm`, `del` |
| Network (Hard Rule 7) | `curl`, `curl.exe`, `wget`, `Invoke-WebRequest`, `iwr`, `Invoke-RestMethod`, `irm` |
| Remote shells (Hard Rule 8 — the agent never runs these) | `ssh`, `scp`, `sftp`, `rsync`, `ssh.exe`, `scp.exe`, `sftp.exe`, `plink`, `plink.exe`, `pscp`, `pscp.exe`, `psftp`, `psftp.exe`, `aws ssm start-session`, `gcloud compute ssh`, `az ssh` |

## Machine-wide rules

If your Antigravity version supports global (user-level) rules, paste the text of `templates/machine-rules.md` there. Otherwise the rules reach the agent only through each project's `AGENTS.md`, where they are Hard Rules 7 and 8.

## Tool notes

- **Plans** (`AGENTS.md` Section 3): an Implementation Plan artifact.
- **Summaries on major completion** (`AGENTS.md` Section 5): a Walkthrough artifact.
