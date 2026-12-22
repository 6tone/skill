---
name: testing
description: Write, run, and debug tests following AAA structure with proper mocking, network isolation and coverage targets. Examples use Jest + Nock (Node.js) with pytest equivalents; adapt the runner, mock library and DB setup to the stack declared in AGENTS.md (Vitest, pytest, Go testing, ...). Use when adding features that need tests, fixing failing tests, setting up the test environment, choosing which test type to write, or before changing an assertion, skipping a test or touching coverage settings. A test that passes locally but fails only in CI: use the `ci-fix` skill first.
---

# Testing — Testing Execution Handbook

> 📌 **Stack Note**: Examples use **Jest + Nock + Mongoose** (Node.js). Python equivalents are noted where they differ (pytest, `respx` / `responses`, `pytest-socket`). Use the test runner declared in `AGENTS.md`.

> ⚖️ **Section 12 (Test Integrity) applies to every test task** — read it before writing or changing a test, and go through Section 13 before reporting.

---

## 1. Decision Tree: Choosing Your Test Type

```
What are you testing?
│
├─ An API route / HTTP endpoint?
│   └─ → Integration Test (supertest + nock)
│
├─ A pure function / computation / state machine?
│   └─ → Unit Test (jest)
│
├─ A critical user flow (login → action → result)?
│   └─ → E2E Test (Playwright or supertest chain)
│
└─ A simple CRUD proxy pass-through?
    └─ → Minimal. Write 1 happy-path integration test only.
         Over-testing proxies wastes maintenance budget.
```

**Priority order**: Integration > Unit > E2E

---

## 2. Environment Setup (Run Once)

### 2a. Test env file

```bash
# Start from the blank template — NEVER copy .env (it holds real secrets)
cp .env.example .env.test
# Fill .env.test with test-only values: a dedicated test DB, NODE_ENV=test
```

- The test DB name **must end with `_test`** (e.g. `myapp_test`). The setup below refuses to run otherwise — a name that merely contains "test" (`latest`, `contest`) is not enough.
- Each Jest worker gets its own copy (`myapp_test_1`, `myapp_test_2`, …), so test files running in parallel never drop each other's data.
- Never point `.env.test` at a shared, staging or production database.

### 2b. Jest config (`package.json`)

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
// tests/loadEnv.js — load .env.test (never the default .env), then give each Jest worker its own DB.
// Runs before every test file, ahead of any require of the app, so the app connects to the same DB.
require('dotenv').config({ path: '.env.test' });

// Fail before any test or app code runs — the safest point. Remove this block if HAS_DATABASE = false (AGENTS.md, Project Context).
// The app must read this same DB_URI (not .env, not another variable name).
const dbUri = process.env.DB_URI;
if (!dbUri || !/_test(_\d+)?$/.test(new URL(dbUri).pathname)) {
  throw new Error('DB_URI must be set in .env.test and point to a *_test database');
}

const url = new URL(dbUri);
// myapp_test → myapp_test_<worker>. Files in one worker run one after another, so dropping per file is safe.
// Only a name ending in _test is suffixed, which also keeps this idempotent across test files.
if (/_test$/.test(url.pathname)) url.pathname += `_${process.env.JEST_WORKER_ID}`;
process.env.DB_URI = url.toString();
```

> Multi-host URIs (a replica set, `mongodb://h1:27017,h2:27017/myapp_test`) are not valid URLs: `new URL()` here and in `setup.js` stops with "Invalid URL" — safe, but unhelpful. Use a `mongodb+srv://` URI for tests, or read and change the database name with a regex on the path instead of `new URL()`.

> Why here and not only in `beforeAll`: depending on the Jest version, tests may still run after a `beforeAll` hook throws, and a write or `deleteMany` in them would hit the wrong database. `setup.js` keeps its own checks as a second line of defence.

> Vitest: use `process.env.VITEST_POOL_ID` instead of `JEST_WORKER_ID`. pytest-xdist: `PYTEST_XDIST_WORKER` (`gw0`, `gw1`, …).

> ⚠️ Do not use `"setupFiles": ["dotenv/config"]`: it loads `.env`, so tests would run against the development database.

### 2c. Test setup file (`tests/setup.js`)

```js
const nock = require('nock');
const mongoose = require('mongoose'); // Remove the DB block if HAS_DATABASE = false (AGENTS.md, Project Context)

// Block every real outbound request; only localhost is allowed.
// A test that forgets a mock fails fast instead of hitting a real site
// (which would also expose the developer's IP — see the danger-zone skill, 6.2).
beforeAll(() => {
  nock.disableNetConnect();
  nock.enableNetConnect(/^(localhost|127\.0\.0\.1)(:\d+)?$/); // anchored: localhost.example.com stays blocked
});

const TEST_DB = /_test(_\d+)?$/; // myapp_test, or myapp_test_<worker> (Section 2b)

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
    // Check again on the live connection: afterAll still runs when beforeAll threw, and the app
    // may have connected on require (e.g. .env.test missing, or another variable than DB_URI).
    await mongoose.connection.asPromise();
    if (TEST_DB.test(mongoose.connection.name)) {
      await mongoose.connection.dropDatabase();
    }
    await mongoose.disconnect();
  }
  nock.enableNetConnect();
});
```

> **nock and native `fetch`**: nock 14+ intercepts Node's built-in `fetch`; nock 13 and older only intercept `http` / `https`, so `disableNetConnect()` does not stop `fetch` and real requests leak out. If the code uses `fetch`, require nock ≥ 14 (or mock with undici's `MockAgent`).

**pytest equivalent**: install `pytest-socket` and run with `--disable-socket --allow-hosts=127.0.0.1,localhost`; load `.env.test` in `conftest.py` and apply the same "DB name must end with `_test`" guard (plus the per-worker suffix under pytest-xdist) before any drop.

---

## 3. Running Tests

```bash
npm test                                      # all tests once
npm run test:watch                            # watch mode
npx jest userService.test.js                  # single file
npx jest --testNamePattern="should return token"
npm run test:coverage                         # coverage report
npx jest tests/integration/                   # integration tests only
```

pytest: `pytest`, `pytest path/to/test_file.py`, `pytest -k "returns_token"`, `pytest --cov`.

---

## 4. Arrange-Act-Assert (AAA) Structure

All tests **must** follow AAA with blank lines separating the three phases.
Exception: when asserting that a call throws or rejects, Act and Assert share one statement (`await expect(fn()).rejects...`, `expect(() => fn()).toThrow(...)`) — mark it `// Act + Assert` (Section 6).

```js
const jwt = require('jsonwebtoken');

describe('UserService.login', () => {
  it('should return token when credentials are valid', async () => {
    // Arrange
    const mockUser = { _id: 'u001', username: 'testUser', passwordHash: 'hashed' };
    jest.spyOn(UserModel, 'findOne').mockResolvedValue(mockUser);

    // Act
    const result = await UserService.login('testUser', 'plainPassword');

    // Assert — check what the token says, not just that one exists
    expect(jwt.decode(result.token)).toMatchObject({ sub: 'u001' });
    expect(result.userId).toBe(mockUser._id);
  });
});
```

---

## 5. Integration Test Pattern (API Routes)

Use `supertest` for HTTP-level testing. Always test both happy path and error path.

```js
const request = require('supertest');
const nock = require('nock');
const app = require('../../src/app');

describe('POST /api/orders', () => {
  afterEach(() => {
    nock.cleanAll(); // Reset HTTP mocks after each test
  });

  it('should create order and return orderId', async () => {
    // Arrange: Mock upstream API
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
    // Arrange: Simulate upstream failure
    nock('https://upstream-api.example.com')
      .post('/orders')
      .reply(500, { error: 'Internal Server Error' });

    // Act
    const res = await request(app)
      .post('/api/orders')
      .set('Authorization', 'Bearer valid-token')
      .send({ productId: 'p001', quantity: 2 });

    // Assert — upstream 500 maps to 502 with the standard error envelope (`logging` skill, Section 4)
    expect(res.status).toBe(502);
    expect(res.body).toMatchObject({ success: false, code: 'SYSTEM_UPSTREAM_ERROR' });
  });
});
```

---

## 6. Unit Test Pattern (Services / Pure Functions)

Mock at the boundary — mock the dependency, not the unit under test.

```js
const RefundService = require('../../src/services/refundService');
const OrderModel = require('../../src/models/orderModel');

describe('RefundService.refund', () => {
  afterEach(() => {
    jest.restoreAllMocks(); // Always restore after each test
  });

  it('should mark order as REFUNDED when order is COMPLETED', async () => {
    // Arrange
    const mockOrder = { _id: 'ord001', status: 'COMPLETED', amount: 100 };
    jest.spyOn(OrderModel, 'findById').mockResolvedValue(mockOrder);
    jest.spyOn(OrderModel, 'findByIdAndUpdate').mockResolvedValue({ ...mockOrder, status: 'REFUNDED', refunded: 100 });

    // Act
    await RefundService.refund('ord001');

    // Assert — check what the service wrote. Its return value is the mock's own,
    // so asserting on it would pass even if the refund logic were deleted.
    expect(OrderModel.findByIdAndUpdate).toHaveBeenCalledWith(
      'ord001',
      expect.objectContaining({ status: 'REFUNDED', refunded: 100 }),
      { new: true }, // Mongoose option: return the updated document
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
    expect(update).not.toHaveBeenCalled(); // an error path must not write anything
  });
});
```

---

## 7. Mocking Principles

| Scenario | Tool | Rule |
|:---|:---|:---|
| External HTTP API calls | `nock` (pytest: `respx` / `responses`) | Mock at network level, not at the service layer |
| Dependencies of the unit (models, clients) | `jest.spyOn()` | Prefer spyOn over jest.mock() for better restore control |
| Full module mock | `jest.mock('../../src/models/...')` | Only when spyOn is insufficient |
| Timers / Date | `jest.useFakeTimers()` | Always restore with `jest.useRealTimers()` after |

**Critical rules:**
- Real outbound network is blocked in tests (Section 2c). Never re-enable it to "make a test pass" — add the missing mock.
- Always call `nock.cleanAll()` or `jest.restoreAllMocks()` in `afterEach`
- Simulate **error scenarios**, not just the happy path
- **Never mock the unit under test**, including its own methods.
- **Integration tests**: mock only external I/O (third-party HTTP, time, randomness); app layers and the test DB stay real.
- **Unit tests**: mock the unit's dependencies and assert on what was sent to them (Section 6). An assertion that only checks a value the test's own mock returned proves nothing.

---

## 8. Debugging Failing Tests

```bash
# Step 1: Run in verbose mode to see each test's name
npx jest --verbose

# Step 2: Run only the failing test file
npx jest path/to/failing.test.js

# Step 3: Add --detectOpenHandles if tests hang after completion
npx jest --detectOpenHandles
```

```js
// Step 4: List mocks that were set up but never called
console.log(nock.pendingMocks());

// Step 5: Log requests nock could not match (no real request is sent)
nock.emitter.on('no match', (req) => console.log('No match:', req.method, req.path));
```

> 🚫 Do not use `nock.recorder.rec()` or temporarily allow net connect to "see what the real API returns" — that sends real requests from the local machine. Ask the user for a sample response, or have it captured on the server.

**Common failure patterns:**

| Symptom | Likely Cause | Fix |
|:---|:---|:---|
| Test hangs indefinitely | DB connection not closed | Check `afterAll(mongoose.disconnect)` |
| `Nock: Disallowed net connect` | Request not mocked | Add a nock mock for that host/path |
| `Nock: No match for request` | Mock URL mismatch | Compare the `no match` log with the nock path |
| `Refusing to run tests against non-test database` | `.env.test` missing or wrong DB | Point `DB_URI` in `.env.test` at a `*_test` database |
| Flaky tests (pass sometimes) | Shared state between tests | Restore mocks in `afterEach` (`jest.restoreAllMocks()`, `nock.cleanAll()`, `jest.useRealTimers()`); clear the test DB collections and any in-memory cache each test writes to |
| `Cannot read properties of undefined` | Mock not returning correct shape | Verify `.mockResolvedValue(...)` return shape |

---

## 9. Test Naming Conventions

```js
// describe: Name of the module or function being tested
describe('RefundService.refund', () => {

  // it: "should [expected behavior] when [condition]"
  it('should mark order as REFUNDED when order is COMPLETED', async () => { ... });
  it('should refund only the remaining amount when order is PARTIALLY_REFUNDED', async () => { ... });
  it('should throw AppError when order is not found', async () => { ... });
});
```

---

## 10. Coverage Requirements

| Module Type | Requirement |
|:---|:---|
| Money / balance mutations, payments, refunds | **90%+ branch + statement coverage** |
| API routes with logic (validation, branching, DB writes) | Minimum: 1 happy path + 1 error path |
| Pure proxy pass-through | 1 happy-path integration test (Section 1) |
| Utilities (`lib/`) | All critical paths and edge cases |
| Frontend UI Components | Interactive behaviors (clicks, inputs); visual-only is optional |

```bash
npm run test:coverage
# Open: coverage/lcov-report/index.html
```

---

## 11. Test File Placement Rules

```
project/
├── src/
│   ├── services/
│   │   ├── userService.js
│   │   └── userService.test.js      ← Unit test: co-located
│   └── lib/
│       └── encryption.test.js       ← Unit test: co-located
└── tests/
    ├── loadEnv.js
    ├── setup.js
    └── integration/
        ├── auth.test.js              ← Integration: centralized
        └── orders.test.js            ← Integration: centralized
```

- **Unit tests**: Co-located next to target files (or `__tests__/` subfolder)
- **Integration tests**: Centralized under `tests/integration/`
- Test files must use `.test.js` or `.spec.js` suffix (pytest: `test_*.py`)
- **CI rule**: Test failures block merging. Skipping or weakening a test: Section 12.

---

## 12. Test Integrity

A failing test is evidence. Suspect the implementation first, then the test setup, the assertion last.

**Ask first** (say why, wait for approval) before any change that makes a check easier to pass:
- changing an expected value, or loosening an assertion (exact value → `toBeDefined`, fewer fields checked)
- `skip` / `only` / `todo`, or deleting a test
- coverage settings: thresholds, include / exclude lists
- suppression comments, including coverage ignores: the `coding-standards` skill, Section 10
- changing product code only so a test passes, outside the requested behaviour

Exception: when the user asked to change a behaviour (e.g. a fee from 0% to 5%), update the assertions that describe it without asking, and list each changed assertion in the report.

No approval is needed for adding tests or making assertions stricter. If an assertion looks wrong, stop and show expected vs actual and why — do not edit it.

**Exact assertions**: every test has at least one assertion on a concrete output value, state change (e.g. the DB row) or call argument. `toBeDefined`, `toBeTruthy`, `toBeFalsy`, `not.toThrow`, `toHaveBeenCalled()` without arguments, or a status code alone do not count. Check: would this assertion fail if the code produced the wrong value?

**Case categories**: before writing tests for a function, list its cases as

- normal
- boundary — empty, null, 0, limit, exactly at the limit, duplicate or concurrent request
- error — invalid input, upstream failure, timeout, no permission

Each category gets tests or a one-line `N/A: <reason>` (e.g. a CRUD proxy, Section 1). Concurrency needs an integration test against the test DB (e.g. two refunds of one order in `Promise.all`, then assert only one succeeded) — mocks cannot show a race.

**Many targets** (several functions, or a coverage goal): list the functions / branches first — in the tool's task list if it has one, otherwise in chat — and tick each off.

---

## 13. Before Reporting

- [ ] Tests ran in this task; the summary line and failing test names are quoted verbatim from the output
- [ ] Coverage numbers (when coverage was run) are copied from the report, not estimated
- [ ] Nothing from Section 12's ask-first list was done without approval; assertions changed under its exception are listed
- [ ] Every new test has an exact assertion; every case category is tested or marked N/A with a reason
- [ ] New tests follow Sections 4, 7 and 11, and reuse existing setup / helpers instead of duplicating them
- [ ] Anything not run or not covered is stated as unverified
- [ ] If behaviour changed and the project has a `project-verify` skill, it was followed and its evidence is shown — passing tests do not replace it (`AGENTS.md`, Validation)
