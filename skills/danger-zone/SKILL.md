---
name: danger-zone
description: Restrict AI terminal, file system, git, database, and outbound network operations to prevent irreversible damage and real-IP exposure. Use when the AI is about to execute any package management command, file deletion, git operation, any connection to a production database or one whose environment is unclear, destructive database statement, or a local request (curl, ssh, web fetch, browser, script) to an external site.
---

# Danger Zone — Restricted Operations

This document restricts the AI agent's terminal and system-level behaviors to prevent irreversible damage.

> **AGENTS.md missing or unfilled** (no file, or its Section 2 still holds `[...]` placeholders): no host counts as a test endpoint or a known target, and no database connection counts as dev / test until the user confirms it — notify before every request that leaves this machine (6.2), except localhost and the reputable companies listed in 6.2. Schema changes, new top-level directories and docker / CI config changes need approval, as in the Red zone. Tell the user once that `AGENTS.md` is missing or unfilled.

---

## 1. Package Management (Any Package Manager)

For any package management operation — npm, pnpm, yarn, pip or any other manager — the AI **must propose a plan first and wait for explicit user approval** before executing. The npm commands below are examples; the same applies to `pnpm install` / `add` / `remove` / `update`, `yarn add` / `remove` / `upgrade`, `pip install` / `uninstall`, `bun install` / `add` / `remove` / `update`, and one-off runners such as `pnpm dlx`, `yarn dlx`, `bunx`, `pipx run`.

| Prohibited Autonomous Command | Reason |
|:---|:---|
| `npm install` / `npm i` / `npm add` (with or without `<pkg>`) | Mutates `package.json`, the lockfile and `node_modules` |
| `npm ci` | Deletes and reinstalls `node_modules` |
| `npm uninstall` / `npm un` / `npm remove` / `npm rm` | May break existing system dependencies |
| `npm update` / `npm up` | May introduce breaking version updates |
| `npm run build` (and other build / release scripts) | Generates build artifacts, impacting deployment — Red zone in `AGENTS.md` |
| `npx <pkg>` when `<pkg>` is not in the project's dependencies | npx downloads and runs third-party code. Check `package.json` first; `npx` for an installed package (e.g. `npx jest`) needs no approval. |

---

## 2. File System Protection

| Prohibited Operation | Platform | Alternative Approach |
|:---|:---|:---|
| `rm -rf [Any directory except node_modules]` | Linux / macOS / Git Bash | List target files, request confirmation, then delete |
| `Remove-Item -Recurse -Force [Any directory except node_modules]` | Windows PowerShell | Same as above |
| Editing or deleting files inside `.git/` directly, or modifying / deleting `.env` and `.vscode/` | All | Strictly Prohibited. No alternatives. Git commands are covered by Section 3. |

> Deleting `node_modules` with `rm -rf` / `Remove-Item` needs no approval (it can be recreated): tell the user, then proceed. Reinstalling it afterwards does need approval (Section 1).

---

## 3. Git Version Control Restrictions

### ✅ Exempted (Read-Only — No Authorization Required)

The following read-only git commands may be executed autonomously without user authorization:

| Allowed Command | Purpose |
|:---|:---|
| `git status` / `git status --short` | Check working tree state |
| `git diff` / `git diff --cached` / `git diff <a>..<b>` | Inspect changes (`--cached` is required by the `git-commit` skill) |
| `git show <ref>` | Inspect a commit |
| `git log --oneline` / `git log -n <N>` / `git log <a>..<b>` | Read commit history |
| `git branch --show-current` / `git branch -a` | Identify branches |
| `git remote get-url origin` | Detect remote platform (GitHub / GitLab) |

### 🚫 Prohibited (Write / Destructive — Requires Authorization)

| Prohibited Operation | Description |
|:---|:---|
| Running **write** `git` commands autonomously | You must wait for explicit user instructions (e.g., "commit", "push") |
| `git push -f` / `git push --force` / `--force-with-lease` (flag in any position) | Strictly Prohibited. Overwriting remote history causes team collaboration disasters. |
| `git reset --hard` | Ask first; run only after the user agrees to that command. Offer `git stash` as the safer option. |
| `git branch -D <name>` | Ask first; run only after the user agrees. Name the branch and whether it has unmerged commits. |
| `git add .` / `git add -A` / `git add --all` / `git commit -a` / `git commit -am` | Prohibited from staging all files autonomously. The user must select files to stage. |
| `git clean -f` / `git checkout .` / `git checkout -- <path>` / `git restore .` | Prohibited: silently discards uncommitted work. List the files and ask. |
| `git stash drop` / `git stash clear` | Prohibited without asking: a dropped stash is hard to recover. Show what the stash holds (`git stash show -p`) and ask. |

> `git add -p` (interactive patch staging) is for the **user** to run — the user selects each hunk. Agents cannot drive interactive commands; ask the user to stage, or propose `git add <explicit file list>` and wait for approval.

---

## 4. Database Operation Restrictions

- Never connect to the **production database**, with any tool: terminal clients, scripts, database GUIs or connectors (`AGENTS.md` Rule 5). Reads are included. When something has to run there, write the statement for the user to run and share the result.
- **Which environment is it?** Dev / test means a database listed in `AGENTS.md` Section 2, or one that runs on this machine for the project (e.g. its docker service or `*_test` database — not a tunnel or port-forward to a remote one). A connector tool may just be called `query`: check which connection it uses before the first call. Not listed, or unclear → treat it as production, do not connect, and ask the user.
- **Dev / test databases**: read without notice. Write what the task needs without asking, then report which tables or collections changed, how many rows, and how to undo it. Do not touch data the task does not need.
- **Connectors** (e.g. MCP servers): the credentials should be able to reach dev / test only. If a connector can also reach production, tell the user and do not use it. One that runs commands on a server is a remote shell (6.3), not a database connection.
- On a dev / test database, ask before a statement that destroys data or structure, naming the database and what is lost — e.g. `DROP TABLE` / `DROP DATABASE`, `TRUNCATE`, `DELETE` / `UPDATE` without a `WHERE`, `db.dropDatabase()`, `db.collection.deleteMany({})`, batch delete / overwrite scripts. Exception: test setup and teardown on a database whose name passes the `_test` guard (`testing` skill, Section 2c).

---

## 5. System-Level Operation Prohibitions

| Prohibited Operation | Platform | Description |
|:---|:---|:---|
| `kill -9 <PID>` (Non-project process) | Linux / macOS | Prohibited from terminating unknown processes |
| `taskkill /F /PID <PID>` | Windows PowerShell | Same as above |
| Piping a download into a shell: `curl … \| bash`, `wget … \| sh`, `irm … \| iex` (`Invoke-RestMethod` into `Invoke-Expression`) | All | Runs downloaded code unread. Download the script to a file, show it to the user, and run it only after approval (`AGENTS.md` Rule 2) |
| Persisting env vars: appending `export VAR=value` to `~/.bashrc` / `~/.zshrc` / `~/.profile` | Linux / macOS / Git Bash | Project variables belong in `.env`, which the agent never edits: give the user the exact line to add (`AGENTS.md` Rule 4) and add the key with a blank value to `.env.example` |
| `setx VAR value` / `[Environment]::SetEnvironmentVariable(..., 'User' or 'Machine')` | Windows | Same as above |

> A one-off `export VAR=value` or `$env:VAR = 'value'` for the current command is fine — it disappears with the shell.

---

## 6. External Connection Protection

### 6.1 Production APIs

- Prohibited from connecting to any **production API** endpoint (including your own project's production backend) to test or mutate data — with any tool: terminal commands, scripts, web-fetch tools or browser tools.
- Testing should use Postman, local dev servers, or structured integration tests, rather than requests sent to production.

### 6.2 Real-IP Protection (Notify Before Connecting)

Every request the AI starts from the **user's computer** is seen by the destination with the user's real IP. The user decides whether to turn on a VPN first, and needs a moment to do it.

**Where this applies**: only when the agent runs on the user's own computer. In a cloud session, on a remote host or in CI, no notice is needed — but say which machine the request leaves from.

**Covers every way of connecting**: `curl` / `wget` / `curl.exe`, `Invoke-WebRequest` / `iwr` / `Invoke-RestMethod` / `irm`, web-fetch tools, browser tools, `node` / `python` scripts, and tests that send real HTTP requests. (`ssh` / `scp` / `rsync` are never run at all — 6.3.)

| Destination | Action |
|:---|:---|
| Websites and content run by reputable companies themselves: e.g. GitHub, Google, AWS, Cloudflare, npm registry, PyPI, Microsoft, OpenAI, Anthropic, MDN, official docs | ✅ No notice |
| Test endpoints listed in `AGENTS.md` Section 2 (local, dev or staging — never production) | ✅ No notice, test requests only |
| Dev / test databases listed in `AGENTS.md` Section 2 | ✅ No notice; what may be run there: Section 4 |
| Sites sensitive or illegal in Taiwan: gambling, adult, piracy, unlicensed finance / crypto platforms | 🔔 Notify and wait |
| Sites that block or restrict Taiwan IPs (geo-restricted services) | 🔔 Notify and wait |
| Network targets listed in `AGENTS.md` Section 2: crawl targets and their origin IPs, the project's public domains | 🔔 Notify and wait, even if the site looks legitimate. The project's own production stays off-limits even then (6.1) |
| Small or unknown sites whose nature is unclear | 🔔 Notify and wait — treat as sensitive |

**Reputation belongs to whoever runs the site, not to its host.** A third-party site behind Cloudflare, on AWS / S3 / Vercel, or on GitHub Pages (`*.github.io`) is judged by its owner. Hosting on a big company's cloud or CDN does not exempt it.

**How to notify**: state the host, the exact command and why it is needed, remind the user to check whether the VPN should be on — and which exit region, if you know the site needs one (e.g. it blocks Taiwan) — then wait for their reply. Proceed once they give the go-ahead (e.g. 「好了」「VPN 已開」「不用開」). The go-ahead covers that request only, unless the user explicitly extends it to the rest of the session.

**When the target blocks the request** (403, 429, CAPTCHA, region block): stop and report what happened. Do not retry, and do not change IP, proxy, VPN region or user agent on your own — the user decides the next step.

**Diagnosing a network target** — prefer, in order:

1. Write out the command for the user to run **on the project's server** (e.g. the AWS host), so the target sees the server's IP, as it does for normal crawling.
2. Write out the command for the user to run locally after turning on the VPN.
3. Only if the user agrees: run it locally yourself, after notifying.

**Never**:

- Use `--resolve` / `Host` header tricks or `/cdn-cgi/trace` against a target from the user's computer without notice — they hit the origin or CDN directly and land in its access logs.
- Check the VPN by asking an external "what is my IP" service — that request is itself a leak. Ask the user instead.
- Treat a VPN or a go-ahead as permission to reach production — 6.1 applies either way; production is operated by the user.

> Enforcement depends on the tool. Where it supports permission rules or a terminal deny list, its adapter in the skill pack makes `curl` / `wget` / `Invoke-WebRequest` / `Invoke-RestMethod` ask first — so the prompt also appears for test endpoints, since a rule cannot tell hosts apart — and blocks `ssh` / `scp` / `rsync`. Web-fetch and browser tools are usually not covered. The judgement above is always required.

### 6.3 Remote Shells (Never)

The user handles servers and host environments. The agent never runs `ssh`, `scp`, `sftp`, `rsync` or any other remote login or copy — including their `.exe` forms, PuTTY tools (`plink`, `pscp`, `psftp`) and cloud CLI sessions (`aws ssm start-session`, `gcloud compute ssh`, `az ssh`) — not for diagnosis, deploys or "just a quick look".

When a step has to happen on a server:

1. Write the exact command and say why it is needed and what output you expect.
2. The user runs it and shares the output.
3. Continue from that output; if more server-side steps are needed, repeat.
