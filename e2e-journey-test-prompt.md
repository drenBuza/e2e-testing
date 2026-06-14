# Claude Code Prompt — Standardized E2E Journey Testing (GitNexus + Playwright)

> Architecture-agnostic. Drives off the GitNexus **journey grouping** (process → steps) and uses
> **Playwright** as the single E2E runner for **both frontend (browser) and backend (HTTP API)**.
> Works for monolith, SPA+API, monorepo, microservices, and serverless. Fill in `{{JOURNEY}}` and run.
>
> **Principle:** the journey grouping is the *contract* (portable across formats); Playwright is the
> *runner*; the per-format work is only "how to get the backend live + how to assert persistence."
> Login → journey → result is the universal shape.
>
> **Coverage completeness:** discover the *full* journey inventory and leave none silently untested.
> Every journey ends the run either covered (test asserts entry → backend → persistence → result) or
> recorded as an explicit, accepted gap. New/changed journeys get a test in the same change.

---

## Prompt

You are working in this repository. Generate an end-to-end test for one user journey, using the GitNexus
knowledge graph as the source of truth and **Playwright** as the test runner. Do **not** re-derive the
architecture by grepping — query the graph and reuse the existing journey grouping.

### Target journey
`{{JOURNEY}}`
<!-- a GitNexus process_id, a journey slug from docs/user-journeys/, or a plain-English goal. -->

### Step 0 — Bootstrap Playwright (this is the approved install; ask before ANY other package)
- **TypeScript standard (default):** `npm i -D @playwright/test` then `npx playwright install` (downloads browsers).
  Use `npm init playwright@latest` if no Playwright config exists yet. Put tests under `e2e/`.
- **.NET fallback (all-.NET repos, no JS frontend):** add `Microsoft.Playwright` + the test-runner package
  (`Microsoft.Playwright.NUnit` or `.MSTest`), build, then run the generated `playwright.ps1 install`.
- The browser binaries and an HTTP `request` context are both provided by Playwright — no extra HTTP-client
  or browser package needed.

### Step 1 — Resolve the journey from the graph (reuse the grouping, don't rebuild it)
- `list_repos` to see what's indexed. Resolve `{{JOURNEY}}` to its GitNexus **process** (the **parent**;
  its **steps are the children**).
- Walk the child chain end-to-end with `context` per step: **frontend entry → backend handler/service →
  data write → result**, citing symbol name, filePath, confidence % for every hop. Prefix inferences with
  `ASSUMPTION:`.
- Capture from the steps: the **frontend entry point**, the **terminal result** the user observes, the
  **persistence target** (table/collection/store written), and any **async/event-driven hops**
  (queue, topic, domain event, job, outbox) — follow those through `context` too.
- Identify the **login/auth process** as a separate journey — it's the precondition, not the test body.

### Step 2 — Detect the app format: how to make the backend reachable + how to assert data
Playwright drives the frontend (browser) and the backend (`request`/`APIRequestContext`) in every case.
The only per-format decisions are getting the backend listening on HTTP and verifying persistence.
**Ask before adding any non-Playwright package.**

| App format | Make backend reachable for Playwright `request` | Persistence / result assertion |
|---|---|---|
| Classic web API (.NET) | run real Kestrel (`dotnet run` / started host on a real port — **not** the in-memory TestServer) | API read-back, or Testcontainers (SQL/Postgres) + query |
| SPA + separate API | start API via dev script / docker-compose | ephemeral DB / read-back |
| Monorepo (FE+BE) | compose or dev-run both | Testcontainers + Respawn |
| Microservices | docker-compose only the touched services | each service's store via container |
| Azure Functions (HTTP trigger) | `func start` → local function URL | Azurite (queues/blobs) / Cosmos emulator / SQL container |
| AWS Lambda (HTTP / API GW) | `sam local start-api` → URL, or LocalStack | DynamoDB Local / LocalStack |
| Next.js / Vercel | `next dev` / `vercel dev`, or a preview URL | Neon branch DB or Testcontainers Postgres |
| Non-HTTP triggers (queue/timer) | Playwright **cannot** invoke these — publish the trigger via the emulator | assert downstream store + emitted events |

Emulate locally and assert real persistence; only mock genuinely external third parties (payment, email).

### Step 3 — Establish the auth precondition once
Run the login process a single time and reuse it via Playwright **`storageState`** (and/or a bearer token for
the `request` context). Don't re-test login inside every journey; cover login as its own journey separately.

### Step 4 — Generate the Playwright tests (frontend + backend), adapted to the format
For the resolved journey, implement the layers that apply, all in Playwright:
- **Frontend E2E (if there's a UI):** authenticated browser flow → real/emulated backend, asserting the
  terminal result the user sees.
- **Backend API E2E:** the **`request` fixture** hits the backend HTTP surface directly through to the data
  write — language-agnostic (works for .NET, Lambda, Next routes alike).
- **Persistence + side-effects:** verify the write either by **reading it back through an API call**
  (Playwright) or by a **separate DB-query step** (Playwright has no DB driver). Assert every async hop from
  Step 1 fired (message enqueued, event emitted, outbox row written).

Tests must assert **every child step** of the journey, not just a 2xx. Tag each test with the GitNexus
`process_id` and step indices (comment or annotation) so coverage is traceable to the grouping.

### Step 5 — Build, run, iterate
- Build after each change; never leave a non-compiling state.
- Bring up the emulated stack, then `npx playwright test` (or `dotnet test`). Fix and re-run until green —
  unless a failure exposes a real bug, in which case stop and report it. Report the final run output and
  attach the Playwright trace/report path.

### Step 6 — Document & persist
- `generate_map` → Mermaid `sequenceDiagram` of the tested journey; save to
  `docs/user-journeys/{{JOURNEY-slug}}.md`.
- Append to `CLAUDE.md`: detected app format, how the backend is brought up, the Playwright auth-precondition
  strategy, and the journey→process_id→test-file mapping, so the next journey reuses this without re-deriving.

### Constraints
- Playwright is the only pre-approved install (Step 0). **No other new packages without explicit approval.**
- **No repo restructuring**; reuse the existing test/`e2e` layout (create one only if none exists — ask first).
- Every step build-verified. Reindex (`npx gitnexus analyze`) first if the graph looks stale.
- Journey grouping is authoritative for *what* to test; Playwright + the harness only change *how* it runs.

### Definition of done
1. Playwright installed (runner + browsers) per Step 0.
2. Journey resolved to its GitNexus process; child chain captured (symbols, paths, confidence, async hops).
3. App format detected; backend made reachable; persistence-assertion mechanism chosen.
4. Auth precondition established once via `storageState`/token and reused.
5. Playwright frontend + backend tests passing against the live/emulated stack, asserting result +
   persistence + side-effects.
6. Mermaid diagram saved; format + harness + journey→process→test mapping persisted to `CLAUDE.md`.
7. Final test run output + trace/report path reported.
8. **Coverage reconciled:** full journey inventory mapped to tests; every in-scope journey COVERED or an
   explicitly accepted/recorded gap — no journey silently missed.

---

## Frontend Quality Layer (responsiveness · UI errors · visual consistency · a11y)

Rides on the journey infrastructure: journeys supply the UI states worth visiting; these are cross-cutting
checks applied at each state, plus a breadth sweep over all routes. **Ask before installing any package below.**

### Mode A — Journey-coupled (runs as each selected journey plays out)
- **Runtime error guard — ON BY DEFAULT, cheap.** Attach `page.on('console')` (fail on error-level),
  `page.on('pageerror')` (uncaught exceptions), `page.on('requestfailed')`, and flag any response status ≥ 400.
  If any fires during a journey, fail it and report the URL + message. This catches UI errors for free during
  the functional run — no flag needed.
- **Responsiveness.** Re-run the journey under viewport projects (mobile ~390, tablet ~768, desktop 1280/1920).
  Assert no horizontal overflow (`document.scrollWidth <= clientWidth`), key elements visible/clickable, and no
  clipped or overlapping critical nodes.
- **Accessibility.** `@axe-core/playwright` scan at each key journey state; report/fail on violations
  (contrast, missing labels, ARIA).
- **Visual.** `expect(page).toHaveScreenshot()` at each key state vs a baseline (mask dynamic regions), or a
  cloud visual SDK (Percy / Chromatic / Applitools) for robust cross-environment diffing.

### Mode B — Standalone frontend sweep (breadth, not journey-bound)
- Build a **route inventory** from the frontend router / GitNexus frontend grouping / sitemap.
- For each route × viewport × browser: load with the error guard on, run axe a11y, capture a visual snapshot,
  and run layout heuristics — horizontal overflow, broken `<img>`, missing `alt`, off-screen/overlapping nodes.
- Optional **`playwright-lighthouse`** per route for performance + **CLS** (layout shift = a visual-consistency
  signal).

### Mode C — DevTools / CDP checks (Chromium only · additive to the error guard)
Open a CDP session per page (`page.context().newCDPSession(page)`) during journeys (Mode A) and the route
sweep (Mode B), capturing what you'd otherwise read by hand in DevTools. **Chromium only** — run on the
Chromium project and skip Firefox/WebKit (CDP is unavailable there). These are additive; the runtime error
guard above stays the cheap always-on baseline, not replaced.

**Default tier — runs inside `--ui`:**
- **Issues panel (`Audits.issueAdded`) — highest value.** Subscribe through the CDP session; aggregate per
  page: deprecations, CSP violations, mixed content, cookie/SameSite, CORS, quirks-mode, low-contrast.
  Report/fail on new issues. Not covered by axe or the console-error guard.
- **Core Web Vitals.** LCP, CLS, INP/TBT, FCP via injected `web-vitals` (gated install) or a hand-rolled
  `PerformanceObserver` (no package). Flag regressions vs the per-route baseline; CLS doubles as a
  visual-stability signal alongside the Mode B layout-shift heuristic.
- **Network diagnostics (`Network.*` / `page.on('response')`).** Failed resource loads (404 images / fonts /
  scripts), oversized or uncompressed payloads, excessive request counts, slow responses — broader than the
  existing ≥ 400 guard.

**Deep tier — heavy, gate behind `--ui-deep` or run selectively:**
- **JS/CSS coverage (`page.coverage`).** Unused-bytes %, surfaces dead code / bundle bloat per route.
- **Security (`Security.*`).** Insecure / mixed content and certificate state.
- **Memory-leak heuristic (`HeapProfiler`).** Repeat a journey loop and watch heap growth across iterations;
  flag unbounded growth. Heaviest — deepest opt-in, run selectively.

Persist to `CLAUDE.md`: which CDP checks are enabled and the per-route thresholds (Web Vitals budgets,
payload/request ceilings, coverage floor), so reruns stay consistent. Only `web-vitals` may need installing
(and only if chosen over `PerformanceObserver`) — CDP, the Issues panel, coverage, and security need no package.

### Cross-browser
Add Chromium / Firefox / WebKit Playwright projects to surface engine-specific rendering differences.

### Honest limits
- Native screenshot diffing is flaky across OS/font rendering — pin a CI runner or use a cloud visual tool.
- Visual diff catches **regressions vs a baseline**, not pre-existing "always slightly off" inconsistencies;
  AI visual tools (Applitools) get closer to true design-consistency detection.
- Lighthouse/CLS approximate responsiveness; real-device coverage still needs BrowserStack / Sauce Labs.

### Gated installs for this layer (propose, then ask)
`@axe-core/playwright` · `playwright-lighthouse` · `web-vitals` (only if chosen over `PerformanceObserver`) ·
a visual-cloud SDK (Percy/Chromatic/Applitools). Viewport and cross-browser projects need no extra package —
they're Playwright config. CDP, the Issues panel, coverage, and security (Mode C) need no package either.
