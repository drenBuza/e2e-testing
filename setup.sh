#!/usr/bin/env bash
# Install the e2e-testing skill (journeys-e2e command + reference) into a target repo.
# Usage: bash setup.sh [repo-path] [--force]
set -euo pipefail

REPO="${1:-.}"
FORCE="${2:-}"
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$REPO" && pwd)"

[ -d "$REPO/.git" ] || echo "warning: no .git in '$REPO' — make sure this is the repo root."

mkdir -p "$REPO/.claude/commands"

install_file() {
  local from="$SRC/$1" to="$2"
  [ -f "$from" ] || { echo "source missing: $from" >&2; exit 1; }
  if [ -f "$to" ] && [ "$FORCE" != "--force" ]; then
    echo "skip (exists): $to  — re-run with --force to overwrite"
  else
    cp "$from" "$to"
    echo "installed:     $to"
  fi
}

install_file "journeys-e2e.md"            "$REPO/.claude/commands/journeys-e2e.md"
install_file "e2e-journey-test-prompt.md" "$REPO/.claude/e2e-journey-test-prompt.md"
install_file "security-and-prod-mock.md"  "$REPO/.claude/security-and-prod-mock.md"

echo ""
echo "Done. Next: confirm GitNexus is indexed (npx gitnexus analyze), then run /journeys-e2e"
