---
name: create-pull-request
description: Push the current branch and open a GitHub pull request or GitLab merge request with a Commitizen title and structured body, after the user confirms. Use when the user has commits ready and asks to "open a PR", "submit for review", "push and PR" or "開 PR" — or just to "push" (push only, then ask about a PR).
---

# Create Pull Request — PR Workflow

---

## 1. Trigger Conditions

**Wait for explicit intent before executing any push or PR command.**

| The user says | Flow |
|:---|:---|
| "open a PR", "submit for review", "push and PR", "prepare PR", "create pull request", "開 PR", "發 MR" | Full PR flow (Sections 2–9) |
| "push" on its own | **Push only** (Section 3). Pushing does not mean opening a PR — afterwards ask once: "要開 PR 嗎？" |

---

## 2. Pre-flight Checks (Run in Order)

```bash
# Step 1: Current branch
git branch --show-current
# On main/master (or the default branch from Step 2):
#   PR flow   → STOP. A PR needs a feature branch; ask which branch to use.
#   Push only → ask "要直接 push 到 <branch> 嗎？" and push only after the user agrees.

# Step 2: Default branch of the remote (the PR base)
git remote set-head origin --auto     # refreshes origin/HEAD (one fetch to the git host)
git symbolic-ref --short refs/remotes/origin/HEAD   # → e.g. origin/main → base = main

# Step 3: Commits that will be in the PR
git rev-parse --abbrev-ref --symbolic-full-name '@{u}'   # does the branch have an upstream?
#   Has upstream → git log '@{u}..HEAD' --oneline        (unpushed commits; empty → nothing new)
#   No upstream  → git log origin/<base>..HEAD --oneline (whole branch; empty → nothing to PR)

# Step 4: Uncommitted changes
git status --short
# If dirty → remind the user to commit first (do NOT auto-stage)
```

> PowerShell: quote `'@{u}'` as shown — unquoted `@{...}` is a hashtable literal.

---

## 3. Push to Remote

**Push only**: run pre-flight Steps 1–4 (Step 3 needs the base from Step 2 when the branch has no upstream yet), show the branch and the commits that will be pushed, ask "Confirm push?", and push after the user agrees. If the branch already has an open PR, say that the push will update it.

```bash
# First push of this branch: set upstream
git push -u origin <current-branch>

# Later pushes
git push
```

> ⚠️ `git push --force` / `-f` / `--force-with-lease` is **strictly prohibited**. If the push is rejected, report the conflict and ask the user how to proceed.

---

## 4. PR Title Format

Follow the same Commitizen convention as the `git-commit` skill:

```
<type>(<scope>): <subject>
```

| Type | Use Case |
|:---|:---|
| `feat` | New feature or API integration |
| `fix` | Bug fix |
| `refactor` | Restructuring without behavior change |
| `chore` | Dependency update, config change |
| `docs` | Documentation only |

**Subject language**: same as commit subjects — the `git-commit` skill, Section 3 (Subject Language Rules).

**Examples:**
```
feat(auth): 新增 JWT 過期自動登出機制
fix(order): 修正訂單數量為零時未回傳錯誤的問題
refactor(api): 將 paymentService 拆分為 charge 與 refund 函式
```

---

## 5. PR Body Template

Always generate a PR body using this structure:

```markdown
## Summary

<!-- 1-3 sentences describing what this PR does and why -->

## Changes

- 
- 
- 

## Testing

- [ ] Unit tests added / updated
- [ ] Integration tests pass (`npm test`)
- [ ] Tested manually on local dev server

## Notes

<!-- Breaking changes, migration steps, or reviewer notes (delete if none) -->
```

---

## 6. Execution Flow

```
1. Run pre-flight checks (branch, base, commits, dirty state)
2. Print proposed PR title in a fenced code block
3. Print proposed PR body in a fenced code block
4. Ask: "Confirm push and open PR?"
5a. User approves → git push, then create the PR (Sections 7–9) or output the title + body to paste
5b. User requests changes → Revise, reprint, ask again
5c. User declines → Halt without pushing
```

**IMPORTANT: Never execute `git push` before explicit user confirmation.**

---

## 7. Detect Platform

```bash
git remote get-url origin
# Contains "github.com"                     → GitHub CLI (Section 8)
# Contains "gitlab.com" or self-hosted GitLab → GitLab CLI (Section 9)
```

If the matching CLI is not installed, output the title + body as code blocks for the user to paste into the web UI.

The PR body goes into a file in the **OS temp dir** (never the repo, where it could be committed) and is deleted right after.

---

## 8. GitHub CLI (`gh`)

### Windows PowerShell

```powershell
$base   = (git symbolic-ref --short refs/remotes/origin/HEAD) -replace '^origin/'   # pre-flight Step 2
$branch = git branch --show-current
$bodyFile = Join-Path $env:TEMP 'pr_body.md'
# UTF-8 without BOM (Out-File in PowerShell 5.1 adds a BOM that shows up in the PR body)
[IO.File]::WriteAllText($bodyFile, $prBody, (New-Object Text.UTF8Encoding $false))

gh pr create `
  --title "feat(auth): 新增 JWT 過期自動登出機制" `
  --body-file $bodyFile `
  --base $base `
  --head $branch

Remove-Item $bodyFile
```

### Bash / Git Bash / zsh

```bash
base="$(git symbolic-ref --short refs/remotes/origin/HEAD)"; base="${base#origin/}"   # pre-flight Step 2
body_file="$(mktemp)"
cat > "$body_file" << 'EOF'
[generated PR body]
EOF

gh pr create \
  --title "feat(auth): 新增 JWT 過期自動登出機制" \
  --body-file "$body_file" \
  --base "$base" \
  --head "$(git branch --show-current)"

rm "$body_file"
```

> Heredoc works in every bash, including Git Bash. It does not exist in PowerShell — use the section above there.

---

## 9. GitLab CLI (`glab`)

### Windows PowerShell

```powershell
$base   = (git symbolic-ref --short refs/remotes/origin/HEAD) -replace '^origin/'   # pre-flight Step 2
$branch = git branch --show-current
$bodyFile = Join-Path $env:TEMP 'mr_body.md'
[IO.File]::WriteAllText($bodyFile, $mrBody, (New-Object Text.UTF8Encoding $false))

# glab takes the body as an argument. PowerShell before 7.3 does not escape embedded double quotes
# for native programs, so a body containing " would be cut apart: escape them first.
$description = Get-Content -Raw -Encoding UTF8 $bodyFile
if ($PSVersionTable.PSVersion -lt [version]'7.3') { $description = $description -replace '"', '\"' }

glab mr create `
  --title "feat(auth): 新增 JWT 過期自動登出機制" `
  --description $description `
  --target-branch $base `
  --source-branch $branch

Remove-Item $bodyFile
```

### Bash / Git Bash / zsh

```bash
base="$(git symbolic-ref --short refs/remotes/origin/HEAD)"; base="${base#origin/}"   # pre-flight Step 2
body_file="$(mktemp)"
cat > "$body_file" << 'EOF'
[generated MR body]
EOF

glab mr create \
  --title "feat(auth): 新增 JWT 過期自動登出機制" \
  --description "$(cat "$body_file")" \
  --target-branch "$base" \
  --source-branch "$(git branch --show-current)"

rm "$body_file"
```

> No `--remove-source-branch`: whether the source branch is deleted after merge is the repository's setting (or the user's choice when merging), not the agent's. Add it only when the user asks.

---

## 10. Anti-patterns

| ❌ DON'T | ✅ DO |
|:---|:---|
| `git push -f` to resolve conflicts | Report conflict, ask user to resolve |
| Auto-push without confirmation | Always confirm before push |
| Push to the default branch without asking | Ask first; a PR always needs a feature branch |
| Treat "push" as "open a PR" | Push only, then ask whether to open a PR |
| Hardcode `--base main` | Use the default branch found in pre-flight Step 2 |
| Write the PR body file inside the repo | Use the OS temp dir and delete it |
| Skip pre-flight checks | Always run Steps 1-4 first |
| Leave PR body empty | Always generate title + body from commits |
