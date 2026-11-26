---
name: danger-zone
description: Restrict AI terminal, file system, git, database, and outbound network operations to prevent irreversible damage and real-IP exposure. Use when the AI is about to execute any package management command, file deletion, git operation, database write in production environments, or a local request (curl, WebFetch, browser, script) to an external site.
---

# Danger Zone — Danger Zone Rules

This document restricts the AI agent's terminal and system-level behaviors to prevent irreversible damage.

---

## 1. Package Management (NPM)

For any package management operations, the AI **must propose a plan first and wait for explicit user approval** before executing:

| Prohibited Autonomous Command | Reason |
|:---|:---|
| `npm install <pkg>` | Mutates `package.json` and `node_modules` state |
| `npm uninstall <pkg>` | May break existing system dependencies |
| `npm update` | May introduce breaking version updates |
| `npm run build` | Generates build artifacts, impacting deployment |

---

## 2. File System Protection

| Prohibited Operation | Platform | Alternative Approach |
|:---|:---|:---|
| `rm -rf [Any directory except node_modules]` | Linux / macOS / Git Bash | List target files, request confirmation, then delete |
| `Remove-Item -Recurse -Force` | Windows PowerShell | Same as above |
| Modifying or deleting hidden directories (`.git/`, `.env`, `.vscode/`) | All | Strictly Prohibited. No alternatives. |

> Deleting `node_modules` using `rm -rf` / `Remove-Item` is allowed (as it can be recreated), but still requires informing the user beforehand.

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
| `git reset --hard` | Strictly Prohibited unless explicit user consent is given. Use `git stash` instead. |
| `git branch -D <name>` | Prohibited from force-deleting branches without confirmation. |
| `git add .` / `git add -A` / `git add --all` / `git commit -a` / `git commit -am` | Prohibited from staging all files autonomously. The user must select files to stage. |
| `git clean -f` / `git checkout -- .` / `git restore .` | Prohibited: silently discards uncommitted work. List the files and ask. |

> `git add -p` (interactive patch staging) is for the **user** to run — the user selects each hunk. Agents cannot drive interactive commands; ask the user to stage, or propose `git add <explicit file list>` and wait for approval.

---

## 4. Database Operation Restrictions

- Prohibited from using the terminal to connect directly to the **production database** and executing:
  - `db.dropDatabase()`
  - `db.collection.deleteMany({})`
  - Any batch delete/overwrite scripts
- Prohibited from executing untrusted external scripts directly using `curl | bash` or `wget | bash`.

---

## 5. System-Level Operation Prohibitions

| Prohibited Operation | Platform | Description |
|:---|:---|:---|
| `kill -9 <PID>` (Non-project process) | Linux / macOS | Prohibited from terminating unknown processes |
| `taskkill /F /PID <PID>` | Windows PowerShell | Same as above |
| Persisting env vars: appending `export VAR=value` to `~/.bashrc` / `~/.zshrc` / `~/.profile` | Linux / macOS / Git Bash | Project variables must be written to the `.env` file |
| `setx VAR value` / `[Environment]::SetEnvironmentVariable(..., 'User' or 'Machine')` | Windows | Same as above |

> A one-off `export VAR=value` or `$env:VAR = 'value'` for the current command is fine — it disappears with the shell.

---

## 6. External Connection Protection

### 6.1 Production APIs

- Prohibited from using terminal commands to connect directly to any **production API** endpoint (including your own project's production backend) to test or mutate data.
- Testing should use Postman, local dev servers, or structured integration tests, rather than raw terminal `curl` requests sent to production.

### 6.2 Real-IP Protection (Ask Before Connecting)

Every request the AI starts from the **local machine** is seen by the destination with the user's real IP. The user hides it with a VPN and needs time to turn it on.

**Covers every way of connecting**: `curl` / `wget` / `curl.exe`, `Invoke-WebRequest` / `iwr` / `Invoke-RestMethod` / `irm`, WebFetch, browser tools, `node` / `python` scripts, and tests that send real HTTP requests.

| Destination | Action |
|:---|:---|
| Mainstream big-company sites: GitHub, Google, AWS, Cloudflare, npm / pnpm registry, PyPI, Microsoft, Anthropic, MDN, official docs | ✅ Allowed without asking |
| Sites sensitive or illegal in Taiwan: gambling, adult, piracy, unlicensed finance / crypto platforms | 🛑 Ask first |
| Sites that block or restrict Taiwan IPs (geo-restricted services) | 🛑 Ask first |
| Project network targets: crawl targets, the project's own domains, origin / server IPs (listed in `AGENTS.md` Section 2) | 🛑 Ask first, even if the site looks legitimate |
| Small or unknown sites whose nature is unclear | 🛑 Ask first — treat as sensitive |

**How to ask**: state the host, the exact command and why it is needed, then wait. Proceed only after the user confirms the VPN is on (e.g. "VPN 已開"). The confirmation covers that request only, unless the user explicitly extends it to the rest of the session.

**Diagnosing a project target** — prefer, in order:

1. Run it **on the project's server** (e.g. the AWS host) so the target sees the server's IP, as it does for normal crawling.
2. Write out the command for the user to run themselves after turning on the VPN.
3. Run it locally only after the user confirms the VPN is on.

**Never**:

- Use `--resolve` / `Host` header tricks or `/cdn-cgi/trace` against a target from the local machine without asking — they hit the origin or CDN directly and land in its access logs.
- Check the VPN by asking an external "what is my IP" service — that request is itself a leak. Ask the user instead.

> Enforcement: `curl` / `wget` / `Invoke-WebRequest` / `Invoke-RestMethod` are `ask` rules in `.claude/settings.json`; WebFetch is pre-allowed only for big-company doc domains. These cannot tell a sensitive site from a safe one — the judgement above is still required.
