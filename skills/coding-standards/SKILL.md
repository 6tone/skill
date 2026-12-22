---
name: coding-standards
description: Apply coding conventions, naming rules, error handling patterns, and quality standards for any language. Code examples are in JavaScript/React; the rules (layering, SRP, semantic states, naming, error envelopes) apply equally to Python, Go and others — adapt syntax to the stack in AGENTS.md. Use when writing new functions, refactoring existing code, adding API endpoints, handling async operations, reviewing naming consistency, or before adding a comment that suppresses a lint, type or coverage check.
---

# Coding — Coding Standards

This document defines the universal coding conventions, naming rules, and quality standards.

---

## 1. Strict Layered Architecture

```
Request → Controller → Service → [Repository → DB]
```

| Layer | Allowed Operations | Strict Prohibitions |
|:---|:---|:---|
| Controller | Input validation, Service invocation, HTTP responses | Writing business logic, directly querying the DB |
| Service | Business logic, coordinating multiple Repositories | Direct interaction with HTTP `req`/`res` objects |
| Repository | Database query encapsulation | Containing business logic checks |

---

## 2. Single Responsibility Principle (SRP)

- Functions/Methods: Maximum **50–80 lines**. If it exceeds this, you **must** extract private helper functions. No exceptions are allowed for "keeping the flow together."
- React Components: Avoid deep nesting (extract sub-components if JSX nesting exceeds 3 levels).
- Each file must handle a single concept (e.g., one Service handles one domain).

---

## 3. Global Error Handling

**Avoid scattered `try-catch` blocks** in controllers. Route errors through a global error handler middleware:

```js
// ✅ Correct: Use an asyncHandler wrapper
// 📌 Use the util directory declared in AGENTS.md (Project Context), e.g. '../lib/errorHandler'
const asyncHandler = require('../lib/errorHandler');

router.get('/users', asyncHandler(async (req, res) => {
  const users = await UserService.getAll();
  res.json({ success: true, data: users });
}));

// Throw a semantic AppError when business rules are violated
// Code format, status mapping and AppError class: the `logging` skill, Section 4
throw new AppError('ORDER_INSUFFICIENT_BALANCE', 422, 'Account balance is below the required order amount.');
```

---

## 4. Semantic State Declaration (No Mathematical Shortcuts)

When dealing with business states (such as order status, payment results, or transaction types), **you must explicitly declare semantic variables**:

```js
// ❌ Prohibited: Using mathematical shortcuts to infer business status
if (delta > 0) { /* Guessing it is a completed order? */ }

// ✅ Required: Explicit boolean flags or string status codes
const isCompleted = order.status === 'COMPLETED';
const isRefunded = order.status === 'REFUNDED';
if (isCompleted) { /* ... */ }
```

**Rule**: Future state additions (e.g., `PARTIALLY_REFUNDED`) should not break existing conditional logic.

---

## 5. Naming Conventions

| Type | Format | Example |
|:---|:---|:---|
| Variables / Functions | `camelCase` | `getUserBalance` |
| Classes / React Components | `PascalCase` | `UserService`, `LoginButton` |
| Constants | `UPPER_SNAKE_CASE` | `MAX_RETRY_COUNT` |
| File Names (JS services) | `camelCase.js` | `userService.js` |
| Prohibited | Vague names | ~~`data`~~, ~~`obj`~~, ~~`temp`~~ |

---

## 6. Network Request Conventions

- **Strictly Prohibited**: Using global `axios` or raw `fetch` directly.

How the token travels depends on the project's auth mode (`architecture` skill 3-B-2, recorded in `AGENTS.md` Section 2): header mode injects it in `apiClient`; cookie mode never touches it in JavaScript.

```js
// ✅ Frontend: one apiClient with 401 handling
//    Header mode: the client injects `Authorization: Bearer <token>`. Cookie mode: `withCredentials: true`, no token code.
import apiClient from '../services/apiClient';
const users = await apiClient.get('/api/users');

// ✅ Backend: a per-request factory, so one user's token never leaks to another
//    Header mode: forward the incoming header. Cookie mode: read the token from the HttpOnly cookie.
const client = createClient(getUpstreamToken(req));
const result = await client.post('/upstream/api', payload);

// ❌ Prohibited: Global axios defaults containing previous user tokens
axios.defaults.headers.common['Authorization'] = token; // Dangerous!
```

---

## 7. Loops & Collection Operations

Before executing `forEach` or `map` on arrays, **always verify that the target is a valid array**:

```js
// ✅ Correct
if (Array.isArray(orders) && orders.length > 0) {
  orders.forEach(order => fulfill(order));
}
```

---

## 8. Asynchronous Flow Rules

- Use `async/await` exclusively. Do not mix `.then().catch()` chains with `async/await` syntax.
- Use `Promise.all()` only for parallel operations that have no execution dependencies. Use sequential `await` statements for dependent steps.

---

## 9. React / Frontend Component Rules

### 9-1. Hooks Usage

```js
// ✅ Correct: Always declare full dependency array
useEffect(() => {
  fetchUserData(userId);
}, [userId]); // Declare every reactive value used inside

// ❌ Prohibited: Empty dependency array when the effect uses reactive values
useEffect(() => {
  fetchUserData(userId); // userId is reactive but missing from deps!
}, []);

// ✅ Correct: Custom Hook naming must start with "use"
function useAuthToken() { ... }

// ❌ Prohibited: Non-prefixed custom hooks
function getAuthToken() { ... } // Not recognized as a Hook by linters/React
```

### 9-2. State Management Boundary

| State Type | Where to Store | Example |
|:---|:---|:---|
| UI-local (toggle, hover, form input) | `useState` in component | modal open/close |
| Shared across sibling components | Lift to nearest common parent | selected tab |
| Global / cross-page | Context or external store (Redux/Zustand) | auth user, cart |

**Rule**: Do not reach for global state until local `useState` + prop drilling becomes genuinely painful (more than 2 levels deep).

### 9-3. Props Discipline

```tsx
// ✅ Correct: Type props with a TypeScript interface at the top of the file
// (PropTypes are ignored by React 19 — do not add new ones)
interface UserCardProps {
  userId: string;
  onLogout: () => void;
}

function UserCard({ userId, onLogout }: UserCardProps) { /* ... */ }

// ❌ Prohibited: Spreading unknown props onto DOM elements
const Button = ({ ...props }) => <button {...props} />; // Leaks unknown attributes to DOM
```

### 9-4. Async in Effects

```js
// ✅ Correct: async function inside the effect, aborted on cleanup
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
  return () => controller.abort(); // Prevents a stale response overwriting newer state
}, [userId]);

// ❌ Prohibited: Making the useEffect callback itself async
useEffect(async () => { ... }, []); // Returns a Promise, breaks cleanup
```

---

## 10. Suppression Comments

Never add a comment that silences a check to make lint, typecheck or coverage pass without asking first — say which check fails and why it should be silenced, then wait for approval:

- TypeScript: `@ts-ignore`, `@ts-expect-error`, `@ts-nocheck`
- Lint: `eslint-disable` (any form), `noqa`, `pylint: disable`
- Types (Python): `type: ignore`
- Coverage: `istanbul ignore`, `c8 ignore`, `pragma: no cover`

Fix the code or the type instead. When a suppression is approved, scope it to one line and give the reason in the same comment (e.g. `// eslint-disable-next-line no-console -- CLI entry point`). Tests have more ask-first cases: the `testing` skill, Section 12.

