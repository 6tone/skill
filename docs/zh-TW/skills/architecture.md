# Architecture — 目錄與架構紀律

> 📖 **中文閱讀版，不是規則正本。** 正本：[skills/architecture/SKILL.md](../../../skills/architecture/SKILL.md)，翻譯自 commit `deb197d`。兩者不一致時以英文版為準。
> 標有「💡 為什麼」的段落是閱讀時的補充說明，英文版沒有，也不是規則。

**觸發說明（frontmatter `description`）**：落實目錄結構紀律、關注點分離和分層架構規則。使用時機：新增檔案或目錄、設計 service 層、判斷工具函式該放 lib/ 還是 services/、為有資料庫與無狀態 proxy 專案區分邏輯，或讓前後端在部署後保持相同版本。

本文件在所有專案中落實關注點分離（SoC）和目錄紀律。

---

## 1. 系統架構宣告（每個專案必填）

每個專案都在根目錄 `AGENTS.md` 的**專案背景（Project Context）** 區塊宣告架構參數（Frontend、Backend、`HAS_DATABASE`、`DB_TYPE`、Role、工具函式目錄）。先讀取這些內容，再判斷下列哪些規則和分支適用。

如果 `AGENTS.md` 沒有專案背景，或仍有 `[...]` 佔位文字，先請使用者填寫，再套用各分支的規則。

---

## 2. 通用分層架構

各層的詳細職責和嚴格禁止事項，請見 `coding-standards` skill 第 1 節。
所有專案都必須嚴格遵循 `Request → Controller/Route → Service → [Repository/Model → DB]` 流程。

---

## 3. 🔀 資料庫架構分支

依專案的 `HAS_DATABASE` 值（在 `AGENTS.md` 宣告）適用不同規則：

---

### 3-A. 有資料庫（HAS_DATABASE = true）

#### 3-A-1. `lib/` 目錄的純粹性
- `lib/` 目錄裡的檔案必須 100% 是通用工具函式或驅動程式（例如 Redis client、AES 加密器）。
- **嚴格禁止**：在 `lib/` 中 import 任何 `models/` 或 `services/`。
- **嚴格禁止**：在 `lib/` 中撰寫任何特定領域的商業邏輯。

#### 3-A-2. Schema 設計紀律
- 複製現有 schema/model 來建立新的時，要逐一檢查每個限制條件（例如 `required: true`）。
- **不要盲目複製貼上** schema，以免遺漏必填欄位，導致資料庫寫入失敗。

#### 3-A-3. Schema 錯誤處理（開發階段）
開發或測試期間，如果 schema 設定錯誤導致後續寫入失敗：
- AI **必須優先提議「刪除 collection/table 後重建」**，但只限本機開發資料庫或 `*_test` 資料庫，而且要先經使用者核准（刪除屬於紅區）。絕不可用於共用、staging 或正式資料庫，那些需要經過審查的 migration。
- **嚴格禁止**：在開發階段自行撰寫複雜的 migration 腳本或修補資料的迴圈來修正 schema 錯誤。保持資料庫乾淨。

---

### 3-B. 無資料庫（HAS_DATABASE = false）— 無狀態 Proxy 模式

適用於 BFF（Backend For Frontend）或 API Proxy 專案。

#### 3-B-1. 核心限制

| 禁止的操作 | 說明 |
|:---|:---|
| Import SQL/NoSQL 資料庫 client | 系統不得在本地保存資料。 |
| 產生 JWT（在後端） | Token 來自目標 API，必須直接傳遞。 |
| 建立伺服器端 session | 完全無狀態；沒有伺服器 session 儲存（例如 Redis）。 |

- **允許**：對高頻率、非敏感的讀取 API 使用有限的記憶體快取。不要跨請求儲存使用者敏感資料。

#### 3-B-2. Token 與狀態管理

每個專案選擇**一種**模式，並記錄在 `AGENTS.md` 第 2 節。兩種模式互斥：JavaScript 無法讀取 HttpOnly cookie，因此也不可能把該 token 放進 header。

| | 模式 A：HttpOnly cookie（優先） | 模式 B：`Authorization` header（備案） |
|:---|:---|:---|
| 適用時機 | 前端和 BFF 屬於同一個 site（相同網域或子網域） | 無法使用 cookie（嚴格跨站、非瀏覽器用戶端） |
| Token 放哪裡 | BFF 設定的 `HttpOnly; Secure; SameSite=Lax` cookie | 記憶體（優先）或 `localStorage` |
| 前端 `apiClient` | `withCredentials: true`；絕不接觸 token | 注入 `Authorization: Bearer <token>` |
| BFF | 讀取 cookie，並在呼叫上游時設定 `Authorization` | 原封不動地轉發 header |
| 額外要求 | CSRF 防護（`SameSite` + 會改變狀態的請求使用 CSRF token） | 嚴格的 CSP，因為任何 XSS 都能竊取 token |

- 兩種模式下，BFF 都**不會修改 token payload**。

> 💡 為什麼：模式 A 的 token 連網頁自己的 JavaScript 都讀不到，就算網站被注入惡意腳本，也偷不走 token，所以優先採用。

#### 3-B-3. 處理 `401 Unauthorized`
- 前端 `apiClient` 的 interceptor 把 `401`（由 BFF 從上游 API 轉發）視為「已登出」：
  1. 清除用戶端的使用者狀態（模式 B：也清除儲存的 token；模式 A：呼叫 BFF 的登出 route 來清除 cookie）。
  2. 導向登入頁。
- 部署後讓前後端保持相同版本，是另一套機制：第 3-C 節。

---

### 3-C. 前端 / 後端版本一致性（任何有前端的專案）

目標：部署後，前端和後端執行相同版本。舊前端不得把舊格式資料送到新後端，新後端的回應也不得讓舊前端壞掉。

**版本來源**：`APP_VERSION`，由部署流程設定（例如 git commit SHA 或 release tag），絕不在啟動時產生。同一版本的所有實例共用這個值，因此單純重啟或增加實例都不會觸發任何動作。後端在每個回應中以 `X-App-Version` 回傳它。

前端如何使用它，取決於專案的發布方式。把模式記錄在 `AGENTS.md` 第 2 節：

| | 模式 1：一起發布（同一 repo、一起部署） | 模式 2：獨立的前端團隊或發布 |
|:---|:---|:---|
| 前端版本 | 從同一個 `APP_VERSION` 內建 | 自有版本編號 |
| 檢查方式 | `apiClient` 在每個請求送出 `X-App-Version`；後端 middleware 在**進行任何處理前**，以 `409 SYSTEM_CLIENT_OUTDATED` 拒絕版本不符的請求 | 後端只公布 `X-App-Version`；前端如何反應，由雙方團隊約定 |
| 版本不符時的前端行為 | 清除快取的 app 資料（**保留登入狀態**），然後重新載入 | 依約定處理。不要自行實作前端處理，要詢問使用者 |

```js
// 後端（兩種模式）：公布版本。模式 1 還會拒絕過期的用戶端。
const APP_VERSION = process.env.APP_VERSION;
if (!APP_VERSION) throw new Error('APP_VERSION is not set'); // 在部署時設定，不是啟動時

app.use((req, res, next) => {
  res.setHeader('X-App-Version', APP_VERSION);
  const clientVersion = req.get('X-App-Version'); // 只有模式 1；健康檢查、webhook、伺服器間呼叫不會有
  if (clientVersion && clientVersion !== APP_VERSION) {
    return next(new AppError('SYSTEM_CLIENT_OUTDATED', 409, 'A new version is available.'));
  }
  next();
});
```

```js
// 前端 apiClient（模式 1）。APP_VERSION 在 build 時注入，例如 import.meta.env.VITE_APP_VERSION
apiClient.interceptors.request.use((config) => {
  config.headers['X-App-Version'] = APP_VERSION;
  return config;
});

apiClient.interceptors.response.use(undefined, (error) => {
  const { status, data, headers } = error.response ?? {};
  if (status === 409 && data?.code === 'SYSTEM_CLIENT_OUTDATED') {
    const serverVersion = String(headers?.['x-app-version'] ?? 'unknown');
    if (sessionStorage.getItem('reloadedFor') !== serverVersion) {
      sessionStorage.setItem('reloadedFor', serverVersion); // 每個版本最多重新載入一次
      clearCachedAppData(); // 只清 app 資料，保留登入狀態
      window.location.reload();
    } else {
      showRefreshNotice(); // 已經重新載入過一次：請使用者手動重新整理，避免無限循環
    }
  }
  return Promise.reject(error);
});
```

- **每個版本只重新載入一次**：滾動部署期間，新舊實例會同時回應；沒有 `sessionStorage` 的保護，頁面可能會不斷重新載入。
- **提供 `index.html` 時加上 `Cache-Control: no-cache`**，否則重新載入時可能從快取取得舊的 bundle。檔名帶 hash 的 JS / CSS 檔可以繼續快取。
- **跨來源的前端**：CORS 必須允許該請求 header，並公開該回應 header（`security-guidelines` skill 第 4 節）。
- 已經用 `X-Server-Id` header 做這件事的專案，可以保留該名稱。啟動時產生的隨機 ID 不是版本：每次重啟都會改變，各實例也不相同。因此要把它的值換成 `APP_VERSION`。
- 這裡談的是版本，不是 session：登出見上方 3-B-3，單一 session 限制見 `security-guidelines` skill 第 6 節。

---

## 4. DRY 原則（通用）

**撰寫任何工具函式之前**，AI **必須先檢查 `AGENTS.md` 宣告的工具函式目錄**和 `lib/` 中現有的 helper：
- 已有符合的工具函式：用 import 重用。嚴格禁止重複撰寫。
- 沒有：可以在適當的工具函式目錄中建立。

最常被重複撰寫的 helper 類別，撰寫新的之前先搜尋這些：
- 日期 / 時間格式化和時區轉換
- 非同步流程控制（sleep、重試、並行數限制）
- 加密 / 雜湊
- 型別和輸入檢查

---

## 5. 目錄結構軟凍結

- AI **不得自行建立新的頂層目錄**。
- 需要新資料夾時，在實作計畫中提出，並**等待使用者核准**後才建立。

---

## 6. 路徑慣例

- 使用相對路徑（`../`、`./`）。
- **嚴格禁止**：寫死系統絕對路徑。
- 前端和後端程式碼必須嚴格隔離。前端不得 import 後端模組，反之亦然。

---

## 7. 目錄結構圖

> 📌 專案**實際**的目錄樹在根目錄 `AGENTS.md` 的**目錄結構（Directory Map）** 區塊。所有 AI 檔案操作和 SoC 規則都以該圖為準。下方的目錄樹只是它所依據的參考結構。

```
project-root/
├── src/                         ← （扁平結構則移除）
│   ├── routes/                  ← Controller / HTTP 進入點
│   ├── services/                ← 商業邏輯層
│   ├── models/                  ← 資料庫 schema / ODM model（僅 HAS_DATABASE = true）
│   ├── repositories/            ← 資料庫查詢封裝          （僅 HAS_DATABASE = true）
│   └── middleware/              ← 認證、錯誤處理、流量限制
├── lib/                         ← 通用工具和驅動程式（沒有領域邏輯）
│   └── helpers/                 ← 工具函式目錄（名稱在 AGENTS.md 宣告）
├── tests/
│   └── integration/             ← 以 Supertest 為基礎的 API 測試
├── .env                         ← 只在本機；絕不 commit
├── .env.example                 ← 會 commit 的範本，值留空
└── package.json
```

**操作說明**（適用於 `AGENTS.md` 中的結構圖，不是本 skill）：
1. 刪除沒用到的層（例如 `HAS_DATABASE = false` 時移除 `models/` 和 `repositories/`）。
2. 加入不符合參考結構的專案專屬資料夾。
3. 每次核准並建立新的頂層目錄時，都要更新結構圖。
