---
name: e2e-testing
description: Standardized GitNexus + Playwright E2E journey testing. Use to set up or run end-to-end tests that trace a user journey from frontend call through backend to database save, across any app format (monolith, SPA+API, microservices, serverless). Trigger when setting up E2E testing in a repo, or when asked to test user journeys end-to-end.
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

## Files in this skill
- `journeys-e2e.md` — the slash command (deployed to `.claude/commands/`)
- `e2e-journey-test-prompt.md` — the reference spec (deployed to `.claude/`)
- `setup.ps1` / `setup.sh` — per-project installers
