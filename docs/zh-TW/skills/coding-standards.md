# Coding — 程式碼標準

> 📖 **中文閱讀版，不是規則正本。** 正本：[skills/coding-standards/SKILL.md](../../../skills/coding-standards/SKILL.md)，翻譯自 commit `2ec5e81`。兩者不一致時以英文版為準。
> 標有「💡 為什麼」的段落是閱讀時的補充說明，英文版沒有，也不是規則。

**觸發說明（frontmatter `description`）**：為任何語言套用程式碼慣例、命名規則、錯誤處理模式和品質標準。程式碼範例使用 JavaScript/React；規則（分層、SRP、語意化狀態、命名、錯誤格式）同樣適用於 Python、Go 和其他語言，語法請依 AGENTS.md 的技術棧調整。使用時機：撰寫新函式、重構現有程式碼、新增 API 端點、處理非同步操作、檢查命名一致性，或在加入抑制 lint、型別或覆蓋率檢查的註解之前。

本文件定義通用的程式碼慣例、命名規則和品質標準。

---

## 1. 嚴格的分層架構

```
Request → Controller → Service → [Repository → DB]
```

| 層 | 允許的操作 | 嚴格禁止 |
|:---|:---|:---|
| Controller | 輸入驗證、呼叫 Service、HTTP 回應 | 撰寫商業邏輯、直接查詢資料庫 |
| Service | 商業邏輯、協調多個 Repository | 直接操作 HTTP 的 `req`/`res` 物件 |
| Repository | 封裝資料庫查詢 | 包含商業邏輯判斷 |

---

## 2. 單一職責原則（SRP）

- 函式 / 方法：最多 **50–80 行**。超過就**必須**抽出私有的 helper 函式。不接受以「保持流程完整」為由的例外。
- React 元件：避免深層巢狀（JSX 巢狀超過 3 層時抽出子元件）。
- 每個檔案只處理一個概念（例如一個 Service 處理一個領域）。

---

## 3. 全域錯誤處理

**避免在 controller 中到處散落 `try-catch` 區塊**。透過全域錯誤處理 middleware 處理錯誤：

```js
// ✅ 正確：使用 asyncHandler 包裝
// 📌 使用 AGENTS.md（專案背景）宣告的工具函式目錄，例如 '../lib/errorHandler'
const asyncHandler = require('../lib/errorHandler');

router.get('/users', asyncHandler(async (req, res) => {
  const users = await UserService.getAll();
  res.json({ success: true, data: users });
}));

// 違反商業規則時，拋出語意化的 AppError
// 錯誤碼格式、狀態碼對應和 AppError 類別：`logging` skill 第 4 節
throw new AppError('ORDER_INSUFFICIENT_BALANCE', 422, 'Account balance is below the required order amount.');
```

---

## 4. 語意化狀態宣告（不用數學捷徑）

處理商業狀態時（例如訂單狀態、付款結果或交易類型），**必須明確宣告語意化變數**：

```js
// ❌ 禁止：用數學捷徑推論商業狀態
if (delta > 0) { /* 猜測這是已完成的訂單？ */ }

// ✅ 必須：明確的布林值或字串狀態碼
const isCompleted = order.status === 'COMPLETED';
const isRefunded = order.status === 'REFUNDED';
if (isCompleted) { /* ... */ }
```

**規則**：未來新增狀態（例如 `PARTIALLY_REFUNDED`）時，不應破壞現有的條件邏輯。

> 💡 為什麼：`delta > 0` 今天可能剛好等於「已完成」，但之後加入部分退款或調整金額，意思就變了，而程式不會報錯。

---

## 5. 命名慣例

| 類型 | 格式 | 範例 |
|:---|:---|:---|
| 變數 / 函式 | `camelCase` | `getUserBalance` |
| 類別 / React 元件 | `PascalCase` | `UserService`、`LoginButton` |
| 常數 | `UPPER_SNAKE_CASE` | `MAX_RETRY_COUNT` |
| 檔名（JS services） | `camelCase.js` | `userService.js` |
| 禁止 | 含糊的名稱 | ~~`data`~~、~~`obj`~~、~~`temp`~~ |

---

## 6. 網路請求慣例

- **嚴格禁止**：直接使用全域 `axios` 或原生 `fetch`。

Token 如何傳遞，取決於專案的認證模式（`architecture` skill 3-B-2，記錄在 `AGENTS.md` 第 2 節）：header 模式在 `apiClient` 中注入；cookie 模式絕不在 JavaScript 中接觸 token。

```js
// ✅ 前端：單一 apiClient，包含 401 處理
//    Header 模式：由 client 注入 `Authorization: Bearer <token>`。Cookie 模式：`withCredentials: true`，沒有 token 程式碼。
import apiClient from '../services/apiClient';
const users = await apiClient.get('/api/users');

// ✅ 後端：每個請求各自建立 client，使用者的 token 就絕不會外洩給另一個使用者
//    Header 模式：轉發收到的 header。Cookie 模式：從 HttpOnly cookie 讀取 token。
const client = createClient(getUpstreamToken(req));
const result = await client.post('/upstream/api', payload);

// ❌ 禁止：全域 axios 預設值中帶有前一個使用者的 token
axios.defaults.headers.common['Authorization'] = token; // 危險！
```

---

## 7. 迴圈與集合操作

對陣列執行 `forEach` 或 `map` 之前，**一定要確認目標是有效的陣列**：

```js
// ✅ 正確
if (Array.isArray(orders) && orders.length > 0) {
  orders.forEach(order => fulfill(order));
}
```

---

## 8. 非同步流程規則

- 一律使用 `async/await`。不要把 `.then().catch()` 串接和 `async/await` 語法混用。
- `Promise.all()` 只用於彼此沒有執行相依性的平行操作。有相依性的步驟，使用依序的 `await`。

---

## 9. React / 前端元件規則

### 9-1. Hooks 用法

```js
// ✅ 正確：一定要宣告完整的 dependency array
useEffect(() => {
  fetchUserData(userId);
}, [userId]); // 宣告內部使用的每個 reactive 值

// ❌ 禁止：effect 使用了 reactive 值，dependency array 卻是空的
useEffect(() => {
  fetchUserData(userId); // userId 是 reactive 值，卻沒有列在 deps！
}, []);

// ✅ 正確：自訂 Hook 的名稱必須以 "use" 開頭
function useAuthToken() { ... }

// ❌ 禁止：沒有前綴的自訂 hook
function getAuthToken() { ... } // Linter / React 不會把它當成 Hook
```

### 9-2. 狀態管理邊界

| 狀態類型 | 存放位置 | 範例 |
|:---|:---|:---|
| UI 局部狀態（切換、hover、表單輸入） | 元件中的 `useState` | modal 開 / 關 |
| 兄弟元件之間共用 | 提升到最近的共同父元件 | 選取的分頁 |
| 全域 / 跨頁面 | Context 或外部 store（Redux/Zustand） | 登入的使用者、購物車 |

**規則**：在局部 `useState` 加上 prop drilling 真的變得很痛苦（超過 2 層）之前，不要使用全域狀態。

### 9-3. Props 紀律

```tsx
// ✅ 正確：在檔案開頭用 TypeScript interface 定義 props 型別
// （React 19 會忽略 PropTypes，不要再新增）
interface UserCardProps {
  userId: string;
  onLogout: () => void;
}

function UserCard({ userId, onLogout }: UserCardProps) { /* ... */ }

// ❌ 禁止：把未知的 props 展開到 DOM 元素上
const Button = ({ ...props }) => <button {...props} />; // 會把未知屬性洩漏到 DOM
```

### 9-4. Effect 中的非同步操作

```js
// ✅ 正確：在 effect 內部定義 async 函式，並在 cleanup 時中止
useEffect(() => {
  const controller = new AbortController();
  async function loadUser() {
    try {
      const user = await apiClient.get(`/api/users/${userId}`, { signal: controller.signal });
      setUser(user);
    } catch (err) {
      if (!controller.signal.aborted) setError(err);
    }
  }
  loadUser();
  return () => controller.abort(); // 避免過期的回應覆寫較新的狀態
}, [userId]);

// ❌ 禁止：讓 useEffect 的 callback 本身成為 async
useEffect(async () => { ... }, []); // 會回傳 Promise，破壞 cleanup
```

---

## 10. 抑制檢查的註解

未先詢問，絕不為了讓 lint、型別檢查或覆蓋率通過，而加入關閉檢查的註解。要說明哪個檢查失敗、為什麼應該關閉，然後等待核准：

- TypeScript：`@ts-ignore`、`@ts-expect-error`、`@ts-nocheck`
- Lint：`eslint-disable`（任何形式）、`noqa`、`pylint: disable`
- 型別（Python）：`type: ignore`
- 覆蓋率：`istanbul ignore`、`c8 ignore`、`pragma: no cover`

應該改為修正程式碼或型別。核准抑制時，範圍限制在一行，並在同一則註解中寫明原因（例如 `// eslint-disable-next-line no-console -- CLI entry point`）。測試還有更多需要先詢問的情況：`testing` skill 第 12 節。
