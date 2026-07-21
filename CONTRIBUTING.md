# Contributing

Thanks for considering a contribution. This project is small and practical — the goal is to make generalized E2E test generation work cleanly across as many app architectures as possible.

## Ways to help

- **Report a stack it doesn't handle.** If `/journeys-e2e` stumbles on an app format (a build system, a data store, an auth scheme), open an issue with the format and what broke. This is the single most useful kind of feedback.
- **Add a harness-matrix row.** The per-format stack-up / base-URL / data-store logic lives in `e2e-journey-test-prompt.md`. A new row for a format it doesn't yet cover is a welcome PR.
- **Extend the security matrix.** Additions to `security-and-prod-mock.md` (a new check, a clearer root-cause/fix shape) are welcome — keep each deny test paired with an owner positive control.
- **Fix or clarify docs.** Setup that didn't work as written, an unclear step, a broken instruction.

## Ground rules

- Keep the *process → steps* journey grouping as the portable contract; per-format specifics belong in the harness matrix, not baked into the contract.
- Don't add default installs. Playwright is the only pre-approved install; anything else must be proposed and confirmed at run time.
- Keep contributions free of any real project's names, keys, hostnames, or ticket IDs — examples should be generic.

## Submitting

1. Open an issue describing the change first for anything non-trivial.
2. Fork, branch, and keep the PR focused on one thing.
3. Describe what you tested it against (app format, stack).
