<#
.SYNOPSIS
    Create a new PRIVATE GitHub repo for a from-scratch project and push the initial commit (via git + gh).
.DESCRIPTION
    Ensures a Salesforce-aware .gitignore (so secrets like .client-config.json are never committed),
    runs git init / add / commit, then `gh repo create --source=. --push`. Records the repo in
    .client-config.json (createdNew = true). Aborts before any push if gh is not authenticated.
.NOTES
    Requires git and an authenticated gh. Private + personal account are the defaults (override with -Owner / -Visibility).
#>
[CmdletBinding()]
param(
    [string]$Name,                                                  # repo name; defaults to folder name
    [string]$Owner = '',                                           # org/owner; default = personal account
    [ValidateSet('private', 'public', 'internal')][string]$Visibility = 'private',
    [string]$ProjectDir = (Get-Location).Path
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\scripts\mkboot-lib.ps1"

if ([string]::IsNullOrWhiteSpace($Name)) { $Name = Split-Path -Path $ProjectDir -Leaf }

if (-not (Test-MkCommand 'git')) { Write-MkError "git is not on PATH. Install Git, then re-run."; exit 3 }
if (-not (Test-MkCommand 'gh'))  { Write-MkError "The GitHub CLI ('gh') is not on PATH. Install from https://cli.github.com/ then re-run."; exit 3 }

# Fail fast (before any git changes) if gh can't create/push.
& gh auth status 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-MkError "gh is not authenticated. Run 'gh auth login', then re-run. No git changes were made."
    exit 4
}

Set-Location -LiteralPath $ProjectDir

# A Salesforce-aware ignore baseline + the onboarding record. Merged, never clobbered.
$ignoreBaseline = @('.sf/', '.sfdx/', '.localdevserver/', 'node_modules/', '*.log', '.client-config.json')
Add-MkGitIgnoreEntry -ProjectDir $ProjectDir -Entries $ignoreBaseline | Out-Null

if (-not (Test-Path -LiteralPath '.git')) {
    & git init | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-MkError "git init failed (exit $LASTEXITCODE)."; exit $LASTEXITCODE }
}

# Idempotency: if an origin remote already exists, don't try to create another repo.
$origin = & git remote get-url origin 2>$null
if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($origin)) {
    $origin = ([string]$origin).Trim()
    Write-MkInfo "Remote 'origin' already exists ($origin). Skipping repo creation."
    $writeConfig = Join-Path $PSScriptRoot '..\..\client-config-write\scripts\write-config.ps1'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $writeConfig -ProjectDir $ProjectDir -GithubRepoUrl $origin
    exit 0
}

& git add -A
& git commit -m "Initial commit"
# A commit must exist for --push to have anything to send. Most failures here are an unset git identity.
& git rev-parse --verify HEAD 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-MkError "No initial commit was created. Set your git identity and ensure there are files to commit:"
    Write-MkError '  git config --global user.name "You";  git config --global user.email "you@example.com"'
    exit 6
}

$repoArg = if ([string]::IsNullOrWhiteSpace($Owner)) { $Name } else { "$Owner/$Name" }
Write-MkInfo "Creating $Visibility repo '$repoArg' and pushing..."
& gh repo create $repoArg "--$Visibility" --source=. --remote=origin --push
if ($LASTEXITCODE -ne 0) {
    Write-MkError "gh repo create failed (exit $LASTEXITCODE). The local commit is intact; resolve the issue and re-run."
    exit $LASTEXITCODE
}

$repoUrl = ''
try {
    $repoUrl = ([string](& gh repo view $repoArg --json url -q .url 2>$null)).Trim()
    if ($LASTEXITCODE -ne 0) { $repoUrl = '' }
} catch { $repoUrl = '' }

$writeConfig = Join-Path $PSScriptRoot '..\..\client-config-write\scripts\write-config.ps1'
$cfgArgs = @('-ProjectDir', $ProjectDir, '-GithubVisibility', $Visibility, '-GithubCreatedNew', 'true')
if ($repoUrl) { $cfgArgs += @('-GithubRepoUrl', $repoUrl) }
& powershell -NoProfile -ExecutionPolicy Bypass -File $writeConfig @cfgArgs
if ($LASTEXITCODE -ne 0) { Write-MkWarn "Repo created but updating .client-config.json failed (exit $LASTEXITCODE)." }

$where = if ($repoUrl) { $repoUrl } else { $repoArg }
Write-MkInfo "Created and pushed $where ($Visibility)."
exit 0
