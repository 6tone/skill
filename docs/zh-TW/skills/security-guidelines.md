# Security — 安全準則

> 📖 **中文閱讀版，不是規則正本。** 正本：[skills/security-guidelines/SKILL.md](../../../skills/security-guidelines/SKILL.md)，翻譯自 commit `0d08ee1`。兩者不一致時以英文版為準。
> 標有「💡 為什麼」的段落是閱讀時的補充說明，英文版沒有，也不是規則。

**觸發說明（frontmatter `description`）**：套用安全要求，涵蓋輸入驗證、資料遮罩、機密管理、CORS、流量限制、session 保護和 SSRF。使用時機：新增認證流程、處理使用者敏感資料、設定 CORS 政策、安裝第三方套件，或撰寫會擷取 URL 的程式碼（proxy、爬蟲、webhook）。

本文件定義所有專案通用的安全要求。

---

## 1. 輸入驗證與注入防護

用**允許清單 schema** 驗證，而不是尋找「攻擊模式」。黑名單過濾會漏掉各種編碼，也會誤擋正當輸入。

| 威脅 | 必要的防護 | ❌ 不算防護 |
|:---|:---|:---|
| 格式錯誤 / 非預期的輸入 | 在 route 以 schema（`zod`、`joi`、`pydantic`）驗證每個 body、query 和 param；以 `400` 和失敗的欄位拒絕 | 用 regex 掃描 `<script>` 或 `' OR 1=1` |
| SQL injection | 只使用參數化查詢 / ORM query builder | 手動跳脫或移除引號 |
| NoSQL injection | 以 schema 驗證型別（字串欄位必須是字串），讓 `{ "$gt": "" }` 物件絕不會進到查詢；啟用 `sanitizeFilter`（Mongoose） | 事後刪除以 `$` 開頭的 key |
| XSS | 依情境進行輸出編碼（框架模板、React 跳脫）；絕不對使用者資料使用 `innerHTML` / `dangerouslySetInnerHTML`；透過 `helmet` 設定 CSP | 從輸入中移除標籤 |

```js
// ✅ 正確：在 route 邊界進行 schema 驗證
const CreateOrderSchema = z.object({
  productId: z.string().regex(/^p\d+$/),
  quantity: z.number().int().min(1).max(100),
});

router.post('/orders', asyncHandler(async (req, res) => {
  const input = CreateOrderSchema.parse(req.body); // 拋出 ZodError → 全域錯誤處理 → 400（見下方）
  res.json({ success: true, data: await OrderService.create(input) });
}));
```

> 全域錯誤處理必須能辨識驗證錯誤。`ZodError` 沒有 `statusCode`，只認得 `AppError` 的處理程式會回應 `500`。請在那裡加入對應：`if (err instanceof z.ZodError)` → `400`，並附上 `err.issues` 中失敗的欄位。

商業規則（庫存、限額、擁有權）在 Service 層檢查，失敗時回應 `422`（見 `logging` skill 第 4 節）。

---

## 2. 資料遮罩與 Log 準則

PII（個人識別資訊）或認證 token 絕不得以明文出現在任何 log 中。
完整的 PII 遮罩規則和實作準則，請見 `logging` skill 第 3 節。

```js
// ✅ 正確：只記錄非敏感的識別資訊
logger.info(`User login attempt: ${username}`);

// ❌ 禁止：洩漏 token 資料
logger.info(`Login: ${username}, token: ${token}`);
```

---

## 3. 機密管理

- **嚴格禁止**：在原始碼中寫死 API 金鑰、外部服務 URL 或機密。
- 一律透過 `dotenv` 從 `.env` 檔載入環境變數。
- 確認 `.env` 已列在 `.gitignore`（檢查是否存在，沒有就立即加入）。
- 提供 `.env.example` 範本，包含各個 key 並將值留空。

```bash
# .env.example（正確的範本）
DB_URI=
JWT_SECRET=
THIRD_PARTY_API_KEY=
```

---

## 4. CORS 安全

- 只允許受信任的前端網域存取。**不要使用萬用來源（`origin: '*'`）**。
- 只允許和公開絕對必要的自訂 header（例如 `X-App-Version`，`architecture` skill 3-C）。明確的 `allowedHeaders` 清單會封鎖任何沒列出的 header；使用 cookie 模式時，要包含 CSRF token header。

```js
// ✅ 正確
app.use(cors({
  origin: process.env.ALLOWED_ORIGIN, // 一個明確的來源；credentials 為 true 時必須如此
  credentials: true, // cookie 模式（architecture 3-B-2 模式 A）且位於不同來源時，例如 app.example.com → api.example.com；header 模式則省略
  allowedHeaders: ['Content-Type', 'Authorization', 'X-CSRF-Token', 'X-App-Version'], // 前端會送出的每個請求 header
  exposedHeaders: ['X-App-Version'], // 前端 JS 可以讀取的回應 header
}));

// ❌ 禁止
app.use(cors()); // 預設允許所有來源
```

---

## 5. HTTP 安全 Header 與流量限制

- 使用 `helmet` middleware 設定標準的 HTTP 安全 header（CSP、HSTS 等）。
- 對敏感、高頻率或耗資源的 route 實作流量限制：

| Route 類型 | 建議限制 |
|:---|:---|
| `/login` / `/register` | 每個 IP 每 15 分鐘 10 次嘗試 |
| 公開 API 搜尋 | 每分鐘 60 個請求 |
| 高頻率 webhook | 依業務量需求設定 |

---

## 6. Session 獨占（單一 Session 保護）

---

### 6-A. 有狀態服務（HAS_DATABASE = true）

限制每個使用者帳號只能有一個有效 session 的系統必須採用：

**後端實作**：
- 登入時產生唯一的 `sessionId`（UUID），以 `userId` 為 key 存入 Redis。新的登入會覆寫它，較舊的 session 因此失效。
- 每個需認證的請求，都要確認傳入 token 的 `sessionId` 和 Redis 紀錄相符。不符時回傳 `401 AUTH_SESSION_KICKED`。

**前端實作**：
- 前端 `apiClient` interceptor 偵測到 `401 AUTH_SESSION_KICKED` 回應時：
  1. 清除用戶端的使用者狀態（如果使用 `architecture` 3-B-2 的備案，也清除 `localStorage` 中的 token）。
  2. 強制重新載入整個頁面，並將使用者導向登入頁。

---

### 6-B. 無狀態 Proxy / BFF（HAS_DATABASE = false）

> 📌 無狀態專案**不要**使用 Redis 儲存 session。單一 session 限制由上游 API 負責：上游讓舊 token 失效時，BFF 轉發它的 `401`，前端則登出（`architecture` skill 第 3-B-3 節）。部署版本檢查（`architecture` 3-C）和 session 無關。

---

## 7. 套件安全

- 安裝套件前，檢查每月下載量和最後更新時間，避免使用已棄用的函式庫。
- 定期執行 `npm audit`（或 `pip-audit`）檢查安全漏洞。
- 正式環境相依套件（`dependencies`）和建置工具（`devDependencies`）要嚴格分開。
- Commit lockfile（`package-lock.json` / `pnpm-lock.yaml` / `poetry.lock`），並在 CI 中用 `npm ci` 安裝。

---

## 8. 伺服器端請求偽造（SSRF）

任何會擷取由輸入衍生的 URL 的程式碼（BFF proxy、爬蟲、webhook、URL 預覽），都可能被用來攻擊內部服務。

- **目的地使用允許清單**：proxy 只轉發到 `.env` 中的上游 base URL；爬蟲只擷取已設定目標清單上的主機。絕不把使用者提供的完整 URL 直接傳給 `fetch` / `axios` / `requests`。
- **封鎖內部網段**（DNS 解析後）：`127.0.0.0/8`、`10.0.0.0/8`、`172.16.0.0/12`、`192.168.0.0/16`、`169.254.0.0/16`（包括雲端 metadata 端點 `169.254.169.254`）、`::1`、`fc00::/7`。
- **停用或重新檢查重新導向**：重新導向可能把允許的主機轉到內部主機。
- **只允許 `http` / `https`**：拒絕 `file:`、`gopher:`、`ftp:` 和其他 scheme。
- 在 AWS 上，要求實例使用 **IMDSv2**，這樣單一偽造的 GET 就無法讀取實例憑證。

```js
// ✅ 正確：上游固定，只有路徑來自請求
const UPSTREAM = new URL(process.env.UPSTREAM_BASE_URL); // 以 "/" 結尾，例如 https://api.example.com/v1/
const target = new URL(req.params.path, UPSTREAM);
// 只檢查相同來源並不夠："/admin" 或 "../admin" 會解析到同一主機上 /v1/ 以外的位置
if (target.origin !== UPSTREAM.origin || !target.pathname.startsWith(UPSTREAM.pathname)) {
  throw new AppError('SYSTEM_UPSTREAM_FORBIDDEN', 400, 'The requested upstream path is not allowed.');
}

// ❌ 禁止：用戶端傳什麼 URL 就擷取什麼
await axios.get(req.query.url);
```

> 💡 為什麼：你的伺服器可以連到外人連不到的內部網路。如果它願意替人抓任何網址，攻擊者就能借它的手讀取內部服務或雲端憑證。
