# Testing — 測試執行手冊

> 📖 **中文閱讀版，不是規則正本。** 正本：[skills/testing/SKILL.md](../../../skills/testing/SKILL.md)，翻譯自 commit `3ce6017`。兩者不一致時以英文版為準。
> 標有「💡 為什麼」的段落是閱讀時的補充說明，英文版沒有，也不是規則。

**觸發說明（frontmatter `description`）**：依照 AAA 結構撰寫、執行和除錯測試，並採用適當的 mock、網路隔離和覆蓋率目標。範例使用 Jest + Nock（Node.js），並附上 pytest 對應做法；測試執行工具、mock 函式庫和資料庫設定，請依 AGENTS.md 宣告的技術棧調整（Vitest、pytest、Go testing……）。使用時機：新增需要測試的功能、修正失敗的測試、設定測試環境、選擇要寫哪種測試，或在更改 assertion、跳過測試、調整覆蓋率設定之前。測試在本機通過、只在 CI 失敗時，先使用 `ci-fix` skill。

> 📌 **技術棧說明**：範例使用 **Jest + Nock + Mongoose**（Node.js）。Python 做法不同時會另外註明（pytest、`respx` / `responses`、`pytest-socket`）。請使用 `AGENTS.md` 宣告的測試執行工具。

> ⚖️ **第 12 節（測試誠信）適用於每一個測試任務**：撰寫或更改測試前先讀它，回報前再逐項檢查第 13 節。

---

## 1. 決策樹：選擇測試類型

```
你要測試什麼？
│
├─ API route / HTTP 端點？
│   └─ → 整合測試（supertest + nock）
│
├─ 純函式 / 計算 / 狀態機？
│   └─ → 單元測試（jest）
│
├─ 關鍵使用者流程（登入 → 操作 → 結果）？
│   └─ → E2E 測試（Playwright 或 supertest 串接）
│
└─ 單純轉發的 CRUD proxy？
    └─ → 最少量。只寫 1 個 happy path 整合測試。
         過度測試 proxy 會浪費維護成本。
```

**優先順序**：整合 > 單元 > E2E

---

## 2. 環境設定（只需做一次）

### 2a. 測試環境變數檔

```bash
# 從空白範本開始，絕不複製 .env（裡面有真正的機密）
cp .env.example .env.test
# 在 .env.test 填入測試專用的值：專用的測試資料庫、NODE_ENV=test
```

- 測試資料庫名稱**必須以 `_test` 結尾**（例如 `myapp_test`）。否則下方的設定會拒絕執行。名稱只是包含「test」（`latest`、`contest`）並不夠。
- 每個 Jest worker 都有自己的一份資料庫（`myapp_test_1`、`myapp_test_2`……），因此平行執行的測試檔絕不會刪除彼此的資料。
- 絕不讓 `.env.test` 指向共用、staging 或正式資料庫。

### 2b. Jest 設定（`package.json`）

```json
{
  "scripts": {
    "test": "jest",
    "test:watch": "jest --watch",
    "test:coverage": "jest --coverage"
  },
  "jest": {
    "testEnvironment": "node",
    "setupFiles": ["./tests/loadEnv.js"],
    "setupFilesAfterEnv": ["./tests/setup.js"]
  }
}
```

```js
// tests/loadEnv.js — 載入 .env.test（絕不載入預設的 .env），再給每個 Jest worker 自己的資料庫。
// 在每個測試檔之前執行，早於任何對 app 的 require，因此 app 會連到同一個資料庫。
require('dotenv').config({ path: '.env.test' });

// 在任何測試或 app 程式碼執行前就失敗，這是最安全的時機。HAS_DATABASE = false 時移除此區塊（AGENTS.md 的專案背景）。
// App 必須讀取同一個 DB_URI（不是 .env，也不是其他變數名稱）。
const dbUri = process.env.DB_URI;
if (!dbUri || !/_test(_\d+)?$/.test(new URL(dbUri).pathname)) {
  throw new Error('DB_URI must be set in .env.test and point to a *_test database');
}

const url = new URL(dbUri);
// myapp_test → myapp_test_<worker>。同一個 worker 的檔案會依序執行，所以每個檔案各自刪除資料庫是安全的。
// 只有以 _test 結尾的名稱才加後綴，因此在多個測試檔之間重複執行也不會重複加。
if (/_test$/.test(url.pathname)) url.pathname += `_${process.env.JEST_WORKER_ID}`;
process.env.DB_URI = url.toString();
```

> 多主機 URI（replica set，`mongodb://h1:27017,h2:27017/myapp_test`）不是有效的 URL：這裡和 `setup.js` 的 `new URL()` 會以「Invalid URL」停止。這樣很安全，但訊息沒什麼幫助。測試請使用 `mongodb+srv://` URI，或不用 `new URL()`，改用 regex 讀取和修改路徑中的資料庫名稱。

> 為什麼放在這裡，而不是只放在 `beforeAll`：依 Jest 版本不同，`beforeAll` hook 拋出錯誤後，測試仍可能繼續執行，其中的寫入或 `deleteMany` 就會打到錯誤的資料庫。`setup.js` 保留自己的檢查，作為第二道防線。

> Vitest：用 `process.env.VITEST_POOL_ID` 取代 `JEST_WORKER_ID`。pytest-xdist：`PYTEST_XDIST_WORKER`（`gw0`、`gw1`……）。

> ⚠️ 不要使用 `"setupFiles": ["dotenv/config"]`：它會載入 `.env`，測試就會在開發資料庫上執行。

### 2c. 測試 setup 檔（`tests/setup.js`）

```js
const nock = require('nock');
const mongoose = require('mongoose'); // HAS_DATABASE = false 時移除資料庫區塊（AGENTS.md 的專案背景）

// 封鎖所有真實的對外請求，只允許 localhost。
// 忘記 mock 的測試會立刻失敗，而不是打到真實網站
// （那也會暴露開發者的 IP，見 danger-zone skill 6.2）。
beforeAll(() => {
  nock.disableNetConnect();
  nock.enableNetConnect(/^(localhost|127\.0\.0\.1)(:\d+)?$/); // 有錨定頭尾：localhost.example.com 仍會被封鎖
});

const TEST_DB = /_test(_\d+)?$/; // myapp_test，或 myapp_test_<worker>（第 2b 節）

beforeAll(async () => {
  if (!process.env.DB_URI) return;
  const dbName = new URL(process.env.DB_URI).pathname.slice(1);
  if (process.env.NODE_ENV !== 'test' || !TEST_DB.test(dbName)) {
    throw new Error(`Refusing to run tests against non-test database "${dbName}"`);
  }
  await mongoose.connect(process.env.DB_URI);
});

afterAll(async () => {
  if (mongoose.connection.readyState !== 0) {
    // 對實際連線再檢查一次：beforeAll 拋出錯誤時 afterAll 仍會執行，而且 app
    // 可能在 require 時就已連線（例如缺少 .env.test，或使用 DB_URI 以外的變數）。
    await mongoose.connection.asPromise();
    if (TEST_DB.test(mongoose.connection.name)) {
      await mongoose.connection.dropDatabase();
    }
    await mongoose.disconnect();
  }
  nock.enableNetConnect();
});
```

> **nock 與原生 `fetch`**：nock 14 以上會攔截 Node 內建的 `fetch`；nock 13 和更舊的版本只攔截 `http` / `https`，所以 `disableNetConnect()` 擋不住 `fetch`，真實請求會外洩。程式碼使用 `fetch` 時，必須使用 nock ≥ 14（或用 undici 的 `MockAgent` 來 mock）。

**pytest 對應做法**：安裝 `pytest-socket`，並以 `--disable-socket --allow-hosts=127.0.0.1,localhost` 執行；在 `conftest.py` 載入 `.env.test`，並在任何刪除動作前套用同樣的「資料庫名稱必須以 `_test` 結尾」檢查（使用 pytest-xdist 時再加上每個 worker 的後綴）。

> 💡 為什麼：測試結束時會直接 `dropDatabase()`。只要連錯資料庫一次，資料就整個消失，所以才需要重複檢查名稱。

---

## 3. 執行測試

```bash
npm test                                      # 執行全部測試一次
npm run test:watch                            # watch 模式
npx jest userService.test.js                  # 單一檔案
npx jest --testNamePattern="should return token"
npm run test:coverage                         # 覆蓋率報告
npx jest tests/integration/                   # 只跑整合測試
```

pytest：`pytest`、`pytest path/to/test_file.py`、`pytest -k "returns_token"`、`pytest --cov`。

---

## 4. Arrange-Act-Assert（AAA）結構

所有測試**必須**遵循 AAA，並以空行分隔三個階段。
例外：斷言某個呼叫會 throw 或 reject 時，Act 和 Assert 共用一個語句（`await expect(fn()).rejects...`、`expect(() => fn()).toThrow(...)`），並標上 `// Act + Assert`（第 6 節）。

```js
const jwt = require('jsonwebtoken');

describe('UserService.login', () => {
  it('should return token when credentials are valid', async () => {
    // Arrange（準備）
    const mockUser = { _id: 'u001', username: 'testUser', passwordHash: 'hashed' };
    jest.spyOn(UserModel, 'findOne').mockResolvedValue(mockUser);

    // Act（執行）
    const result = await UserService.login('testUser', 'plainPassword');

    // Assert（驗證）— 檢查 token 的內容，而不只是檢查它存在
    expect(jwt.decode(result.token)).toMatchObject({ sub: 'u001' });
    expect(result.userId).toBe(mockUser._id);
  });
});
```

---

## 5. 整合測試模式（API Routes）

使用 `supertest` 進行 HTTP 層級的測試。Happy path 和錯誤路徑都一定要測。

```js
const request = require('supertest');
const nock = require('nock');
const app = require('../../src/app');

describe('POST /api/orders', () => {
  afterEach(() => {
    nock.cleanAll(); // 每個測試後重設 HTTP mock
  });

  it('should create order and return orderId', async () => {
    // Arrange：mock 上游 API
    nock('https://upstream-api.example.com')
      .post('/orders')
      .reply(200, { orderId: 'ord_123', status: 'PENDING' });

    // Act
    const res = await request(app)
      .post('/api/orders')
      .set('Authorization', 'Bearer valid-token')
      .send({ productId: 'p001', quantity: 2 });

    // Assert
    expect(res.status).toBe(200);
    expect(res.body.data.orderId).toBe('ord_123');
  });

  it('should return 502 when upstream API fails', async () => {
    // Arrange：模擬上游失敗
    nock('https://upstream-api.example.com')
      .post('/orders')
      .reply(500, { error: 'Internal Server Error' });

    // Act
    const res = await request(app)
      .post('/api/orders')
      .set('Authorization', 'Bearer valid-token')
      .send({ productId: 'p001', quantity: 2 });

    // Assert — 上游的 500 對應為 502，並使用標準錯誤格式（`logging` skill 第 4 節）
    expect(res.status).toBe(502);
    expect(res.body).toMatchObject({ success: false, code: 'SYSTEM_UPSTREAM_ERROR' });
  });
});
```

---

## 6. 單元測試模式（Services / 純函式）

在邊界處 mock：mock 相依項目，不要 mock 受測單元本身。

```js
const RefundService = require('../../src/services/refundService');
const OrderModel = require('../../src/models/orderModel');

describe('RefundService.refund', () => {
  afterEach(() => {
    jest.restoreAllMocks(); // 每個測試後一定要還原
  });

  it('should mark order as REFUNDED when order is COMPLETED', async () => {
    // Arrange
    const mockOrder = { _id: 'ord001', status: 'COMPLETED', amount: 100 };
    jest.spyOn(OrderModel, 'findById').mockResolvedValue(mockOrder);
    jest.spyOn(OrderModel, 'findByIdAndUpdate').mockResolvedValue({ ...mockOrder, status: 'REFUNDED', refunded: 100 });

    // Act
    await RefundService.refund('ord001');

    // Assert — 檢查 service 寫入了什麼。它的回傳值來自 mock 本身，
    // 如果斷言回傳值，就算把退款邏輯刪掉也會通過。
    expect(OrderModel.findByIdAndUpdate).toHaveBeenCalledWith(
      'ord001',
      expect.objectContaining({ status: 'REFUNDED', refunded: 100 }),
      { new: true }, // Mongoose 選項：回傳更新後的 document
    );
  });

  it('should throw AppError when order is still PENDING', async () => {
    // Arrange
    jest.spyOn(OrderModel, 'findById').mockResolvedValue({ _id: 'ord002', status: 'PENDING', amount: 100 });

    // Act + Assert
    await expect(RefundService.refund('ord002')).rejects.toMatchObject({ code: 'ORDER_REFUND_NOT_ALLOWED' });
  });

  it('should throw ORDER_REFUND_NOT_ALLOWED when order is already REFUNDED', async () => {
    // Arrange
    jest.spyOn(OrderModel, 'findById').mockResolvedValue({ _id: 'ord003', status: 'REFUNDED', amount: 100 });
    const update = jest.spyOn(OrderModel, 'findByIdAndUpdate').mockResolvedValue(null);

    // Act + Assert
    await expect(RefundService.refund('ord003')).rejects.toMatchObject({ code: 'ORDER_REFUND_NOT_ALLOWED' });
    expect(update).not.toHaveBeenCalled(); // 錯誤路徑不得寫入任何東西
  });
});
```

---

## 7. Mock 原則

| 情境 | 工具 | 規則 |
|:---|:---|:---|
| 外部 HTTP API 呼叫 | `nock`（pytest：`respx` / `responses`） | 在網路層 mock，不在 service 層 mock |
| 受測單元的相依項目（model、client） | `jest.spyOn()` | 優先使用 spyOn 而非 jest.mock()，較容易控制還原 |
| 整個模組 mock | `jest.mock('../../src/models/...')` | 只在 spyOn 不足時使用 |
| 計時器 / 日期 | `jest.useFakeTimers()` | 之後一定要用 `jest.useRealTimers()` 還原 |

**關鍵規則：**
- 測試中會封鎖真實的對外網路（第 2c 節）。絕不為了「讓測試通過」而重新開啟，應該補上缺少的 mock。
- 一定要在 `afterEach` 呼叫 `nock.cleanAll()` 或 `jest.restoreAllMocks()`
- 要模擬**錯誤情境**，不能只測 happy path
- **絕不 mock 受測單元**，包括它自己的方法。
- **整合測試**：只 mock 外部 I/O（第三方 HTTP、時間、隨機值）；app 各層和測試資料庫都使用真的。
- **單元測試**：mock 受測單元的相依項目，並斷言傳給它們的內容（第 6 節）。如果斷言只檢查測試自己的 mock 回傳的值，等於什麼都沒證明。

---

## 8. 除錯失敗的測試

```bash
# 步驟 1：以 verbose 模式執行，查看每個測試的名稱
npx jest --verbose

# 步驟 2：只執行失敗的測試檔
npx jest path/to/failing.test.js

# 步驟 3：測試完成後卡住時，加上 --detectOpenHandles
npx jest --detectOpenHandles
```

```js
// 步驟 4：列出已設定但從未被呼叫的 mock
console.log(nock.pendingMocks());

// 步驟 5：記錄 nock 無法配對的請求（不會送出真實請求）
nock.emitter.on('no match', (req) => console.log('No match:', req.method, req.path));
```

> 🚫 不要用 `nock.recorder.rec()` 或暫時允許網路連線來「看看真正的 API 回傳什麼」，這會從本機送出真實請求。請向使用者索取範例回應，或請對方在伺服器上擷取。

**常見的失敗模式：**

| 症狀 | 可能原因 | 修正方式 |
|:---|:---|:---|
| 測試一直卡住 | 資料庫連線未關閉 | 檢查 `afterAll(mongoose.disconnect)` |
| `Nock: Disallowed net connect` | 請求沒有 mock | 為該主機 / 路徑加上 nock mock |
| `Nock: No match for request` | Mock 的 URL 不符 | 比對 `no match` log 和 nock 路徑 |
| `Refusing to run tests against non-test database` | 缺少 `.env.test` 或資料庫錯誤 | 讓 `.env.test` 的 `DB_URI` 指向 `*_test` 資料庫 |
| 不穩定的測試（有時通過） | 測試之間共用狀態 | 在 `afterEach` 還原 mock（`jest.restoreAllMocks()`、`nock.cleanAll()`、`jest.useRealTimers()`）；清空每個測試會寫入的測試資料庫 collection 和記憶體快取 |
| `Cannot read properties of undefined` | Mock 回傳的結構不正確 | 確認 `.mockResolvedValue(...)` 的回傳結構 |

---

## 9. 測試命名慣例

```js
// describe：受測模組或函式的名稱
describe('RefundService.refund', () => {

  // it："should [預期行為] when [條件]"
  it('should mark order as REFUNDED when order is COMPLETED', async () => { ... });
  it('should refund only the remaining amount when order is PARTIALLY_REFUNDED', async () => { ... });
  it('should throw AppError when order is not found', async () => { ... });
});
```

---

## 10. 覆蓋率要求

| 模組類型 | 要求 |
|:---|:---|
| 金額 / 餘額變動、付款、退款 | **分支和語句覆蓋率 90% 以上** |
| 有邏輯的 API route（驗證、分支、資料庫寫入） | 最低要求：1 個 happy path + 1 個錯誤路徑 |
| 單純轉發的 proxy | 1 個 happy path 整合測試（第 1 節） |
| 工具函式（`lib/`） | 所有關鍵路徑和邊界情況 |
| 前端 UI 元件 | 互動行為（點擊、輸入）；純視覺部分可選擇是否測試 |

```bash
npm run test:coverage
# 開啟：coverage/lcov-report/index.html
```

---

## 11. 測試檔放置規則

```
project/
├── src/
│   ├── services/
│   │   ├── userService.js
│   │   └── userService.test.js      ← 單元測試：和目標檔放一起
│   └── lib/
│       └── encryption.test.js       ← 單元測試：和目標檔放一起
└── tests/
    ├── loadEnv.js
    ├── setup.js
    └── integration/
        ├── auth.test.js              ← 整合測試：集中放置
        └── orders.test.js            ← 整合測試：集中放置
```

- **單元測試**：放在目標檔旁邊（或 `__tests__/` 子資料夾）
- **整合測試**：集中放在 `tests/integration/`
- 測試檔必須使用 `.test.js` 或 `.spec.js` 後綴（pytest：`test_*.py`）
- **CI 規則**：測試失敗會阻擋合併。跳過或弱化測試的規定見第 12 節。

---

## 12. 測試誠信

失敗的測試是證據。先懷疑實作，再懷疑測試設定，最後才懷疑 assertion。

任何讓檢查更容易通過的更改，都要**先詢問**（說明原因並等待核准）：
- 更改預期值，或放寬 assertion（精確值 → `toBeDefined`、減少檢查的欄位）
- `skip` / `only` / `todo`，或刪除測試
- 覆蓋率設定：門檻、include / exclude 清單
- 抑制檢查的註解，包括忽略覆蓋率：`coding-standards` skill 第 10 節
- 在要求的行為之外，只為了讓測試通過而更改產品程式碼

例外：使用者要求更改某個行為時（例如手續費從 0% 改成 5%），可以直接更新描述該行為的 assertion，不必詢問，但要在回報中列出每個更改過的 assertion。

新增測試或讓 assertion 更嚴格，不需要核准。如果某個 assertion 看起來有錯，停下來說明預期值、實際值和原因，不要修改它。

**精確的 assertion**：每個測試至少要有一個 assertion，針對具體的輸出值、狀態變化（例如資料庫的列）或呼叫參數。`toBeDefined`、`toBeTruthy`、`toBeFalsy`、`not.toThrow`、不帶參數檢查的 `toHaveBeenCalled()`，或只檢查狀態碼，都不算數。自我檢查：如果程式碼產生錯誤的值，這個 assertion 會失敗嗎？

**情況分類**：為函式寫測試前，先依以下類別列出它的情況：

- 正常
- 邊界：空值、null、0、上限、剛好等於上限、重複或並行的請求
- 錯誤：無效輸入、上游失敗、逾時、沒有權限

每個類別都要有測試，或寫一行 `N/A: <reason>`（例如 CRUD proxy，第 1 節）。並行情況需要針對測試資料庫的整合測試（例如用 `Promise.all` 對同一張訂單退款兩次，再斷言只有一次成功），因為 mock 無法呈現 race condition。

**目標很多時**（多個函式，或有覆蓋率目標）：先列出函式 / 分支，再逐一勾選。工具有任務清單就放在那裡，否則寫在對話中。

> 💡 為什麼：要讓測試變綠，最快的方法就是把測試改寬鬆，但這樣 bug 還在，只是看不到了。所以放寬檢查需要你核准，加嚴則不用。

---

## 13. 回報之前

- [ ] 測試在本次任務中執行過；摘要行和失敗的測試名稱都從輸出原文引用
- [ ] 覆蓋率數字（有執行覆蓋率時）從報告複製，不是估計的
- [ ] 第 12 節「先詢問」清單中的事項，沒有任何一項未經核准就執行；依例外規定更改的 assertion 都已列出
- [ ] 每個新測試都有精確的 assertion；每個情況類別都有測試，或標示 N/A 並附原因
- [ ] 新測試遵循第 4、7、11 節，並重用現有的 setup / helper，而不是重複建立
- [ ] 任何沒執行或沒涵蓋的部分，都說明為未驗證
- [ ] 如果行為有改變，且專案有 `project-verify` skill，已照它執行並提出證據；測試通過不能取代它（`AGENTS.md` 的「驗證」）
