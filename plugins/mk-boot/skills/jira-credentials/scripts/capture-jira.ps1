<#
.SYNOPSIS
    Capture Jira (Atlassian) credentials and store them in .client-config.json.
.DESCRIPTION
    Stores site URL, account email, API token, and optional project key. Does NOT call any external
    service and does NOT register the MCP server (that is jira-mcp-register). Credentials are plaintext,
    local-only, and gitignored.
.NOTES
    Get an API token at: https://id.atlassian.com/manage-profile/security/api-tokens
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Site,        # e.g. https://yourcompany.atlassian.net
    [Parameter(Mandatory = $true)][string]$Email,
    [Parameter(Mandatory = $true)][string]$ApiToken,
    [string]$ProjectKey = '',
    [switch]$Force,                                      # overwrite an existing token without prompting
    [string]$ProjectDir = (Get-Location).Path
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\scripts\mkboot-lib.ps1"

$siteTrim = $Site.Trim()
if ($siteTrim -notmatch '^https?://') {
    Write-MkError "Jira site must be a URL, e.g. https://yourcompany.atlassian.net"
    exit 2
}

try { $existing = Read-MkConfig -ProjectDir $ProjectDir } catch { Write-MkError $_.Exception.Message; exit 2 }
if ($existing -and -not [string]::IsNullOrWhiteSpace([string]$existing.jira.apiToken) -and -not $Force) {
    Write-MkWarn "A Jira API token is already stored for this project. Re-run with -Force to overwrite. Leaving it unchanged."
    exit 0
}

$writeConfig = Join-Path $PSScriptRoot '..\..\client-config-write\scripts\write-config.ps1'
$cfgArgs = @('-ProjectDir', $ProjectDir, '-JiraSite', $siteTrim, '-JiraEmail', $Email, '-JiraApiToken', $ApiToken)
if (-not [string]::IsNullOrWhiteSpace($ProjectKey)) { $cfgArgs += @('-JiraProjectKey', $ProjectKey) }
& powershell -NoProfile -ExecutionPolicy Bypass -File $writeConfig @cfgArgs
if ($LASTEXITCODE -ne 0) { Write-MkError "Failed to store Jira credentials (exit $LASTEXITCODE)."; exit $LASTEXITCODE }

Write-MkInfo "Stored Jira credentials for $siteTrim (email: $Email). Plaintext, local only, gitignored."
Write-MkInfo "Next: register the Atlassian MCP server with the jira-mcp-register skill."
exit 0
