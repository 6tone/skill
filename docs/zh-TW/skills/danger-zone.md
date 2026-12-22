# Danger Zone — 受限制的操作

> 📖 **中文閱讀版，不是規則正本。** 正本：[skills/danger-zone/SKILL.md](../../../skills/danger-zone/SKILL.md)，翻譯自 commit `4de3552`。兩者不一致時以英文版為準。
> 標有「💡 為什麼」的段落是閱讀時的補充說明，英文版沒有，也不是規則。

**觸發說明（frontmatter `description`）**：限制 AI 的終端機、檔案系統、git、資料庫和對外網路操作，以防止無法復原的損害和真實 IP 外洩。使用時機：AI 即將執行任何套件管理指令、檔案刪除、git 操作、連線到正式資料庫或環境不明的資料庫、破壞性資料庫語句，或從本機向外部網站發出請求（curl、ssh、網頁擷取、瀏覽器、腳本）。

本文件限制 AI agent 在終端機和系統層級的行為，以防止無法復原的損害。

> **`AGENTS.md` 不存在或未填寫**（沒有檔案，或第 2 節仍有 `[...]` 佔位文字）：在使用者確認之前，沒有任何主機算是測試端點或已知目標，也沒有任何資料庫連線算是開發 / 測試環境。每個離開這台機器的請求都要先通知（6.2），localhost 和 6.2 列出的信譽良好公司除外。Schema 變更、新增頂層目錄、docker / CI 設定變更都需要核准，和紅區相同。告知使用者一次 `AGENTS.md` 不存在或未填寫。

---

## 1. 套件管理（任何套件管理工具）

任何套件管理操作，不論是 npm、pnpm、yarn、pip 或其他工具，AI **必須先提出計畫，等到使用者明確核准**才能執行。下表以 npm 指令為例；同樣適用於 `pnpm install` / `add` / `remove` / `update`、`yarn add` / `remove` / `upgrade`、`pip install` / `uninstall`、`bun install` / `add` / `remove` / `update`，以及 `pnpm dlx`、`yarn dlx`、`bunx`、`pipx run` 等一次性執行工具。

| 禁止自行執行的指令 | 原因 |
|:---|:---|
| `npm install` / `npm i` / `npm add`（不論有沒有 `<pkg>`） | 會改動 `package.json`、lockfile 和 `node_modules` |
| `npm ci` | 會刪除並重新安裝 `node_modules` |
| `npm uninstall` / `npm un` / `npm remove` / `npm rm` | 可能破壞系統現有的相依套件 |
| `npm update` / `npm up` | 可能引入不相容的版本更新 |
| `npm run build`（以及其他 build / release 腳本） | 會產生 build 產物並影響部署，屬於 `AGENTS.md` 的紅區 |
| `npx <pkg>`，且 `<pkg>` 不在專案的相依套件中 | npx 會下載並執行第三方程式碼。先檢查 `package.json`；用 `npx` 執行已安裝的套件（例如 `npx jest`）不需核准。 |

---

## 2. 檔案系統保護

| 禁止的操作 | 平台 | 替代做法 |
|:---|:---|:---|
| `rm -rf [node_modules 以外的任何目錄]` | Linux / macOS / Git Bash | 列出目標檔案，請求確認，然後才刪除 |
| `Remove-Item -Recurse -Force [node_modules 以外的任何目錄]` | Windows PowerShell | 同上 |
| 直接編輯或刪除 `.git/` 裡的檔案，或修改 / 刪除 `.env` 和 `.vscode/` | 全部 | 嚴格禁止，沒有替代做法。Git 指令由第 3 節規範。 |

> 用 `rm -rf` / `Remove-Item` 刪除 `node_modules` 不需核准（可以重新產生）：告知使用者後直接進行。但之後重新安裝需要核准（第 1 節）。

---

## 3. Git 版本控制限制

### ✅ 豁免（唯讀，不需授權）

以下唯讀 git 指令可以自行執行，不需使用者授權：

| 允許的指令 | 用途 |
|:---|:---|
| `git status` / `git status --short` | 查看工作目錄狀態 |
| `git diff` / `git diff --cached` / `git diff <a>..<b>` | 檢視變更（`git-commit` skill 需要用到 `--cached`） |
| `git show <ref>` | 檢視某個 commit |
| `git log --oneline` / `git log -n <N>` / `git log <a>..<b>` | 閱讀 commit 歷史 |
| `git branch --show-current` / `git branch -a` | 辨識分支 |
| `git remote get-url origin` | 偵測遠端平台（GitHub / GitLab） |

### 🚫 禁止（寫入 / 破壞性，需要授權）

| 禁止的操作 | 說明 |
|:---|:---|
| 自行執行**寫入類** `git` 指令 | 必須等使用者明確指示（例如「commit」、「push」） |
| `git push -f` / `git push --force` / `--force-with-lease`（flag 在任何位置都算） | 嚴格禁止。覆寫遠端歷史會造成團隊協作災難。 |
| `git reset --hard` | 先詢問；使用者同意該指令後才執行。同時提供 `git stash` 作為較安全的選項。 |
| `git branch -D <name>` | 先詢問；使用者同意後才執行。說明是哪個分支，以及是否有未合併的 commit。 |
| `git add .` / `git add -A` / `git add --all` / `git commit -a` / `git commit -am` | 禁止自行暫存所有檔案。必須由使用者選擇要暫存的檔案。 |
| `git clean -f` / `git checkout .` / `git checkout -- <path>` / `git restore .` | 禁止：會無聲無息地丟棄未 commit 的工作。列出檔案並詢問。 |
| `git stash drop` / `git stash clear` | 未經詢問不得執行：stash 刪除後很難復原。先顯示 stash 的內容（`git stash show -p`）再詢問。 |

> `git add -p`（互動式分段暫存）要由**使用者**執行，由使用者逐一選擇每個區塊。Agent 無法操作互動式指令；請使用者自行暫存，或提議 `git add <明確的檔案清單>` 並等待核准。

> 💡 為什麼：未 commit 的修改不在 git 歷史裡，被 `git restore` 或 `git clean` 清掉後，通常無法用 git 找回。

---

## 4. 資料庫操作限制

- 絕不連線到**正式資料庫**，不論使用哪種工具：終端機用戶端、腳本、資料庫 GUI 或連接器（`AGENTS.md` 規則 5）。讀取也包括在內。需要在正式資料庫執行時，寫出語句，由使用者執行並分享結果。
- **這是哪個環境？** 開發 / 測試是指列在 `AGENTS.md` 第 2 節的資料庫，或在這台機器上為本專案執行的資料庫（例如專案的 docker 服務或 `*_test` 資料庫，但不包括通往遠端資料庫的 tunnel 或 port-forward）。連接器工具的名稱可能只叫 `query`：第一次呼叫前，先確認它使用哪個連線。沒列出或不清楚 → 視為正式環境，不要連線，並詢問使用者。
- **開發 / 測試資料庫**：讀取不需通知。任務需要的寫入可以直接進行，不必詢問，之後回報哪些 table 或 collection 改變了、影響多少列，以及如何復原。不要碰任務不需要的資料。
- **連接器**（例如 MCP server）：憑證應該只能連到開發 / 測試環境。如果連接器也能連到正式環境，告知使用者，並且不要使用。能在伺服器上執行指令的連接器屬於遠端 shell（6.3），不是資料庫連線。
- 在開發 / 測試資料庫上，執行會破壞資料或結構的語句前要先詢問，並說明是哪個資料庫、會失去什麼。例如 `DROP TABLE` / `DROP DATABASE`、`TRUNCATE`、沒有 `WHERE` 的 `DELETE` / `UPDATE`、`db.dropDatabase()`、`db.collection.deleteMany({})`、批次刪除 / 覆寫腳本。例外：在名稱通過 `_test` 檢查的資料庫上，執行測試的 setup 和 teardown（`testing` skill 第 2c 節）。

> 💡 為什麼：tunnel 或 port-forward 的網址看起來是 `localhost`，實際上可能連到遠端的正式資料庫，所以不能只看網址就認定是本機。

---

## 5. 系統層級操作禁令

| 禁止的操作 | 平台 | 說明 |
|:---|:---|:---|
| `kill -9 <PID>`（非本專案的程序） | Linux / macOS | 禁止終止不明程序 |
| `taskkill /F /PID <PID>` | Windows PowerShell | 同上 |
| 把下載內容直接導入 shell：`curl … \| bash`、`wget … \| sh`、`irm … \| iex`（`Invoke-RestMethod` 導入 `Invoke-Expression`） | 全部 | 會在沒看過內容的情況下執行下載的程式碼。先把腳本下載成檔案，給使用者看過，核准後才執行（`AGENTS.md` 規則 2） |
| 永久設定環境變數：把 `export VAR=value` 附加到 `~/.bashrc` / `~/.zshrc` / `~/.profile` | Linux / macOS / Git Bash | 專案變數應放在 `.env`，而 agent 絕不編輯該檔：把要加入的那一行完整交給使用者（`AGENTS.md` 規則 4），並在 `.env.example` 加上該 key 和空值 |
| `setx VAR value` / `[Environment]::SetEnvironmentVariable(..., 'User' 或 'Machine')` | Windows | 同上 |

> 只為目前指令設定一次性的 `export VAR=value` 或 `$env:VAR = 'value'` 沒有問題，shell 關閉後就會消失。

---

## 6. 對外連線保護

### 6.1 正式環境 API

- 禁止為了測試或變更資料而連線到任何**正式環境 API** 端點（包括你自己專案的正式後端），不論使用哪種工具：終端機指令、腳本、網頁擷取工具或瀏覽器工具。
- 測試應使用 Postman、本機開發伺服器或有結構的整合測試，而不是對正式環境發送請求。

### 6.2 真實 IP 保護（連線前先通知）

AI 從**使用者的電腦**發出的每個請求，目的地都會看到使用者的真實 IP。是否先開 VPN 由使用者決定，而且使用者需要一點時間操作。

**適用範圍**：只有 agent 在使用者自己的電腦上執行時才適用。在雲端 session、遠端主機或 CI 中不需通知，但要說明請求從哪台機器發出。

**涵蓋所有連線方式**：`curl` / `wget` / `curl.exe`、`Invoke-WebRequest` / `iwr` / `Invoke-RestMethod` / `irm`、網頁擷取工具、瀏覽器工具、`node` / `python` 腳本，以及會送出真實 HTTP 請求的測試。（`ssh` / `scp` / `rsync` 則完全不得執行，見 6.3。）

| 目的地 | 處理方式 |
|:---|:---|
| 信譽良好的公司自己經營的網站和內容：例如 GitHub、Google、AWS、Cloudflare、npm registry、PyPI、Microsoft、OpenAI、Anthropic、MDN、官方文件 | ✅ 不需通知 |
| `AGENTS.md` 第 2 節列出的測試端點（本機、dev 或 staging，絕不能是正式環境） | ✅ 不需通知，僅限測試請求 |
| `AGENTS.md` 第 2 節列出的開發 / 測試資料庫 | ✅ 不需通知；可以執行什麼見第 4 節 |
| 在台灣屬敏感或違法的網站：賭博、成人、盜版、未經許可的金融 / 加密貨幣平台 | 🔔 通知並等待 |
| 封鎖或限制台灣 IP 的網站（有地區限制的服務） | 🔔 通知並等待 |
| `AGENTS.md` 第 2 節列出的網路目標：爬蟲目標及其來源 IP、專案的公開網域 | 🔔 通知並等待，即使網站看起來正當。即使如此，專案自己的正式環境仍不得存取（6.1） |
| 性質不明的小型或未知網站 | 🔔 通知並等待，視為敏感網站 |

**信譽屬於網站的經營者，不屬於它的主機。** 位於 Cloudflare 後方、架在 AWS / S3 / Vercel 上，或放在 GitHub Pages（`*.github.io`）的第三方網站，都依其擁有者判斷。架在大公司的雲端或 CDN 上，並不會因此豁免。

**如何通知**：說明主機、完整指令和必要原因，提醒使用者確認是否該開 VPN；如果知道網站需要特定出口地區（例如它封鎖台灣），也要一併說明。然後等待回覆。使用者同意後才進行（例如「好了」「VPN 已開」「不用開」）。同意只涵蓋該次請求，除非使用者明確擴大到整個 session。

**目標阻擋請求時**（403、429、CAPTCHA、地區封鎖）：停止並回報發生了什麼。不要重試，也不要自行更換 IP、proxy、VPN 地區或 user agent，下一步由使用者決定。

**診斷網路目標**，依以下優先順序：

1. 寫出指令，由使用者**在專案的伺服器上**執行（例如 AWS 主機），這樣目標看到的是伺服器的 IP，和平常爬取時一樣。
2. 寫出指令，由使用者開啟 VPN 後在本機執行。
3. 只有使用者同意時：通知後由 agent 自行在本機執行。

**絕對不要**：

- 未經通知就從使用者的電腦對目標使用 `--resolve` / `Host` header 技巧或 `/cdn-cgi/trace`。這些做法會直接打到來源主機或 CDN，並留在其存取紀錄中。
- 用外部的「我的 IP 是什麼」服務檢查 VPN，因為這個請求本身就會洩漏 IP。直接詢問使用者。
- 把 VPN 或使用者同意當成可以連到正式環境的許可。不論哪種情況，6.1 都適用；正式環境由使用者操作。

> 強制程度取決於工具。工具支援權限規則或終端機拒絕清單時，skill pack 中對應的 adapter 會讓 `curl` / `wget` / `Invoke-WebRequest` / `Invoke-RestMethod` 先詢問，並封鎖 `ssh` / `scp` / `rsync`。由於規則無法分辨主機，連線測試端點時也會出現詢問。網頁擷取和瀏覽器工具通常不在涵蓋範圍內。因此，上述判斷永遠都需要。

### 6.3 遠端 Shell（絕不使用）

伺服器和主機環境由使用者處理。Agent 絕不執行 `ssh`、`scp`、`sftp`、`rsync` 或任何其他遠端登入或複製，包括它們的 `.exe` 形式、PuTTY 工具（`plink`、`pscp`、`psftp`）和雲端 CLI session（`aws ssm start-session`、`gcloud compute ssh`、`az ssh`）。不論是診斷、部署還是「只是快速看一下」，都不行。

某個步驟必須在伺服器上執行時：

1. 寫出完整指令，說明為什麼需要，以及預期會有什麼輸出。
2. 使用者執行並分享輸出。
3. 根據輸出繼續；如果還需要更多伺服器端步驟，就重複上述流程。
