# Create Pull Request — PR 工作流程

> 📖 **中文閱讀版，不是規則正本。** 正本：[skills/create-pull-request/SKILL.md](../../../skills/create-pull-request/SKILL.md)，翻譯自 commit `0d08ee1`。兩者不一致時以英文版為準。
> 標有「💡 為什麼」的段落是閱讀時的補充說明，英文版沒有，也不是規則。

**觸發說明（frontmatter `description`）**：在使用者確認後，push 目前的分支，並以 Commitizen 標題和結構化內文開啟 GitHub pull request 或 GitLab merge request。使用時機：使用者已準備好 commit，並要求「open a PR」、「submit for review」、「push and PR」或「開 PR」；或只說「push」（只 push，之後再詢問是否開 PR）。

---

## 1. 觸發條件

**執行任何 push 或 PR 指令前，要等到明確的意圖。**

| 使用者說 | 流程 |
|:---|:---|
| 「open a PR」、「submit for review」、「push and PR」、「prepare PR」、「create pull request」、「開 PR」、「發 MR」 | 完整 PR 流程（第 2–9 節） |
| 只說「push」 | **只 push**（第 3 節）。Push 不代表開 PR，之後問一次：「要開 PR 嗎？」 |

---

## 2. 事前檢查（依序執行）

```bash
# 步驟 1：目前的分支
git branch --show-current
# 在 main/master（或步驟 2 得到的預設分支）上時：
#   PR 流程 → 停止。PR 需要 feature 分支；詢問要用哪個分支。
#   只 push → 問「要直接 push 到 <branch> 嗎？」，使用者同意後才 push。

# 步驟 2：遠端的預設分支（PR 的 base）
git remote set-head origin --auto     # 更新 origin/HEAD（會對 git 主機 fetch 一次）
git symbolic-ref --short refs/remotes/origin/HEAD   # → 例如 origin/main → base = main

# 步驟 3：會進入 PR 的 commit
git rev-parse --abbrev-ref --symbolic-full-name '@{u}'   # 分支有 upstream 嗎？
#   有 upstream → git log '@{u}..HEAD' --oneline        （未 push 的 commit；空的 → 沒有新內容）
#   無 upstream → git log origin/<base>..HEAD --oneline （整個分支；空的 → 沒有內容可開 PR）

# 步驟 4：未 commit 的變更
git status --short
# 有變更 → 提醒使用者先 commit（不要自動暫存）
```

> PowerShell：`'@{u}'` 要照上面加引號，沒加引號的 `@{...}` 是 hashtable 語法。

---

## 3. Push 到遠端

**只 push**：執行事前檢查步驟 1–4（分支還沒有 upstream 時，步驟 3 需要步驟 2 的 base），顯示分支和將要 push 的 commit，詢問「Confirm push?」（確認 push？），使用者同意後才 push。如果分支已有開啟中的 PR，要說明這次 push 會更新它。

```bash
# 此分支第一次 push：設定 upstream
git push -u origin <current-branch>

# 之後的 push
git push
```

> ⚠️ **嚴格禁止** `git push --force` / `-f` / `--force-with-lease`。Push 被拒絕時，回報衝突並詢問使用者如何處理。

---

## 4. PR 標題格式

遵循和 `git-commit` skill 相同的 Commitizen 慣例：

```
<type>(<scope>): <subject>
```

| Type | 使用情境 |
|:---|:---|
| `feat` | 新功能或 API 串接 |
| `fix` | 修正 bug |
| `refactor` | 不改變行為的重構 |
| `chore` | 更新相依套件、更改設定 |
| `docs` | 只有文件 |

**Subject 語言**：和 commit subject 相同，見 `git-commit` skill 第 3 節（Subject 語言規則）。

**範例：**
```
feat(auth): 新增 JWT 過期自動登出機制
fix(order): 修正訂單數量為零時未回傳錯誤的問題
refactor(api): 將 paymentService 拆分為 charge 與 refund 函式
```

---

## 5. PR 內文範本

一律使用以下結構產生 PR 內文（標題依序為：摘要、變更、測試、備註）：

```markdown
## Summary

<!-- 用 1-3 句話說明這個 PR 做了什麼、為什麼 -->

## Changes

- 
- 
- 

## Testing

- [ ] 已新增 / 更新單元測試
- [ ] 整合測試通過（`npm test`）
- [ ] 已在本機開發伺服器手動測試

## Notes

<!-- 不相容變更、migration 步驟或給審查者的備註（沒有就刪除） -->
```

---

## 6. 執行流程

```
1. 執行事前檢查（分支、base、commit、未 commit 的變更）
2. 在 fenced code block 中印出建議的 PR 標題
3. 在 fenced code block 中印出建議的 PR 內文
4. 詢問："Confirm push and open PR?"（確認 push 並開 PR？）
5a. 使用者核准 → git push，然後建立 PR（第 7–9 節），或輸出標題 + 內文供貼上
5b. 使用者要求修改 → 修改、重新印出、再問一次
5c. 使用者拒絕 → 停止，不 push
```

**重要：使用者明確確認之前，絕不執行 `git push`。**

---

## 7. 偵測平台

```bash
git remote get-url origin
# 包含 "github.com"                    → GitHub CLI（第 8 節）
# 包含 "gitlab.com" 或自架的 GitLab     → GitLab CLI（第 9 節）
```

如果沒有安裝對應的 CLI，就以 code block 輸出標題 + 內文，讓使用者貼到網頁介面。

PR 內文寫入**作業系統暫存目錄**中的檔案（絕不放在 repo，以免被 commit），用完立即刪除。

---

## 8. GitHub CLI（`gh`）

### Windows PowerShell

```powershell
$base   = (git symbolic-ref --short refs/remotes/origin/HEAD) -replace '^origin/'   # 事前檢查步驟 2
$branch = git branch --show-current
$bodyFile = Join-Path $env:TEMP 'pr_body.md'
# 不含 BOM 的 UTF-8（PowerShell 5.1 的 Out-File 會加上 BOM，並顯示在 PR 內文中）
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
base="$(git symbolic-ref --short refs/remotes/origin/HEAD)"; base="${base#origin/}"   # 事前檢查步驟 2
body_file="$(mktemp)"
cat > "$body_file" << 'EOF'
[產生的 PR 內文]
EOF

gh pr create \
  --title "feat(auth): 新增 JWT 過期自動登出機制" \
  --body-file "$body_file" \
  --base "$base" \
  --head "$(git branch --show-current)"

rm "$body_file"
```

> Heredoc 在所有 bash 中都能用，包括 Git Bash。PowerShell 沒有這個語法，請使用上方的 PowerShell 區塊。

---

## 9. GitLab CLI（`glab`）

### Windows PowerShell

```powershell
$base   = (git symbolic-ref --short refs/remotes/origin/HEAD) -replace '^origin/'   # 事前檢查步驟 2
$branch = git branch --show-current
$bodyFile = Join-Path $env:TEMP 'mr_body.md'
[IO.File]::WriteAllText($bodyFile, $mrBody, (New-Object Text.UTF8Encoding $false))

# glab 以參數接收內文。PowerShell 7.3 之前的版本不會為原生程式跳脫內嵌的雙引號，
# 包含 " 的內文會被切斷，所以要先跳脫。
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
base="$(git symbolic-ref --short refs/remotes/origin/HEAD)"; base="${base#origin/}"   # 事前檢查步驟 2
body_file="$(mktemp)"
cat > "$body_file" << 'EOF'
[產生的 MR 內文]
EOF

glab mr create \
  --title "feat(auth): 新增 JWT 過期自動登出機制" \
  --description "$(cat "$body_file")" \
  --target-branch "$base" \
  --source-branch "$(git branch --show-current)"

rm "$body_file"
```

> 不加 `--remove-source-branch`：合併後是否刪除來源分支，由 repo 設定決定（或由使用者合併時選擇），不是由 agent 決定。只有使用者要求時才加上。

---

## 10. 反模式

| ❌ 不要 | ✅ 應該 |
|:---|:---|
| 用 `git push -f` 解決衝突 | 回報衝突，請使用者解決 |
| 未經確認就自動 push | Push 前一定要確認 |
| 沒問就 push 到預設分支 | 先詢問；PR 一定需要 feature 分支 |
| 把「push」當成「開 PR」 | 只 push，然後詢問是否開 PR |
| 寫死 `--base main` | 使用事前檢查步驟 2 找到的預設分支 |
| 把 PR 內文檔寫在 repo 裡 | 使用作業系統暫存目錄，並刪除檔案 |
| 跳過事前檢查 | 一定先執行步驟 1-4 |
| PR 內文留空 | 一定要依 commit 產生標題 + 內文 |
