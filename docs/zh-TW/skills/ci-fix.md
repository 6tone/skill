# CI Fix — Pipeline 失敗診斷與解決

> 📖 **中文閱讀版，不是規則正本。** 正本：[skills/ci-fix/SKILL.md](../../../skills/ci-fix/SKILL.md)，翻譯自 commit `8ffb474`。兩者不一致時以英文版為準。
> 標有「💡 為什麼」的段落是閱讀時的補充說明，英文版沒有，也不是規則。

**觸發說明（frontmatter `description`）**：透過閱讀 log、找出根本原因並套用針對性修正，來診斷和修復失敗的 CI pipeline 工作。使用時機：PR 或分支的 CI 檢查失敗、測試在本機通過但在 CI 失敗，或被要求「fix CI」、「make the pipeline green」或「unblock the PR」。

---

## 1. 觸發條件

- 「CI is failing」、「fix the pipeline」、「make it green」、「unblock the PR」
- PR 因檢查失敗而被阻擋
- 測試在本機通過，但在 CI 環境失敗

---

## 2. 診斷流程（一律依此順序）

```
步驟 1：閱讀 CI log
    ├─ GitHub: gh run list --branch <branch>  →  gh run view <run-id> --log-failed
    ├─ GitLab: glab ci view  /  glab ci trace <job-id>
    └─ 找出失敗的工作名稱（例如 "test"、"lint"、"build"）

步驟 2：分類失敗類型
    ├─ 測試失敗          → 第 3 節
    ├─ Lint / 格式錯誤    → 第 4 節
    ├─ Build 錯誤        → 第 5 節
    └─ 環境錯誤          → 第 6 節
```

**沒有先讀實際的 CI log，絕不猜測修正方式。**

---

## 3. 解決測試失敗

### 3a. 閱讀失敗的測試輸出

```bash
# 先在本機重現（前 100 行）
npm test -- --verbose 2>&1 | head -100

# 只執行失敗的測試檔
npx jest path/to/failing.test.js --verbose
```

PowerShell 沒有 `head`：使用 `npm test -- --verbose 2>&1 | Select-Object -First 100`。

### 3b. 常見原因與修正

| CI Log 模式 | 根本原因 | 修正方式 |
|:---|:---|:---|
| `Cannot connect to MongoDB` | CI 環境沒有設定測試資料庫 | 在 CI 環境設定 `DB_URI`（名稱和 `.env.test` 相同） |
| `Nock: Disallowed net connect` / `No match for request` | 測試中嘗試了真實的 HTTP 呼叫 | 為缺少的請求加上 nock mock |
| `Timeout exceeded` | `afterAll` 沒有關閉資料庫連線 | 在 teardown 加入 `await mongoose.disconnect()` |
| `Expected X, received undefined` | Mock 回傳的結構不符 | 檢查 `.mockResolvedValue()` 的結構 |
| `ECONNREFUSED 127.0.0.1:6379` | CI 中沒有 Redis | 在 CI 設定中加入 Redis service（見 3c） |

### 3c. 在 CI 中加入 service

> 編輯 CI 設定屬於紅區變更（`AGENTS.md` 第 3 節）：提出 diff 並等待核准。

**GitHub Actions**（`.github/workflows/test.yml`）：工作在 runner 上執行，透過 `localhost` 連到 service：
```yaml
services:
  mongodb:
    image: mongo:7
    ports:
      - 27017:27017
  redis:
    image: redis:7
    ports:
      - 6379:6379
env:
  NODE_ENV: test
  DB_URI: mongodb://localhost:27017/myapp_test
  REDIS_URL: redis://localhost:6379
```

**GitLab CI**（`.gitlab-ci.yml`）：透過 **image 名稱**（或 `alias`）連到 service，不是 `localhost`：
```yaml
test:
  services:
    - mongo:7
    - redis:7
  variables:
    NODE_ENV: test
    DB_URI: mongodb://mongo:27017/myapp_test
    REDIS_URL: redis://redis:6379
```

---

## 4. 解決 Lint / 格式錯誤

```bash
# 在本機執行 lint 以重現
npm run lint

# 自動修正可修正的問題
npm run lint -- --fix

# 執行 prettier 檢查
npx prettier --check "src/**/*.js"

# 自動修正 prettier
npx prettier --write "src/**/*.js"
```

> 如果 `prettier`（或 linter）不在 `devDependencies` 中，`npx` 會下載它，要先詢問（`danger-zone` 第 1 節）。

**修正之後**：格式變更要放在獨立的 commit。列出更改的檔案，請使用者暫存（或核准 `git add <listed files>`），然後依照 `git-commit` skill 進行，例如 `chore(lint): 修正 ESLint 警告與 Prettier 格式`。

> `git add -p` 是互動式指令，agent 無法操作，只能由使用者執行。

---

## 5. 解決 Build 錯誤

```bash
# 在本機重現（npm run build 屬於紅區，先詢問）
npm run build 2>&1 | head -50
```

PowerShell：`npm run build 2>&1 | Select-Object -First 50`。

| CI Log 模式 | 根本原因 | 修正方式 |
|:---|:---|:---|
| `Module not found` | Import 路徑錯誤或缺少相依套件 | 先檢查檔案路徑；缺少相依套件 → 提議 `npm install` 並等待核准 |
| `SyntaxError: Unexpected token` | Node 版本不符 | 讓 CI 的 Node 版本和本機一致（檢查 `.nvmrc`） |
| `Cannot find module 'X'` | 相依套件不在 `package.json` 中 | 提議 `npm install X`（紅區，等待核准），然後 commit `package.json` + lockfile |
| `Heap out of memory` | Bundle 對 CI runner 來說太大 | 在 CI 環境加入 `NODE_OPTIONS=--max-old-space-size=4096` |

---

## 6. 環境 / 設定錯誤

```bash
# CI log 中的常見模式：
# Error: Missing required environment variable: JWT_SECRET
```

**解決檢查清單：**
1. 檢查 `.env.example`：該變數有記載嗎？
2. 把變數加入 CI secrets（GitHub：Settings → Secrets → Actions）
3. 在 CI workflow 檔中引用它：
   ```yaml
   env:
     JWT_SECRET: ${{ secrets.JWT_SECRET }}
     NODE_ENV: test
   ```
4. **絕不在 workflow 檔中寫死機密**，一律使用 `${{ secrets.VAR_NAME }}`

---

## 7. 「本機通過、CI 失敗」檢查清單

猜測之前，先逐項檢查：

- [ ] Node 版本相符嗎？比對 `.nvmrc` 和 CI 的 `node-version`
- [ ] 所有環境變數都在 CI secrets 中嗎？
- [ ] CI 中使用的是 `npm ci` 而不是 `npm install` 嗎？（`npm ci` 的結果是確定的）
- [ ] CI 中已設定測試資料庫，而且連得到嗎？
- [ ] 測試檔中有沒有殘留 `console.log`、`nock.recorder.rec()` 或 `nock.enableNetConnect()`？
- [ ] 測試載入的是 `.env.test`（不是 `.env`）嗎？見 `testing` skill 第 2 節。
- [ ] 檔案路徑大小寫正確嗎？（macOS 不區分大小寫，Linux CI 會區分）
- [ ] 有沒有 `test.only` 或 `describe.only` 跳過了必要的 setup 測試？

> 💡 為什麼：Windows 預設同樣不區分檔名大小寫。`import './UserCard'` 在你的電腦找得到 `userCard.js`，到了 Linux CI 就會找不到。

---

## 8. 修正之後

```bash
# push 前先在本機驗證修正
npm test
npm run lint
npm run build  # 適用時；屬於紅區，先詢問
```

然後交給 `git-commit` skill（使用者暫存，agent 提議訊息），例如 `fix(ci): 補充 Redis service 設定至 GitHub Actions workflow`。

**只有使用者要求時才 push（`create-pull-request` skill），絕不 force push。**

---

## 9. 反模式

| ❌ 不要 | ✅ 應該 |
|:---|:---|
| 沒讀 CI log 就猜測修正方式 | 一定先讀實際的失敗輸出 |
| 為了通過 CI 而跳過測試、放寬 assertion、加入 exclude、降低覆蓋率門檻或加入抑制註解 | 修正根本原因；如果檢查本身似乎有錯，先詢問（`testing` skill 第 12 節） |
| 在 workflow 檔中寫死機密 | 使用 `${{ secrets.VAR_NAME }}` |
| 用 `git push -f` 來「重試」CI | Push 一個正式的修正 commit |
| 在同一個 commit 中修正 lint 和邏輯 | Lint 和邏輯變更分成不同 commit |
