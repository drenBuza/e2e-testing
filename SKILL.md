---
name: e2e-testing
description: Standardized GitNexus + Playwright E2E journey testing PLUS an authenticated security pass (authz/IDOR/privilege-escalation/mass-assignment/CORS/refresh-rotation/headers/rate-limit/injection) and a reusable prod-mock environment. Use to set up or run end-to-end tests that trace a user journey from frontend call through backend to database save, to security-test an app's auth/object-level authorization, or to stand up an isolated prod-mock for safe testing. Across any app format (monolith, SPA+API, microservices, serverless). Trigger when setting up E2E or security testing in a repo, testing user journeys end-to-end, or hardening an API against IDOR/privilege escalation.
---

# E2E Journey Testing (GitNexus + Playwright)

This skill installs a `/journeys-e2e` slash command that discovers user journeys from the GitNexus
graph, lets the user pick which to test, then generates and runs **Playwright** tests covering both
**frontend (browser)** and **backend (`request`/API)** through to the database write — with the dev
stack brought up and torn down automatically. The journey grouping (process → steps) is the portable
contract; the harness adapts per app format.

## Per-project setup

To wire this into a repo, run the installer from the repo root:

- **Windows / PowerShell:** `powershell -File <path-to-skill>\setup.ps1 -RepoPath .`
- **Git Bash / macOS / Linux:** `bash <path-to-skill>/setup.sh .`

The installer is idempotent (re-run safely; pass `-Force` / `--force` to overwrite). It places:
- `.claude/commands/journeys-e2e.md`        → the invokable command
- `.claude/e2e-journey-test-prompt.md`       → the harness-matrix / per-journey reference the command reads

If you have no shell access, do it manually: copy `journeys-e2e.md` to `.claude/commands/` and
`e2e-journey-test-prompt.md` to `.claude/e2e-journey-test-prompt.md` in the target repo.

## Using it (after setup)

1. Check out the **parent repo**.
2. Confirm GitNexus is up and indexed (`npx gitnexus analyze` if stale).
3. Run `/journeys-e2e` (or `/journeys-e2e <area>` to scope). Pick journeys from the presented list.

The command handles Playwright install, stack-up, auth, test generation/run, teardown, and persists
the journey→process→test mapping to `CLAUDE.md`. No other packages are installed without asking.

## Security pass + prod-mock

Beyond functional journeys, this skill carries a **security-testing + prod-mock** reference:
`security-and-prod-mock.md` (deployed to `.claude/`). It defines the authenticated security matrix
(authN/RBAC, IDOR/BOLA read+write, the create-as-owner→cross-access IDOR sweep, register privilege
escalation, mass-assignment, JWT tamper, refresh-token rotation, rate-limit, injection, headers, CORS,
SSRF, file-upload, enumeration), the common backend root causes + fix shapes (missing object-level
authz, the `IsAdmin = HasPermission(...)` antipattern, trusting client-supplied role on register), and
a reusable prod-mock (real pipeline + ephemeral DB + externals stubbed behind a flag + CI gate) with
the hard-won flakiness lessons (rate-limiter token reuse, refresh-token invalidation, reported vs
hard-fail layers). Tests live under `e2e/security/*.security.spec.ts`. Always pair each deny test with
an owner positive control, and state honestly what remains untested — no suite proves "pen-test immune".

## Files in this skill
- `journeys-e2e.md` — the slash command (deployed to `.claude/commands/`)
- `e2e-journey-test-prompt.md` — the journey reference spec (deployed to `.claude/`)
- `security-and-prod-mock.md` — the security-suite + prod-mock reference (deployed to `.claude/`)
- `setup.ps1` / `setup.sh` — per-project installers
