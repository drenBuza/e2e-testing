# e2e-testing

**Generalized end-to-end test generation that reads the shape of your codebase instead of being hand-tuned per app.**

A [Claude Code](https://claude.com/claude-code) skill that combines a code knowledge graph ([GitNexus](https://www.npmjs.com/package/gitnexus)) with [Playwright](https://playwright.dev/) to discover, generate, and run E2E tests that trace a real user journey **from the frontend call, through the backend, to the database write** — across any app architecture, without rewriting the setup boilerplate on every new project.

[![License: MIT](https://img.shields.io/badge/License-MIT-informational.svg)](LICENSE)

---

## What it is

Point it at a repository and it:

1. **Discovers the complete journey inventory** from the GitNexus graph (not grep) — every process a user can drive, grouped by actor/role, so nothing is silently missed.
2. Lets you **pick which journeys to test**.
3. **Detects the app format**, brings the dev stack up, establishes auth once, and **generates Playwright tests** that assert *every step of the chain* — browser action → API call → data write → the result the user actually sees — then tears the stack down.
4. Optionally runs an **authenticated security pass** (IDOR/BOLA, privilege escalation, mass-assignment, JWT tamper, refresh-token rotation, CORS, rate-limit, injection, headers) and can stand up a **prod-mock** environment (real pipeline, ephemeral DB, externals stubbed behind a flag) for safe testing.

The journey grouping — *process → steps* — is the portable contract. It stays the same whether the app is a monolith, an SPA with a separate API, microservices, or serverless. Only the harness underneath adapts.

## Why it exists

E2E testing is where the "same setup, different app" tax is highest. Every new project means re-deriving the same things by hand: how to bring this particular stack up, how to authenticate, which endpoint a button actually hits, where the write lands, how to assert persistence without a DB driver in the browser. The interesting part — *what journey am I actually protecting?* — gets buried under boilerplate.

This was built out of a personal need for real control over E2E testing without repeating that work every time. Instead of a fixed template you adapt per app, it reads the structure of whatever codebase it's pointed at and derives the journeys and the harness from that.

## The hard part

The difficulty isn't writing a Playwright test — it's **generalizing across stacks and across the frontend/backend boundary consistently**:

- **Understanding the codebase's shape, not guessing it.** A knowledge graph resolves each journey step to a real symbol and file (`context` per step: frontend entry → backend chain → data write), with a confidence score, so tests assert the *actual* call chain rather than a plausible-looking one. Inferences are marked `ASSUMPTION:` rather than hidden.
- **One contract, many harnesses.** docker-compose, Azure Functions, AWS Lambda / SAM, Next.js/Vercel, and plain .NET Kestrel each need a different stack-up, base URL, and data-store spin-up (Testcontainers / Azurite / Cosmos emulator / DynamoDB Local / Neon branch). The journey definition doesn't change; the format matrix absorbs the difference.
- **Asserting the whole chain, not a status code.** A journey counts as "covered" only when its test asserts entry → backend → persistence → result — including async/event hops (message enqueued, event emitted, outbox row written) — verified by API read-back or a direct DB query, never just a `2xx`.
- **Completeness as a gate.** Every discovered journey ends the run either covered by a test or explicitly listed as an accepted gap. Nothing is dropped without being named.

## Requirements

- [Claude Code](https://claude.com/claude-code) (the skill installs a slash command it drives)
- [GitNexus](https://www.npmjs.com/package/gitnexus) — `npx gitnexus analyze` to index the target repo
- [Node.js](https://nodejs.org/) 18+ (Playwright is installed on first run; TypeScript repos are the default target, .NET repos are supported)

## Install

Clone this repo, then run the installer from the root of the repository you want to test:

```bash
# macOS / Linux / Git Bash
bash /path/to/e2e-testing/setup.sh .

# Windows / PowerShell
powershell -File C:\path\to\e2e-testing\setup.ps1 -RepoPath .
```

The installer is idempotent — re-run safely, pass `--force` / `-Force` to overwrite. It copies three files into the target repo:

| File | Destination | Purpose |
|---|---|---|
| `journeys-e2e.md` | `.claude/commands/` | the `/journeys-e2e` slash command |
| `e2e-journey-test-prompt.md` | `.claude/` | the per-journey reference + harness matrix |
| `security-and-prod-mock.md` | `.claude/` | the security-suite + prod-mock reference |

No shell? Copy those three files to the same destinations by hand.

## Usage

1. Check out the repo you want to test.
2. Index it: `npx gitnexus analyze` (re-run if the graph is stale).
3. In Claude Code, run:

```
/journeys-e2e                 # discover every journey, then pick
/journeys-e2e invoicing       # scope discovery to an area
/journeys-e2e --security      # add the authenticated security pass
/journeys-e2e --ui            # add the frontend quality layer (a11y, responsiveness, CDP/Core Web Vitals)
```

The command maps the app read-only first and **stops for you to choose** which journeys to test before it writes, installs, or starts anything. Playwright install, stack up/down, auth `storageState`, test generation/run, and the journey → process → test mapping (persisted to `CLAUDE.md`) are all handled for you. No package other than Playwright is installed without asking.

## Before / after

**Without this** — every new repo, by hand:

```
1. Read the code to find which journeys even exist.
2. Figure out how to bring this stack up (compose? func? sam? dotnet run?).
3. Wire Playwright, write a login helper, capture storageState.
4. For each flow: trace the button → the endpoint → the DB table by hand.
5. Write assertions; realize the browser can't read the DB; add an API read-back.
6. Remember to tear the stack down so the next run is clean.
7. Hope you didn't miss a journey.
```

**With this:**

```
npx gitnexus analyze
/journeys-e2e
# → pick journeys from the discovered inventory
# → tests generated + run through to the DB write, stack torn down,
#   coverage matrix reconciled against the full inventory
```

The per-app boilerplate — format detection, stack lifecycle, auth reuse, persistence read-back, coverage bookkeeping — is what the skill removes. What you spend attention on is *which journeys matter*.

## Honest limits

- It reduces E2E setup work; it does not remove the need to review the generated tests. Graph-derived steps carry confidence scores and inferences are labelled — read them.
- The security pass tests a defined matrix and pairs every deny test with an owner positive control. It is not a substitute for a professional penetration test, and the reference says so explicitly — no suite proves "pen-test immune".
- TypeScript/Playwright is the default target; the .NET path is supported but less exercised. New app formats may need a new row in the harness matrix.

## Contributing

Issues and PRs are welcome — bug reports, a new app-format harness row, or a security-matrix addition are all useful. See [CONTRIBUTING.md](CONTRIBUTING.md). If you try it on a stack it doesn't handle cleanly, open an issue with the format and what broke; that's the most valuable feedback.

## License

[MIT](LICENSE) © Dren Buza
