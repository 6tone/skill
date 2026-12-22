# Logging — 結構化 Log 與錯誤碼標準

> 📖 **中文閱讀版，不是規則正本。** 正本：[skills/logging/SKILL.md](../../../skills/logging/SKILL.md)，翻譯自 commit `0d08ee1`。兩者不一致時以英文版為準。
> 標有「💡 為什麼」的段落是閱讀時的補充說明，英文版沒有，也不是規則。

**觸發說明（frontmatter `description`）**：套用結構化 log 慣例、log 等級策略、PII 遮罩規則和錯誤碼設計。使用時機：新增 log 語句、設計錯誤回應、設定 log 函式庫（Winston/Pino），或檢查 log 輸出是否洩漏敏感資料。

本文件定義所有專案通用的 log 慣例和錯誤碼設計。

---

## 1. Log 等級策略

每個語句都要使用正確的 log 等級。錯誤的等級會污染監控儀表板，並掩蓋真正的事故。

| 等級 | 使用時機 | 範例 |
|:---|:---|:---|
| `error` | 無法復原的失敗；需要人員處理 | 資料庫連線中斷、未捕捉的例外、付款失敗 |
| `warn` | 可復原但非預期；追蹤是否有規律 | 觸發流量限制、使用已棄用的 API、重試後成功 |
| `info` | 正常的運作里程碑 | 伺服器啟動、使用者登入、工作完成 |
| `debug` | 開發者診斷；**正式環境中停用** | 函式進入 / 離開、中間值 |
| `verbose` / `trace` | 深度追蹤；**絕不用於正式環境** | 完整的請求 / 回應 body、SQL 查詢 |

```js
// ✅ 正確的等級用法
logger.info(`Server started on port ${PORT}`);
logger.warn(`Rate limit reached for IP: ${ip} — throttling`);
logger.error(`Failed to connect to DB: ${err.message}`, { stack: err.stack });

// ❌ 禁止：在正式環境程式碼中使用 console.log
console.log('user data:', user); // 會繞過 log 等級過濾和遮罩
```

> 📌 **規則**：正式環境原始碼中**嚴格禁止** `console.log` / `console.error`。只能使用專案設定好的 logger 實例。

---

## 2. 結構化 Log 格式（JSON）

正式環境中，所有 log **必須**是結構化 JSON。機器無法解析純文字 log。

> 本 skill 的範例使用 Winston 的參數順序 `logger.info(message, meta)`。Pino 的順序相反，見第 5 節。

### 必要欄位

```json
{
  "level": "info",
  "timestamp": "2026-06-15T08:30:00.000Z",
  "service": "my-service",
  "requestId": "uuid-v4",
  "message": "User login successful",
  "userId": "u_12345"
}
```

| 欄位 | 必要 | 說明 |
|:---|:---:|:---|
| `level` | ✅ | Log 嚴重程度 |
| `timestamp` | ✅ | ISO 8601 UTC 格式 |
| `service` | ✅ | AGENTS.md（專案背景）宣告的專案 / 服務名稱 |
| `requestId` | ✅ | 每個請求的唯一 ID，用於關聯 log |
| `message` | ✅ | 人類可讀的說明 |
| `userId` | 適用時 | 非敏感的使用者識別碼（ID，不是 email） |
| `stack` | 僅錯誤 | `error` 等級 log 的 stack trace |

### 附加 requestId

```js
// 在 Express middleware 中：於請求進入點產生 requestId
const { randomUUID } = require('node:crypto'); // 內建，不需額外套件

app.use((req, res, next) => {
  req.requestId = randomUUID();
  res.setHeader('X-Request-Id', req.requestId);
  next();
});

// 在 service 層：透過 context 傳遞 requestId，不使用全域狀態
logger.info('Processing order', { requestId: ctx.requestId, orderId });
```

> 💡 為什麼：很多使用者的請求會同時寫進同一份 log。有了 `requestId`，才能只篩出某一次請求從頭到尾發生的事。

---

## 3. PII 遮罩規則（完整版）

**任何情況下，都絕不以明文記錄以下欄位：**

| 資料類型 | 遮罩規則 | ✅ 正確輸出 |
|:---|:---|:---|
| 密碼 / 機密 | 絕不記錄，沒有例外。 | *（完全省略）* |
| JWT / session token | 記錄前 8 個字元 + `...` | `eyJhbGci...` |
| 完整信用卡號 | 只保留最後 4 碼，其餘遮罩 | `****-****-****-1234` |
| 身分證號 | 遮罩中間數字 | `A12****89` |
| Email 地址 | 遮罩 @ 前的部分 | `j***@example.com` |
| 電話號碼 | 遮罩中間數字 | `09**-***-678` |
| IP 位址 | 後端完整記錄；對用戶端公開的 log 要遮罩 | `192.168.x.x` |

```js
// ✅ 正確的遮罩工具函式
function maskToken(token) {
  if (!token || token.length < 8) return '[REDACTED]';
  return `${token.slice(0, 8)}...`;
}

function maskEmail(email) {
  const at = typeof email === 'string' ? email.lastIndexOf('@') : -1;
  if (at < 1) return '[REDACTED]'; // 空值、不是字串、沒有 "@" 或前面沒有內容：寫 log 時絕不拋出錯誤
  return `${email[0]}***${email.slice(at)}`;
}

// ✅ 正確：只記錄非敏感的識別資訊
logger.info('Login attempt', { username, ip });

// ❌ 禁止：以下任何一種
logger.info('Login', { username, password });         // 明文密碼
logger.info('Auth', { token });                       // 完整 token
logger.debug('User record', { user });                // 可能包含 PII 欄位
```

---

## 4. 錯誤碼設計

所有 API 錯誤回應必須使用**一致的錯誤格式**，並帶有專案範圍的錯誤碼：

### 回應格式

```json
{
  "success": false,
  "code": "AUTH_TOKEN_EXPIRED",
  "message": "Your session has expired. Please log in again.",
  "requestId": "uuid-v4"
}
```

### 錯誤碼命名慣例

```
[DOMAIN]_[NOUN]_[CONDITION]
（[領域]_[名詞]_[狀況]）
```

| 領域 | 錯誤碼範例 |
|:---|:---|
| `AUTH` | `AUTH_TOKEN_EXPIRED`、`AUTH_INVALID_CREDENTIALS`、`AUTH_SESSION_KICKED` |
| `ORDER` | `ORDER_INSUFFICIENT_BALANCE`、`ORDER_ITEM_OUT_OF_STOCK`、`ORDER_DUPLICATE` |
| `USER` | `USER_NOT_FOUND`、`USER_ALREADY_EXISTS` |
| `SYSTEM` | `SYSTEM_DB_UNAVAILABLE`、`SYSTEM_UPSTREAM_TIMEOUT`、`SYSTEM_UPSTREAM_ERROR`、`SYSTEM_UPSTREAM_FORBIDDEN`、`SYSTEM_CLIENT_OUTDATED` |

### HTTP 狀態碼對應

| HTTP 狀態碼 | 使用時機 |
|:---:|:---|
| `200` | 成功 |
| `400` | 用戶端輸入驗證失敗 |
| `401` | 需要認證 / token 無效 |
| `403` | 已認證但沒有權限 |
| `404` | 找不到資源 |
| `409` | 衝突（例如重複的訂單） |
| `422` | 違反商業規則（輸入有效，但被邏輯拒絕） |
| `429` | 超過流量限制 |
| `500` | 非預期的伺服器錯誤（絕不向用戶端公開內部 stack） |
| `502` | 上游 API / 第三方服務失敗 |
| `503` | 服務暫時無法使用 |

```js
// ✅ 正確：AppError 類別，包含錯誤碼和狀態碼
class AppError extends Error {
  constructor(code, statusCode, message) {
    super(message);
    this.code = code;
    this.statusCode = statusCode;
  }
}

throw new AppError('ORDER_INSUFFICIENT_BALANCE', 422, 'Account balance is below the required order amount.');
```

> 💡 為什麼：`400` 是「你填錯了」（數量填 -1），`422` 是「填對了，但現在不允許」（庫存不足）。前端可以據此決定要標示欄位錯誤，還是顯示業務提示。

---

## 5. Logger 設定（Winston / Pino）

### Winston（Node.js）

```js
// lib/logger.js
const winston = require('winston');

const logger = winston.createLogger({
  level: process.env.LOG_LEVEL || 'info',
  defaultMeta: { service: process.env.SERVICE_NAME || 'my-service' },
  transports: [
    new winston.transports.Console({
      format: process.env.NODE_ENV === 'production'
        ? winston.format.combine(
            winston.format.timestamp(),
            winston.format.json()
          )
        : winston.format.combine(
            winston.format.colorize(),
            winston.format.simple()
          )
    })
  ],
});

module.exports = logger;
```

### Pino（效能較高的替代方案）

```js
// lib/logger.js
const pino = require('pino');

const logger = pino({
  level: process.env.LOG_LEVEL || 'info',
  base: { service: 'my-service' },
  timestamp: pino.stdTimeFunctions.isoTime,
  redact: {
    // 只涵蓋最上層和往下一層。路徑不會遞迴：更深的欄位要明確列出。
    paths: [
      // 只列絕不記錄的欄位。不含 email、電話或卡號：那些會以遮罩形式記錄（第 3 節）。
      'password', 'token', 'secret', 'apiKey',
      '*.password', '*.token', '*.secret', '*.apiKey',
      'req.headers.authorization', 'req.headers.cookie', 'res.headers["set-cookie"]',
    ],
    censor: '[REDACTED]',
  },
});

module.exports = logger;

// Pino 的物件在前，訊息在後：
logger.info({ requestId: ctx.requestId, orderId }, 'Processing order');
```

> 📌 **使用 Pino 的 `redact` 選項**作為安全網，攔截手動遮罩時漏掉的欄位。

> ⚠️ **參數順序**：本 skill 其他地方的範例使用 Winston 的 `logger.info(message, meta)`。使用 Pino 時要寫成 `logger.info(meta, message)`，否則欄位不會以欄位形式記錄，`redact` 也永遠看不到它們。

---

## 6. 反模式

| ❌ 不要 | ✅ 應該 |
|:---|:---|
| 在正式環境使用 `console.log(user)` | 使用 logger，並採用適當的等級和遮罩 |
| 在任何等級記錄完整 JWT 或密碼 | 遮罩或完全省略 |
| 對 404 使用 `logger.error` | 404 屬於 `warn` 或 `info`，不是伺服器錯誤 |
| 在迴圈中記錄 log 卻不抽樣 | 加入計數器；只記錄第一次，或彙總後記錄 |
| 每個 route 的錯誤格式都不同 | 使用全域錯誤處理和一致的格式 |
| 在 API 回應中公開 `err.stack` | 在內部記錄 stack；只回傳 `code` + `message` 給用戶端 |
