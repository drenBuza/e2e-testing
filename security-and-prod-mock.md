# E2E Security Suite + Prod-Mock (companion to journeys-e2e)

> Architecture-agnostic. Extends the journey E2E with an **authenticated security pass** (run on
> the real pipeline against an isolated stack) and a reusable **prod-mock** environment.
>
> **Principle:** every assertion encodes the *secure* behavior. A failing security test = a real
> weakness to fix, **not** proof the system is safe. No suite certifies "pen-test immune" — say so.
>
> Deploy alongside `e2e-journey-test-prompt.md`. Tests live under `e2e/security/*.security.spec.ts`,
> driven by Playwright's `request` (API) context. Reuse the journey auth precondition (storageState).

---

## 0. Preconditions (reuse, don't re-derive)
- **Seeded test users** with known creds (the backend usually has a dev/test seeder). Capture at
  least: two same-role tenants (e.g. clientA + clientB) for cross-tenant IDOR, plus each other role
  (talent/provider, admin if seedable). Note any 2FA bypass for seeded accounts.
- **One login per role → Playwright `storageState`** (see journeys Step 3). Specs READ tokens from
  storageState; they must **not** re-login per spec (see §5 "rate-limiter trap").
- A token reader util shared by setup + specs:
  ```ts
  export function tokenFromState(file){ const s=JSON.parse(fs.readFileSync(file,'utf8'));
    const ls=s.origins?.[0]?.localStorage??[]; const g=k=>ls.find(e=>e.name===k)?.value;
    return { token:g('token'), refreshToken:g('refreshToken'), userInfo:JSON.parse(g('userInfo')??'{}') }; }
  ```

## 1. The security matrix (assert SECURE behavior)

| Class | Probe | Secure result |
|---|---|---|
| **AuthN enforced** | anonymous GET protected endpoints | 401 |
| **RBAC** | low-priv role hits admin/user-mgmt endpoints | 401/403 |
| **IDOR / BOLA (read)** | tenant A reads tenant B object **by id** (and sensitive sub-resources: legal/PII) | 403/404, never 200 with B's data |
| **IDOR / BOLA (write)** | A `PUT`/`DELETE`s B's object | 401/403/404 |
| **IDOR sweep** | per private resource: **owner creates → other user mutates** | every cross-mutation blocked |
| **Privilege escalation (register)** | `register {role:"Admin"}` then login | role downgraded (Client/Talent), no admin endpoints |
| **Privilege escalation (mass-assignment)** | `PUT /me {role,permissions,status,isAdmin}` | privileged fields ignored |
| **Session** | tampered JWT signature | 401 |
| **Refresh rotation** | use refresh token twice | replay rejected (consumed) |
| **Rate-limit** | burst failed logins | 429 within N |
| **Injection sanity** | SQLi/XSS payloads in inputs | handled, never 5xx |
| **Headers** | any response | CSP, HSTS, X-Frame-Options, X-Content-Type-Options, Referrer-Policy present |
| **CORS** | request with foreign `Origin` | not reflected together with `Allow-Credentials` |
| **SSRF** | endpoint that server-fetches a user-supplied URL (avatar/logo/webhook/import) | internal/link-local blocked |
| **File upload** | wrong content-type, oversized, path-traversal filename | rejected/validated |
| **Enumeration** | forgot-password / list endpoints | uniform response; lists don't leak other tenants' PII |

### Positive controls (always pair with the deny test)
After asserting "attacker blocked", assert "**owner allowed**" (owner self-update/delete → 200).
Otherwise an over-broad fix that locks everyone out would pass silently.

## 2. The IDOR sweep pattern (the high-yield one)
Seed data rarely has private objects → **create as owner, then cross-access**:
```
for each private resource:
  ownerCtx.POST /resource  (minimal valid payload from the FE service DTOs)
  if !2xx -> record "not testable (create gated/disabled)" and skip   # don't silent-pass
  attackerCtx.PUT  /resource/{id}   -> expect 401/403/404
  attackerCtx.DELETE /resource/{id} -> expect 401/403/404
  ownerCtx.DELETE /resource/{id}    -> expect 200/204   # positive control
```
For **dependency chains** (booking → contract → conversation): create the root as owner, then derive
the children, then cross-access each. One root object unlocks the chain.

## 3. Common backend root causes (what the fixes look like)
- **Missing object-level authz on by-id reads** — list/tenant filters applied to queries but not to
  `GET /{id}`. Fix: load entity, check `ownerField == callerId || isAdmin || hasReadAllPerm` else Forbidden.
- **`IsAdmin = HasPermission("resource.action")` antipattern** — maps a CRUD permission every role
  holds onto "is admin", neutralizing `if(!isAdmin)` owner checks. Fix: use the real `IsAdmin`; the
  handler's owner check then runs. Grep the whole codebase for this pattern — it's usually systemic.
- **Trusting client-supplied role on register** — `register {role}` parsed into any enum. Fix:
  allowlist self-service roles (Client/Talent); coerce/reject privileged roles (defense in depth:
  both validator AND handler).
- **Controller-wide rate limiter** — throttles reads/refresh/reset, not just login. Scope it to the
  login action.
- **`[AllowAnonymous]` on a DTO that carries PII** — gate it, or split a public-safe DTO.

## 4. Prod-mock environment (run the REAL pipeline, isolated, no egress)
| Concern | Mock-prod choice |
|---|---|
| App code + middleware | **Real** — run a prod-like env (Staging), real auth/limiter/headers pipeline |
| Database | **Ephemeral** container, auto-migrated + seeded with synthetic data; never prod data |
| External services (AI/email/payment/blob) | **Stub behind their interfaces**, switched on by a flag (e.g. `E2E_MOCK_EXTERNALS=true`); no API keys → no egress/cost |
| Frontend | **Real** production bundle (build + preview), not dev mode |
| Test runner | Playwright on the host/CI runner against exposed ports |

- **Local:** one `docker-compose.e2e.yml` (db + backend + frontend). 
- **CI:** DB **service container** + run the app processes directly + Playwright. **Fresh process per
  run** → clean rate-limiter/session state (avoids cross-run contamination).
- Stub externals with a tiny fake registered only under the flag (one class per interface returning
  canned data). Email is often already inert when unconfigured; key-gated providers stay inert without keys.

## 5. Hard-won lessons (do these or the suite flakes)
- **Rate-limiter trap:** per-spec logins exhaust a low-threshold auth limiter and cascade-fail later
  specs. → One login per role in setup; specs reuse storageState tokens. Tests that *must* mint a
  token (refresh-rotation) do their own dedicated, 429-retrying login and don't share it.
- **Re-login invalidates refresh tokens** (single active refresh token). A spec that re-logs-in a
  user breaks another spec relying on that user's stored refresh token. Give refresh tests an
  exclusive login.
- **Throwaway usernames** in the brute-force/rate-limit test — don't throttle real seeded accounts.
- **Reported vs hard-fail:** runtime errors + functional + security asserts = hard fail; a11y, visual,
  responsiveness = reported (annotations) so the signal stays clean.
- **"Not testable" is a result** — if a create is gated/disabled (403/feature-flag), record it; don't
  let the test silent-pass.
- **Startup races:** wait for `/health` before running; a request mid-boot 429s/500s falsely.
- **Secrets/artifacts:** gitignore `e2e/.auth/` (tokens), `test-results/`, `playwright-report/`,
  visual `*-snapshots/` (OS-specific; regenerate in CI).

## 6. Definition of done (security pass)
1. Security matrix (§1) implemented for the app's real endpoints; each deny test paired with a positive control.
2. IDOR sweep covers every creatable private resource + at least one dependency chain.
3. Prod-mock runs the suite green on an isolated stack; CI workflow gates PRs.
4. Findings written up: each issue = severity, evidence (status codes/leaked fields), root cause, fix, verification.
5. Honest scope statement of what remains untested (SSRF, file-upload, deps/CVEs, 2FA real-code, etc.).
6. Dependency CVE scan run (`npm audit`, `dotnet list package --vulnerable`) and reported.
