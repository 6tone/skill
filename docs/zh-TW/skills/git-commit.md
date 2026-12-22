# Git Commit — 版本控制 Commit 風格

> 📖 **中文閱讀版，不是規則正本。** 正本：[skills/git-commit/SKILL.md](../../../skills/git-commit/SKILL.md)，翻譯自 commit `2ec5e81`。兩者不一致時以英文版為準。
> 標有「💡 為什麼」的段落是閱讀時的補充說明，英文版沒有，也不是規則。

**觸發說明（frontmatter `description`）**：依已暫存的變更產生 Commitizen 風格的 commit 訊息，並在使用者確認後執行 git commit。只在使用者明確要求 commit 時使用（「commit」、「提交」、「save progress to git」）；單獨說「done」、「save」或「wrap up」時不使用。

---

## 1. 觸發條件

**開始前要等到明確的意圖；嚴格禁止自行執行任何 git 指令。**

觸發語句（commit 意圖明確）：
「commit」、「commit please」、「提交」、「幫我 commit」、「save progress to git」

「打包」不是觸發語句：它通常是指 build 或 bundle。

**單獨出現時不算觸發**：「done」、「save」、「wrap up」、「that's it for now」、「current progress」。這些通常表示任務完成，而不是想要 commit。最多問一次：「要 commit 嗎？」，在使用者回答前什麼都不做。

---

## 2. 變更來源優先順序

1. **有已暫存的變更**（`git diff --cached` 有內容）→ **只以已暫存的變更作為唯一來源**。
2. **沒有已暫存的變更** → 停止並告知使用者：
   > 「目前沒有已暫存的變更。請先執行 `git add` 暫存你要 commit 的檔案。」

### 隔離規則

- **絕不執行 `git add .` 或 `git add -A`**；不要自行更動暫存區。
- 只執行 `git diff --cached`，不要執行 `git diff`（未暫存）。
- **不要提到未暫存的檔案**，包括 commit 訊息、body 或任何給使用者看的輸出。
- 未暫存的變更視為不在範圍內，完全忽略。

> 💡 為什麼：暫存區就是你親自挑選的 commit 內容。Agent 只看暫存區，才不會把你還沒改完的東西混進來。

---

## 3. Commit 格式（Commitizen 慣例）

```
<type>(<scope>): <subject>

[body — 選填]

[footer — 選填]
```

### Type 對照表

| Type | 使用情境 |
|:---|:---|
| `feat` | 新功能、頁面、API 串接、UI 元件、環境變數範本 |
| `fix` | 修正 bug、調整視覺樣式、修正邏輯 |
| `refactor` | 重構元件、移除無用程式碼 |
| `chore` | 更新相依套件、不改變行為的程式碼格式化和 lint 修正、`.env.example` 維護、重新命名腳本 |
| `docs` | 更新 README、API 文件、環境變數說明 |

### Scope 規則

- 使用小寫的模組 / 元件名稱：`auth`、`middleware`、`api`、`db`
- 多個 scope 以逗號分隔：`(app, lib/footer)`
- 可以使用以路徑表示的 scope：`lib/server-util`

### Subject 語言規則

- 所有 type（`feat`、`fix`、`refactor`、`chore`、`docs`）的 subject 一律使用**繁體中文**。
- 程式碼識別名稱保持原樣：函式、檔案、套件和變數名稱都不翻譯，以便搜尋：`新增共用元件 dialog`、`將 OAuthConfig 的 import 路徑改為絕對路徑`。
- 直接以動詞開頭；subject 結尾不加句號。

---

## 4. 執行流程（必須嚴格依序）

```
1. 執行 git diff --cached → 分析變更。
2. 在 fenced code block 中印出建議的 commit 訊息。
3. 詢問使用者："Confirm to execute commit?"（確認執行 commit？）
4. 依回覆行動：
   - 使用者核准（例如 "OK"、"yes"、"do it"）→ 執行 git commit -m "..."
   - 使用者要求修改 → 立即修改訊息，重新印出 code block，再問一次。
   - 使用者拒絕（例如 "no"、"cancel"）→ 停止流程，不 commit。
```

**重要：使用者明確確認之前，絕不執行 `git commit`。**

---

## 5. 技術執行標準

**單行訊息**：適用於所有 shell：

```bash
git commit -m "feat(auth): 新增 JWT 驗證中介層"
```

**有 body 的訊息**：寫入作業系統暫存目錄中的檔案（絕不放在 repo），用 `-F` commit，然後刪除。這樣可以避開各種 shell 引號差異：

```powershell
# Windows PowerShell 5.1：寫入*不含* BOM 的 UTF-8（Out-File/Set-Content 會在 subject 行加上 BOM）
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

> `$'...\n...'`（ANSI-C 引號）只在 bash/zsh 有效，PowerShell 會原封不動地傳遞。不要用在同時適用兩種 shell 的指示中。

**不得有 trailer**：不要以任何形式附加 AI 工具的簽名，包括 `Co-Authored-By: <AI tool or model>`、「Generated with …」或類似的行，即使工具預設會加上也一樣。

---

## 6. 輸出規則

- 不論變更量多大，一律只產生一則 commit 訊息。
- 只有在變更**明顯無關**時（例如 bug 修正混雜新功能），才附上一句建議：
  > 「你也可以拆成 2 個 commit。需要參考範例嗎？」
  > 保持簡短，不要詳細解釋。

---

## 7. Commit 範例

```
feat(app, lib/footer): 新增 Footer warningList props 支援客製化警告列表

fix(auth): 修正登入頁 Token 過期後未自動導回的問題

refactor(app): 建立 icon item 元件並替換重複程式碼

chore(env): 更新 .env.example，補充 REDIS_URL 欄位說明

docs(api): 更新訂單查詢 API 的 response 欄位定義
```

---

## 8. 反模式

| ❌ 不要 | ✅ 應該 |
|:---|:---|
| 自行執行 `git add .` 或 `git commit -a` | 只 commit 已經暫存的內容。 |
| 在 commit body 描述未暫存的檔案 | 完全忽略未暫存的檔案；只分析 `git diff --cached`。 |
| 附加 `Co-Authored-By: <AI tool>` 或「Generated with …」 | Commit 訊息嚴格維持 Commitizen 格式，不加 trailer。 |
| 對多行訊息使用特定 shell 的引號技巧 | 單行 → `-m`；有 body → 暫存檔 + `git commit -F`（第 5 節）。 |
| 使用者回覆模糊就立刻 commit | 等待明確的確認關鍵字。 |
| 把「done」/「wrap up」當成 commit 要求 | 問一次，或什麼都不做。 |
