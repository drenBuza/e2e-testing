<#
.SYNOPSIS
  Install the e2e-testing skill (journeys-e2e command + reference) into a target repo.
.EXAMPLE
  powershell -File setup.ps1 -RepoPath .
  powershell -File setup.ps1 -RepoPath C:\Users\dreni\repos\my-app -Force
#>
param(
  [string]$RepoPath = ".",
  [switch]$Force
)
$ErrorActionPreference = "Stop"
$src  = $PSScriptRoot
$repo = (Resolve-Path $RepoPath).Path

if (-not (Test-Path (Join-Path $repo ".git"))) {
  Write-Warning "No .git found in '$repo' — continuing, but make sure this is the repo root."
}

$cmdDir = Join-Path $repo ".claude\commands"
$claude = Join-Path $repo ".claude"
New-Item -ItemType Directory -Force -Path $cmdDir | Out-Null

$targets = @(
  @{ From = "journeys-e2e.md";             To = (Join-Path $cmdDir "journeys-e2e.md") },
  @{ From = "e2e-journey-test-prompt.md";  To = (Join-Path $claude "e2e-journey-test-prompt.md") },
  @{ From = "security-and-prod-mock.md";   To = (Join-Path $claude "security-and-prod-mock.md") }
)

foreach ($t in $targets) {
  $from = Join-Path $src $t.From
  if (-not (Test-Path $from)) { throw "Source file missing: $from" }
  if ((Test-Path $t.To) -and -not $Force) {
    Write-Host "skip (exists): $($t.To)  — re-run with -Force to overwrite"
  } else {
    Copy-Item $from $t.To -Force
    Write-Host "installed:     $($t.To)"
  }
}
Write-Host ""
Write-Host "Done. Next: confirm GitNexus is indexed (npx gitnexus analyze), then run /journeys-e2e"
