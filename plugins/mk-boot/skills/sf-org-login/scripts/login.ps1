<#
.SYNOPSIS
    Authenticate the `sf` CLI to a Salesforce org via web login, assign an alias, and record it in .client-config.json.
.DESCRIPTION
    Runs `sf org login web --alias <alias>` (the standard browser flow), optionally sets it as the default
    org, confirms the connection with `sf org display`, and writes the org into the onboarding record.
    Re-runnable to add more orgs (e.g. a UAT org) later in an engagement.
.NOTES
    Uses `sf` only. Does not install the CLI. The browser opens on the user's machine; this script ends
    at successful authentication + alias assignment (opening orgs later is `sf org open`).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Alias,
    [switch]$SetDefault,
    [switch]$Force,                # re-authenticate even if the alias already exists
    [string]$Environment = '',     # dev|uat|prod... recorded in config (optional)
    [string]$ProjectDir = (Get-Location).Path
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\scripts\mkboot-lib.ps1"

if (-not (Test-MkCommand 'sf')) {
    Write-MkError "The Salesforce CLI ('sf') is not on PATH. Install it, then re-run."
    Write-MkError "  npm install -g @salesforce/cli    (or see https://developer.salesforce.com/tools/salesforcecli)"
    exit 3
}

# Idempotency: is this alias already authenticated?
$alreadyAuthed = $false
try {
    $orgListJson = & sf org list --json 2>$null
    if ($LASTEXITCODE -eq 0 -and $orgListJson) {
        $parsed = $orgListJson | ConvertFrom-Json
        foreach ($bucket in @('nonScratchOrgs', 'scratchOrgs', 'sandboxes', 'devHubs', 'other')) {
            $list = $parsed.result.$bucket
            if ($list) {
                foreach ($o in @($list)) {
                    if ($o.alias -contains $Alias) { $alreadyAuthed = $true; break }
                }
            }
            if ($alreadyAuthed) { break }
        }
    }
} catch { }

if ($alreadyAuthed -and -not $Force) {
    Write-MkInfo "Alias '$Alias' is already authenticated. Pass -Force to re-authenticate. Skipping login."
}
else {
    $loginArgs = @('org', 'login', 'web', '--alias', $Alias)
    if ($SetDefault) { $loginArgs += '--set-default' }
    Write-MkInfo "A browser window will open for: sf $($loginArgs -join ' ')"
    & sf @loginArgs
    if ($LASTEXITCODE -ne 0) {
        Write-MkError "sf org login web failed (exit $LASTEXITCODE). The org was NOT recorded. Re-run after resolving the auth issue."
        exit $LASTEXITCODE
    }
}

# Confirm the connection and capture the username.
$username = ''
try {
    $displayJson = & sf org display --target-org $Alias --json 2>$null
    if ($LASTEXITCODE -eq 0 -and $displayJson) {
        $username = [string]($displayJson | ConvertFrom-Json).result.username
    }
} catch { }

if ([string]::IsNullOrWhiteSpace($username)) {
    Write-MkWarn "Could not confirm the org with 'sf org display --target-org $Alias'. Recording the alias anyway."
}

# Record the org via client-config-write (run in a child process so its `exit` doesn't end this script).
$writeConfig = Join-Path $PSScriptRoot '..\..\client-config-write\scripts\write-config.ps1'
$cfgArgs = @('-ProjectDir', $ProjectDir, '-OrgAlias', $Alias)
if ($username)    { $cfgArgs += @('-OrgUsername', $username) }
if ($Environment) { $cfgArgs += @('-OrgEnvironment', $Environment) }
if ($SetDefault)  { $cfgArgs += @('-OrgIsDefault', 'true') }
& powershell -NoProfile -ExecutionPolicy Bypass -File $writeConfig @cfgArgs
if ($LASTEXITCODE -ne 0) { Write-MkWarn "Org authenticated but updating .client-config.json failed (exit $LASTEXITCODE)." }

$asUser = if ($username) { " as $username" } else { '' }
Write-MkInfo "Org '$Alias' authenticated$asUser and recorded."
Write-MkInfo "Open it later with:  sf org open --target-org $Alias"
exit 0
