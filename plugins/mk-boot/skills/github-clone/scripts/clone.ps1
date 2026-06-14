<#
.SYNOPSIS
    Clone an existing client GitHub repo into the current project folder using the GitHub CLI (gh).
.DESCRIPTION
    Clones into a temp directory and then moves the contents (including .git) into the current folder,
    so the clone succeeds even when .client-config.json / .gitignore were already created by an earlier
    onboarding step. Records the repo in .client-config.json (createdNew = false).
.NOTES
    Requires `gh` to be authenticated (`gh auth login`). Does not automate GitHub auth in v1.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Repo,   # owner/repo shorthand or full URL
    [string]$ProjectDir = (Get-Location).Path
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\scripts\mkboot-lib.ps1"

if (-not (Test-MkCommand 'gh')) {
    Write-MkError "The GitHub CLI ('gh') is not on PATH. Install it from https://cli.github.com/ then re-run."
    exit 3
}

# Idempotency: a git repo is already present.
if (Test-Path -LiteralPath (Join-Path $ProjectDir '.git')) {
    Write-MkInfo "A git repository already exists here (.git present). Skipping clone."
    exit 0
}

# gh must be authenticated.
& gh auth status 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-MkError "gh is not authenticated. Run 'gh auth login', then re-run. Nothing was cloned."
    exit 4
}

# Guard: refuse to clone over real project content. Only the onboarding files may pre-exist.
$allowed  = @('.client-config.json', '.gitignore', '.client-config.json.bak')
$blockers = Get-ChildItem -LiteralPath $ProjectDir -Force | Where-Object { $allowed -notcontains $_.Name }
if ($blockers) {
    Write-MkError ("Target folder is not empty (found: {0}). Aborting to avoid clobbering files." -f (($blockers | ForEach-Object { $_.Name }) -join ', '))
    exit 5
}

$tmpParent   = Join-Path ([System.IO.Path]::GetTempPath()) ("mkboot_clone_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmpParent | Out-Null
$cloneTarget = Join-Path $tmpParent 'repo'   # git creates this; must not pre-exist
try {
    Write-MkInfo "Cloning $Repo ..."
    & gh repo clone $Repo $cloneTarget
    if ($LASTEXITCODE -ne 0) {
        Write-MkError "gh repo clone failed (exit $LASTEXITCODE). Check the repo name/URL and your access."
        exit $LASTEXITCODE
    }

    Get-ChildItem -LiteralPath $cloneTarget -Force | ForEach-Object {
        if ($_.Name -ieq '.client-config.json') { return }   # keep the local onboarding record
        Move-Item -LiteralPath $_.FullName -Destination (Join-Path $ProjectDir $_.Name) -Force
    }
}
finally {
    if (Test-Path -LiteralPath $tmpParent) { Remove-Item -Recurse -Force $tmpParent }
}

# The cloned repo's .gitignore (if any) now governs; make sure the onboarding record stays ignored.
Add-MkGitIgnoreEntry -ProjectDir $ProjectDir -Entries @('.client-config.json') | Out-Null

# Normalize the repo URL for the record.
if ($Repo -match '^(https?://|git@)') { $repoUrl = $Repo } else { $repoUrl = "https://github.com/$Repo" }

$writeConfig = Join-Path $PSScriptRoot '..\..\client-config-write\scripts\write-config.ps1'
& powershell -NoProfile -ExecutionPolicy Bypass -File $writeConfig -ProjectDir $ProjectDir -GithubRepoUrl $repoUrl -GithubCreatedNew 'false'
if ($LASTEXITCODE -ne 0) { Write-MkWarn "Cloned successfully but updating .client-config.json failed (exit $LASTEXITCODE)." }

Write-MkInfo "Cloned $Repo into $ProjectDir and recorded it."
exit 0
