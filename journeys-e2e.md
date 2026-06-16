---
description: Discover user journeys, let me pick, then generate & run Playwright E2E (frontend + backend) with automatic stack-up/tear-down
argument-hint: [optional area, e.g. "invoicing"] [--ui Frontend Quality layer] [--ui-deep adds heavy CDP coverage/memory checks] [--security authenticated security + IDOR pass]
allowed-tools: mcp__gitnexus, Read, Write, Edit, Glob, Grep, Bash
---

Goal: end-to-end test the user journeys I select, using the GitNexus graph as the source of truth and
**Playwright** for both frontend (browser) and backend (`request`/`APIRequestContext`). The journey grouping
(process → steps) is authoritative for WHAT to test; Playwright + the per-format harness only change HOW it runs.
Full per-journey detail and the harness matrix live in `.claude/e2e-journey-test-prompt.md` — follow it for specifics.

**Coverage-completeness principle (never miss a journey):** always discover the *complete* journey
inventory for the app, not just the scoped slice. Every discovered journey must end the run either
**covered by a test** or **explicitly listed as a known, accepted gap** — never silently dropped. A
journey is "covered" only when its test asserts the full chain (entry → backend → persistence → result),
not just a status code. New or changed journeys get a test in the same change.

Area scope: $ARGUMENTS  (empty = whole app)

═══════════════════════════════════════════════════════════════════════════
PHASE 1 — MAP & GATE  (read-only: do NOT write files, install, or start anything)
═══════════════════════════════════════════════════════════════════════════
1. Confirm prerequisites:
   - `list_repos` to confirm GitNexus is indexed and covers the parent repo (+ its frontend/backend children).
     If empty or clearly stale, STOP and tell me to run `npx gitnexus analyze`.
   - Note whether Playwright is already present (it'll be installed in Phase 2 if not).
2. Discover the **complete journey inventory** from the graph (not grep) — exhaustive, not just the
   scoped area, so gaps are visible:
   - `query` every major capability area; always include **auth/login**. Each returned PROCESS is a
     candidate journey. Cross-check against route/handler maps so no entry point is omitted.
   - For each candidate record: name · actor/role · frontend entry point · process_id · step_count ·
     one-line backend chain · persistence target · any async/event hops.
   - Mark each as in-scope (matches $ARGUMENTS, or all if empty) or out-of-scope, but keep the full list.
3. Present the **full inventory grouped by actor/role** (in-scope flagged). Then **STOP and wait** for me
   to pick (by name, process_id, or "all"). Flag any area where `query` returned no process (likely an
   async path) — an unmapped area is a potential missed journey, surface it, don't ignore it.

═══════════════════════════════════════════════════════════════════════════
PHASE 2 — RUN  (only after I select journeys)
═══════════════════════════════════════════════════════════════════════════
A. One-time setup (ask before ANY non-Playwright package):
   - If Playwright is missing: TS default → `npm i -D @playwright/test && npx playwright install`
     (tests under `e2e/`); all-.NET repo → add `Microsoft.Playwright` + runner, build, run `playwright.ps1 install`.
B. Detect the app format and **bring the stack up automatically**; capture base URL(s) and wait until reachable:
   - docker-compose stack → `docker compose up -d` (wait for healthchecks)
   - Azure Functions (HTTP) → `func start` in background
   - AWS Lambda (HTTP/API GW) → `sam local start-api` (or LocalStack)
   - Next.js / Vercel → `next dev` or `vercel dev` in background
   - .NET API → `dotnet run` on a real Kestrel port (NOT the in-memory TestServer)
   - Spin up the data store the journeys touch (Testcontainers / Azurite / Cosmos emulator / DynamoDB Local /
     Neon branch) so persistence is real, not mocked.
   Record the exact stack-up command(s) for CLAUDE.md.
C. Establish the auth precondition once: run the login journey, save Playwright `storageState` (and/or a bearer
   token for the `request` context), reuse across all selected journeys. Don't re-test login per journey.
D. For EACH selected journey:
   - Resolve it via GitNexus (`context` per step) → frontend entry → backend chain → data write → result,
     citing symbol · filePath · confidence %; prefix inferences with `ASSUMPTION:`.
   - Generate Playwright tests asserting **every child step**, not just a 2xx:
       • frontend E2E (browser) → terminal result the user sees
       • backend E2E via `request` → through to the data write
       • persistence via API read-back OR a separate DB query (Playwright has no DB driver)
       • every async/event hop fired (message enqueued, event emitted, outbox row written)
   - **Frontend runtime error guard (ALWAYS ON):** attach console-error / pageerror / requestfailed
     listeners and flag responses ≥ 400; fail the journey if any fires, reporting URL + message.
   - **If `--ui` was passed**, also apply the Frontend Quality layer from the reference at each key state:
     a11y (`@axe-core/playwright`), responsiveness across viewport projects (no overflow / clipping),
     and visual snapshots; then run the standalone **route sweep** (route × viewport × browser) for breadth.
     Also open a **DevTools/CDP session on the Chromium project only** (skip Firefox/WebKit — CDP is
     unavailable there) and run the default-tier checks: Issues/Audits panel (`Audits.issueAdded`), Core Web
     Vitals (LCP/CLS/INP/FCP), and network diagnostics (failed loads, oversized/uncompressed payloads,
     request counts) — additive to the always-on error guard, not a replacement. Gate the heavy CDP checks
     (JS/CSS coverage, `Security.*`, `HeapProfiler` memory-leak loop) behind **`--ui-deep`** or run selectively.
     Record enabled CDP checks + per-route thresholds in CLAUDE.md so reruns stay consistent.
     Propose and confirm the gated installs (`@axe-core/playwright`, `playwright-lighthouse`, visual SDK,
     and `web-vitals` — only if chosen over `PerformanceObserver`, which needs no package) before adding them.
   - Tag each test with the GitNexus process_id + step indices so coverage traces back to the grouping.
E. Run the suite (`npx playwright test` / `dotnet test`). Iterate to green — UNLESS a failure reveals a real
   bug, in which case STOP and report it rather than masking it.
F. **Tear the stack down** (`docker compose down`, kill background hosts) so the run is clean and repeatable.
G. Per journey: `generate_map` → Mermaid `sequenceDiagram` → `docs/user-journeys/<journey-slug>.md`.
   Persist to CLAUDE.md: detected format, the stack-up command(s), the auth strategy, and the
   journey → process_id → test-file mapping, so next time reuses it without re-deriving.
H. **Coverage-completeness gate (before declaring done):** reconcile the full Phase-1 inventory against
   the tests that now exist. Build a coverage matrix — every journey → test file, or `UNCOVERED`. For each
   UNCOVERED journey either add the test now or get my explicit sign-off to defer it (record deferred ones
   in CLAUDE.md as known gaps). Do not report success while any in-scope journey is silently untested.

═══════════════════════════════════════════════════════════════════════════
PHASE 3 — SECURITY PASS  (only if `--security` was passed)
═══════════════════════════════════════════════════════════════════════════
Follow `.claude/security-and-prod-mock.md` for full detail. Reuse the Phase-2 stack + storageState
(do NOT re-login per spec — it exhausts auth rate-limiters). Generate `e2e/security/*.security.spec.ts`
covering the security matrix: authN-enforced, RBAC, IDOR/BOLA read+write, the create-as-owner→cross-access
IDOR sweep (+ one dependency chain), register privilege-escalation, mass-assignment, JWT tamper,
refresh-token rotation, rate-limit, injection sanity, security headers, CORS, and (probe/characterize)
SSRF + file-upload + enumeration. Pair every deny test with an **owner positive control**. A failing
security test = a real weakness: STOP and report (severity, evidence, root cause, fix, verification) —
common root causes + fix shapes are in the reference. Run a dependency CVE scan (`npm audit`,
`dotnet list package --vulnerable`). State honestly what remains untested — never claim "pen-test immune".
Optionally stand up the **prod-mock** (isolated DB + externals stubbed behind a flag + CI gate) per the reference.

CONSTRAINTS
- Playwright is the only pre-approved install. No other new packages without explicit approval.
- No repo restructuring; reuse the existing test/`e2e` layout (create one only if none exists — ask first).
- Build-verified throughout. Reindex (`npx gitnexus analyze`) first if the graph looks stale.

REPORT (end of run)
- Per selected journey: pass/fail, asserted steps, persistence verified (how), async hops checked.
- **Coverage matrix:** the full journey inventory from Phase 1, each marked COVERED (→ test file) or
  UNCOVERED/DEFERRED (with reason). Call out explicitly that no in-scope journey is missing.
- Playwright trace/report path. Confirm the stack was torn down.
