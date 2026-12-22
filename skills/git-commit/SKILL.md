---
name: git-commit
description: Generate a Commitizen-style commit message from staged changes and run git commit after the user confirms. Use only when the user explicitly asks to commit ("commit", "提交", "save progress to git") — not for "done", "save" or "wrap up" on their own.
---

# Git Commit — Version Control Commit Style

---

## 1. Trigger Conditions

**Wait for explicit intent before starting; executing any git commands autonomously is strictly prohibited.**

Trigger expressions (commit intent is explicit):
"commit", "commit please", "提交", "幫我 commit", "save progress to git"

"打包" is not a trigger: it usually means build or bundle.

**Not triggers on their own**: "done", "save", "wrap up", "that's it for now", "current progress". These usually mean the task is finished, not that a commit is wanted. At most, ask once: "要 commit 嗎？" — and do nothing until the user answers.

---

## 2. Change Source Priority

1. **Staged Changes Exist** (`git diff --cached` has content) → **Use only staged changes as the sole source**.
2. **No Staged Changes** → Stop and inform the user:
   > "There are currently no staged changes. Please run `git add` to stage the files you want to commit first."

### Isolation Rule

- **Never run `git add .` or `git add -A`**; do not modify the staging area autonomously.
- Only run `git diff --cached`, do not run `git diff` (unstaged).
- **Do not mention unstaged files** in the commit message, body, or any user-facing outputs.
- Treat unstaged changes as out-of-scope and ignore them entirely.

---

## 3. Commit Format (Commitizen Convention)

```
<type>(<scope>): <subject>

[body — Optional]

[footer — Optional]
```

### Type Mapping Table

| Type | Use Case |
|:---|:---|
| `feat` | New features, pages, API integrations, UI components, environment templates |
| `fix` | Bug fixes, visual styling adjustments, logic corrections |
| `refactor` | Component refactoring, dead code removal |
| `chore` | Dependency updates, code formatting and lint fixes without behaviour changes, `.env.example` maintenance, script renaming |
| `docs` | README updates, API documentation, environment variable guides |

### Scope Rules

- Use lowercase module/component names: `auth`, `middleware`, `api`, `db`
- Separate multiple scopes with commas: `(app, lib/footer)`
- Path-based scopes are acceptable: `lib/server-util`

### Subject Language Rules

- Write every subject in **Traditional Chinese**, for every type (`feat`, `fix`, `refactor`, `chore`, `docs`).
- Keep code identifiers as they are — function, file, package and variable names are not translated, so they stay searchable: `新增共用元件 dialog`, `將 OAuthConfig 的 import 路徑改為絕對路徑`.
- Begin directly with a verb; do not end the subject with a period.

---

## 4. Execution Flow (Strict Order Required)

```
1. Run git diff --cached → Analyze changes.
2. Print the proposed commit message inside a fenced code block.
3. Ask the user: "Confirm to execute commit?"
4. Act based on the response:
   - User approves (e.g., "OK", "yes", "do it") → Run git commit -m "..."
   - User requests changes → Revise the message immediately, reprint the code block, and ask again.
   - User declines (e.g., "no", "cancel") → Halt the flow without committing.
```

**IMPORTANT: Never execute `git commit` before the user explicitly confirms.**

---

## 5. Technical Execution Standards

**Single-line message** — works in every shell:

```bash
git commit -m "feat(auth): 新增 JWT 驗證中介層"
```

**Message with a body** — write it to a file in the OS temp dir (never the repo), commit with `-F`, then delete it. This avoids every shell-quoting difference:

```powershell
# Windows PowerShell 5.1 — write UTF-8 *without* BOM (Out-File/Set-Content add a BOM to the subject line)
$msgFile = Join-Path $env:TEMP 'commit_msg.txt'
$msg = "feat(auth): 新增 JWT 驗證中介層`n`n- 實作 verifyToken middleware`n- 整合至 /api 路由`n"
[IO.File]::WriteAllText($msgFile, $msg, (New-Object Text.UTF8Encoding $false))
git commit -F $msgFile
Remove-Item $msgFile
```

```bash
# Bash / Git Bash / zsh
msg_file="$(mktemp)"
printf '%s\n' 'feat(auth): 新增 JWT 驗證中介層' '' '- 實作 verifyToken middleware' '- 整合至 /api 路由' > "$msg_file"
git commit -F "$msg_file"
rm "$msg_file"
```

> `$'...\n...'` (ANSI-C quoting) works only in bash/zsh — PowerShell passes it literally. Do not use it in instructions meant for both shells.

**No trailers allowed**: Do not append an AI tool's signature in any form — `Co-Authored-By: <AI tool or model>`, "Generated with …", or similar lines — even if the tool adds one by default.

---

## 6. Output Rules

- Always generate a single commit message regardless of change volume.
- Only if changes are **clearly unrelated** (e.g., a bug fix mixed with a new feature), append a one-liner suggestion:
  > "You can also split this into 2 commits. Would you like a reference?"
  > Keep it brief; do not explain in detail.

---

## 7. Commit Examples

```
feat(app, lib/footer): 新增 Footer warningList props 支援客製化警告列表

fix(auth): 修正登入頁 Token 過期後未自動導回的問題

refactor(app): 建立 icon item 元件並替換重複程式碼

chore(env): 更新 .env.example，補充 REDIS_URL 欄位說明

docs(api): 更新訂單查詢 API 的 response 欄位定義
```

---

## 8. Anti-patterns

| ❌ DON'T | ✅ DO |
|:---|:---|
| Run `git add .` or `git commit -a` autonomously | Commit only what is already staged. |
| Describe unstaged files in the commit body | Ignore unstaged files completely; analyze `git diff --cached` only. |
| Append `Co-Authored-By: <AI tool>` or "Generated with …" | Keep commit messages strictly in Commitizen format with no trailers. |
| Shell-specific quoting tricks for multi-line messages | Single line → `-m`; with body → temp file + `git commit -F` (Section 5). |
| Commit immediately upon vague user feedback | Wait for explicit confirmation keywords. |
| Treat "done" / "wrap up" as a commit request | Ask once, or do nothing. |
