---
name: security-guidelines
description: Apply security requirements covering input validation, data masking, secrets management, CORS, rate limiting, session protection, and SSRF. Use when adding authentication flows, handling user-sensitive data, configuring CORS policies, installing third-party packages, or writing code that fetches URLs (proxies, crawlers, webhooks).
---

# Security — Security Guidelines

This document defines universal security requirements for all projects.

---

## 1. Input Validation & Injection Prevention

Validate by **allow-list schema**, not by hunting for "attack patterns". Blacklist filters miss encodings and break legitimate input.

| Threat | Required defence | ❌ Not a defence |
|:---|:---|:---|
| Malformed / unexpected input | Validate every body, query and param against a schema (`zod`, `joi`, `pydantic`) at the route; reject with `400` and the failing field | Regex-scanning for `<script>` or `' OR 1=1` |
| SQL injection | Parameterised queries / ORM query builders only | Escaping or stripping quotes by hand |
| NoSQL injection | Schema-validate types (a string field must be a string) so `{ "$gt": "" }` objects never reach the query; enable `sanitizeFilter` (Mongoose) | Deleting keys that start with `$` after the fact |
| XSS | Context-aware output encoding (framework templating, React escaping); never `innerHTML` / `dangerouslySetInnerHTML` with user data; CSP via `helmet` | Stripping tags from input |

```js
// ✅ Correct: schema validation at the route boundary
const CreateOrderSchema = z.object({
  productId: z.string().regex(/^p\d+$/),
  quantity: z.number().int().min(1).max(100),
});

router.post('/orders', asyncHandler(async (req, res) => {
  const input = CreateOrderSchema.parse(req.body); // throws ZodError → global handler → 400 (see below)
  res.json({ success: true, data: await OrderService.create(input) });
}));
```

> The global error handler must recognise the validation error. A `ZodError` has no `statusCode`, so a handler that only knows `AppError` answers `500`. Map it there: `if (err instanceof z.ZodError)` → `400` with the failing fields from `err.issues`.

Business rules (stock, limits, ownership) are checked in the Service layer and fail with `422` (see the `logging` skill, Section 4).

---

## 2. Data Masking & Logging Guidelines

PII (Personally Identifiable Information) or authentication tokens must NEVER appear in plain text in any logs.
Please refer to the `logging` skill, Section 3, for the complete PII masking rules and implementation guidelines.

```js
// ✅ Correct: Log non-sensitive identifiers only
logger.info(`User login attempt: ${username}`);

// ❌ Prohibited: Leaking token data
logger.info(`Login: ${username}, token: ${token}`);
```

---

## 3. Secrets Management

- **Strictly Prohibited**: Hardcoding API keys, external service URLs, or secrets in source code.
- Always load environment variables using `.env` files via `dotenv`.
- Ensure `.env` is listed in your `.gitignore` file (verify if it exists, or add it immediately).
- Provide a `.env.example` template containing keys with blank values.

```bash
# .env.example (Correct Template)
DB_URI=
JWT_SECRET=
THIRD_PARTY_API_KEY=
```

---

## 4. CORS Security

- Restrict access to trusted frontend domains. **Do not use wildcard origins (`origin: '*'`)**.
- Allow and expose only the custom headers that are absolutely necessary (e.g. `X-App-Version`, `architecture` skill 3-C). An explicit `allowedHeaders` list blocks any header not on it — include the CSRF token header when cookie mode is used.

```js
// ✅ Correct
app.use(cors({
  origin: process.env.ALLOWED_ORIGIN, // one explicit origin — required when credentials is true
  credentials: true, // cookie mode (architecture 3-B-2 Mode A) on another origin, e.g. app.example.com → api.example.com; omit in header mode
  allowedHeaders: ['Content-Type', 'Authorization', 'X-CSRF-Token', 'X-App-Version'], // every request header the frontend sends
  exposedHeaders: ['X-App-Version'], // response headers frontend JS may read
}));

// ❌ Prohibited
app.use(cors()); // Defaults to allowing all origins
```

---

## 5. HTTP Security Headers & Rate Limiting

- Use the `helmet` middleware to set standard HTTP security headers (CSP, HSTS, etc.).
- Implement rate limiting on sensitive, high-frequency, or resource-heavy routes:

| Route Type | Recommended Limit |
|:---|:---|
| `/login` / `/register` | 10 attempts per 15 minutes per IP |
| Public API Search | 60 requests per minute |
| High-frequency Webhooks | Set based on business volume requirements |

---

## 6. Session Exclusivity (Single Session Protection)

---

### 6-A. Stateful Services (HAS_DATABASE = true)

Required for systems enforcing single active session per user account:

**Backend Implementation**:
- Upon login, generate a unique `sessionId` (UUID) and store it in Redis with the `userId` as key. A new login overwrites it, so older sessions become invalid.
- On each authenticated request, verify the incoming token's `sessionId` matches the Redis record. If not, return `401 AUTH_SESSION_KICKED`.

**Frontend Implementation**:
- The frontend `apiClient` interceptor detects a `401 AUTH_SESSION_KICKED` response:
  1. Clear client-side user state (and any `localStorage` token, if the fallback in `architecture` 3-B-2 is used).
  2. Force a full page reload and redirect the user to the login page.

---

### 6-B. Stateless Proxy / BFF (HAS_DATABASE = false)

> 📌 Do **not** use Redis session storage in stateless projects. Single-session enforcement belongs to the upstream API: when it invalidates the old token, the BFF forwards its `401` and the frontend logs out (`architecture` skill, Section 3-B-3). The deploy version check (`architecture` 3-C) is unrelated to sessions.

---

## 7. Package Security

- Review monthly download numbers and last update times before installing packages to avoid deprecated libraries.
- Periodically run `npm audit` (or `pip-audit`) to check for security vulnerabilities.
- Keep production dependencies (`dependencies`) strictly separated from build utilities (`devDependencies`).
- Commit the lockfile (`package-lock.json` / `pnpm-lock.yaml` / `poetry.lock`) and install with `npm ci` in CI.

---

## 8. Server-Side Request Forgery (SSRF)

Any code that fetches a URL derived from input — BFF proxies, crawlers, webhooks, URL previews — can be turned against internal services.

- **Allow-list destinations**: the proxy forwards only to the upstream base URL(s) in `.env`; a crawler fetches only hosts on its configured target list. Never pass a user-supplied full URL straight to `fetch` / `axios` / `requests`.
- **Block internal ranges** after DNS resolution: `127.0.0.0/8`, `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `169.254.0.0/16` (incl. the cloud metadata endpoint `169.254.169.254`), `::1`, `fc00::/7`.
- **Disable or re-check redirects**: a redirect can bounce an allowed host to an internal one.
- **Only `http` / `https`**: reject `file:`, `gopher:`, `ftp:` and other schemes.
- On AWS, require **IMDSv2** on instances so a single forged GET cannot read instance credentials.

```js
// ✅ Correct: fixed upstream, only the path comes from the request
const UPSTREAM = new URL(process.env.UPSTREAM_BASE_URL); // ends with "/", e.g. https://api.example.com/v1/
const target = new URL(req.params.path, UPSTREAM);
// Same origin is not enough: "/admin" or "../admin" resolves outside /v1/ on the same host
if (target.origin !== UPSTREAM.origin || !target.pathname.startsWith(UPSTREAM.pathname)) {
  throw new AppError('SYSTEM_UPSTREAM_FORBIDDEN', 400, 'The requested upstream path is not allowed.');
}

// ❌ Prohibited: fetching whatever URL the client sends
await axios.get(req.query.url);
```
