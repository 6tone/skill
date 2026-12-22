# Web Performance Audit — 前端效能最佳化

> 📖 **中文閱讀版，不是規則正本。** 正本：[skills/web-performance-audit/SKILL.md](../../../skills/web-performance-audit/SKILL.md)，翻譯自 commit `0d08ee1`。兩者不一致時以英文版為準。
> 標有「💡 為什麼」的段落是閱讀時的補充說明，英文版沒有，也不是規則。

**觸發說明（frontmatter `description`）**：使用 Core Web Vitals 指標稽核網頁應用程式效能，並找出可執行的最佳化項目。使用時機：被要求改善頁面載入速度、調查效能退步、稽核 Lighthouse 分數，或最佳化前端（React、Vue、Angular、Svelte）的 bundle 大小。

---

## 1. 觸發條件

- 「Our page is slow」、「improve Lighthouse score」、「optimize bundle size」
- 「LCP is too high」、「CLS issues」、「INP is poor」
- 部署到正式環境之前，或新增重大功能之後

---

## 2. 稽核流程

```
階段 1：測量 → 階段 2：找出問題 → 階段 3：修正 → 階段 4：驗證
```

---

## 3. 階段 1：測量目前狀態

### 在本機執行 Lighthouse

```bash
# 不要全域安裝（那屬於套件管理，是紅區）。
# 如果 lighthouse 不在專案的 devDependencies 中，npx 會下載它：先詢問（danger-zone 第 1 節）。
# 報告寫入作業系統暫存目錄，絕不寫入 repo。
npx lighthouse http://localhost:3000 --output html --output-path "${TMPDIR:-/tmp}/lighthouse-before.html" --view
```

PowerShell：把 `"${TMPDIR:-/tmp}/..."` 換成 `"$env:TEMP\lighthouse-before.html"`。

### 稽核已部署 / 正式環境的 URL

從本機對已部署的網站執行 Lighthouse，等於對正式環境發送請求（`AGENTS.md` Hard Rule 5），也會暴露使用者的 IP（Hard Rule 7）。**不要自行執行。** 改用以下方式：

1. 優先使用 [PageSpeed Insights](https://pagespeed.web.dev/)：使用者貼上 URL，由 Google 的伺服器執行稽核。
2. 或把 `npx lighthouse <url> ...` 指令交給使用者自行執行，並提醒確認是否該開 VPN。

記錄數字後，刪除本機的報告檔。

### 要記錄的關鍵指標

| 指標 | 良好 | 需要改善 | 不佳 |
|:---|:---|:---|:---|
| **LCP**（Largest Contentful Paint，最大內容繪製） | < 2.5s | < 4s | > 4s |
| **INP**（Interaction to Next Paint，互動到下次繪製） | < 200ms | < 500ms | > 500ms |
| **CLS**（Cumulative Layout Shift，累計版面位移） | < 0.1 | < 0.25 | > 0.25 |
| **FCP**（First Contentful Paint，首次內容繪製） | < 1.8s | < 3s | > 3s |
| **TTFB**（Time to First Byte，首位元組時間） | < 800ms | < 1.8s | > 1.8s |
| **TBT**（Total Blocking Time，總阻塞時間） | < 200ms | < 600ms | > 600ms |

> 💡 白話說明：LCP 是主要內容多久出現，INP 是點了之後多久有反應，CLS 是畫面會不會突然跳動。這三項就是 Core Web Vitals。

> ⚠️ **INP 需要真實互動。** 一般的 Lighthouse 只會載入頁面，不會點擊任何東西，因此無法回報 INP。請以 **TBT** 作為實驗室環境的替代指標。要測量 INP 本身，可以使用：PageSpeed Insights / CrUX 的實際使用者資料（流量足夠的已部署網站）、從 app 回報的 `web-vitals` 函式庫（新套件，先詢問），或在 Chrome DevTools 中一邊互動一邊進行 Lighthouse timespan 錄製。

**一定要在做任何更改「之前」記錄基準分數。**

---

## 4. 階段 2：找出問題

### 4a. Bundle 分析（React / Vite / Webpack）

> 📌 **框架說明**：以下 bundle 分析指令以 React（Vite/Webpack/CRA）為主。
> **Vue**：使用 `vite-bundle-visualizer`（和 Vite 相同）或 `webpack-bundle-analyzer`。
> **Angular**：先用 `ng build --stats-json`，再用 `webpack-bundle-analyzer dist/stats.json`。
> **Svelte**：使用 `rollup-plugin-visualizer`。

```bash
# Vite：分析 bundle
npx vite-bundle-visualizer
# 在瀏覽器開啟互動式 treemap

# Webpack：分析 bundle
npx webpack-bundle-analyzer stats.json
# 產生統計資料：webpack --profile --json > stats.json

# 任何會輸出 source map 的 bundler（包括舊的 Create React App build）
npx source-map-explorer 'build/static/js/*.js'
```

> 先執行 build（`npm run build`）屬於 `AGENTS.md` 的紅區指令，執行前要先詢問。

**要找的問題：**
- 單一 chunk > 500KB（應該進行 code split）
- 整包 import `lodash` / `moment` → 使用 `lodash-es` 或 `dayjs`
- Barrel 檔（`index.js` 重新匯出所有內容）阻礙 tree-shaking

### 4b. 網路分析

開啟 DevTools → Network 分頁 → 限速為「Slow 4G」：

| 發現 | 診斷 |
|:---|:---|
| `<head>` 中的 JS 檔阻擋繪製 | 缺少 `async` 或 `defer` 屬性 |
| 字型在 CSS 之後才載入 | 字型缺少 `<link rel="preload">` |
| 未壓縮的大型 JS/CSS | 伺服器沒有啟用 Gzip/Brotli |
| 圖片 > 200KB | 沒有轉換為 WebP，或沒有使用響應式尺寸 |
| 載入時依序呼叫多個 API | 瀑布式請求，考慮平行擷取 |

---

## 5. 階段 3：套用修正

### 修正 LCP（最大內容繪製）

```jsx
// 預先載入主視覺圖片（適用於任何框架）
<link rel="preload" as="image" href="/hero.webp" />

// React：在主視覺圖片上使用 fetchpriority
// Vue/Svelte：使用相同的 HTML 屬性
<img src="/hero.webp" fetchpriority="high" alt="Hero" />

// 轉換為 WebP
// 使用：sharp、imagemin 或 build 時的外掛
```

### 修正 TBT / INP（JavaScript 阻塞）

```jsx
// 對較重的 route 進行 code split（React lazy + Suspense）
// Vue 對應做法：defineAsyncComponent(() => import('./HeavyPage.vue'))
// Angular 對應做法：在 route 設定中使用 loadComponent
const HeavyPage = React.lazy(() => import('./pages/HeavyPage'));

// 延後載入非關鍵腳本
<script src="analytics.js" defer></script>

// 減少主執行緒工作：把計算移到 Web Worker
const worker = new Worker('./heavy-compute.js');
```

### 修正 CLS（版面位移）

```html
<!-- 一定要設定圖片原始的 width + height：瀏覽器會據此算出長寬比並預留空間 -->
<img src="/hero.webp" width="1600" height="900" alt="Hero" />
```

```css
/* 讓圖片保持響應式，同時不失去預留的比例 */
img {
  max-width: 100%;
  height: auto;
}

/* 為動態內容（廣告、嵌入內容）預留空間 */
.ad-container {
  min-height: 250px;
}
```

### 修正 TTFB（伺服器回應時間）

```js
// 後端：為讀取頻繁、且和特定使用者無關的 API 加入回應快取
const TTL_MS = 60_000;
let productsCache = { products: null, expiresAt: 0 };

router.get('/api/products', asyncHandler(async (req, res) => {
  if (Date.now() < productsCache.expiresAt) return res.json(productsCache.products);
  const products = await ProductService.getAll();
  productsCache = { products, expiresAt: Date.now() + TTL_MS };
  res.json(products);
}));
```

### 修正 Bundle 大小

```js
// 用 dayjs（2KB）取代 moment.js（72KB）
// 之前：
const moment = require('moment');
moment().format('YYYY-MM-DD');

// 之後：
const dayjs = require('dayjs');
dayjs().format('YYYY-MM-DD');

// 用原生寫法或 lodash-es 取代 lodash
// 之前：
const _ = require('lodash');

// 之後（可 tree-shake）：
import { debounce } from 'lodash-es';
```

---

## 6. 階段 4：驗證改善

```bash
# 修正後重新執行 Lighthouse（設定和基準相同）
npx lighthouse http://localhost:3000 --output html --output-path "${TMPDIR:-/tmp}/lighthouse-after.html" --view

# 比較前後分數
# 記錄差異，供 PR 說明使用
```

PowerShell：輸出路徑使用 `"$env:TEMP\lighthouse-after.html"`。

INP 的修正在 Lighthouse 中只會反映為 TBT 下降；INP 本身要用實際使用者資料或 timespan 錄製來確認（第 3 節）。

**最低可接受的改善**：任何原本「不佳」的指標，至少要達到「需要改善」。絕不發布會讓效能退步的版本。

---

## 7. 輸出格式

以下列格式回報發現：

### Core Web Vitals 摘要
| 指標 | 之前 | 之後 | 狀態 |
|:---|:---|:---|:---|
| LCP | 4.2s | 2.1s | ✅ 良好 |
| ... | | | |

### 發現的主要問題
1. **[HIGH]** 主視覺圖片沒有預先載入，使 LCP 增加約 800ms
2. **[MEDIUM]** Bundle 中有 `moment.js`，多出 72KB 不必要的大小
3. **[LOW]** 圖片缺少 `aspect-ratio`，在慢速連線下造成 CLS

### 已套用的修正
- 每項修正的程式碼片段或設定變更

---

## 8. 反模式

| ❌ 不要 | ✅ 應該 |
|:---|:---|
| 沒建立基準就進行稽核 | 任何更改前先記錄分數 |
| 進行最佳化卻不測量影響 | 每次重大修正後重新執行 Lighthouse |
| 對首屏圖片使用 `loading="lazy"` | `lazy` 只用於首屏以下的圖片 |
| 為了一個函式 import 整個 `lodash` | Import 個別函式，或使用 `lodash-es` |
| 在 JSX 中內嵌大型 SVG | 以外部檔案匯入，並由瀏覽器快取 |
