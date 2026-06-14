<#
.SYNOPSIS
    Register the Atlassian (Rovo) Remote MCP Server with Claude Code using API-token (Basic) auth.
.DESCRIPTION
    Reads Jira email + API token from .client-config.json, builds a Basic auth header
    (base64 of "email:token"), and registers the remote HTTP MCP server with `claude mcp add`.
    Marks jira.mcpRegistered = true on success.

    SCOPE: registered at `local` scope on purpose. Local scope stores the server (and the token in
    its header) in ~/.claude.json keyed to THIS project path - per-project, private, and NEVER written
    into the repo. Using `project` scope would write the token into a committable .mcp.json, which we
    deliberately avoid. Change -Scope only if you understand that trade-off.

.NOTES
    BUILD-TIME VERIFICATION (per mk-boot-design.md): Atlassian's MCP endpoint/auth has changed over
    time. As of mid-2026 the remote endpoint is https://mcp.atlassian.com/v1/mcp with Basic auth for a
    personal API token (the /sse endpoint is being retired ~30 Jun 2026). Confirm the current values at
    https://support.atlassian.com/atlassian-rovo-mcp-server/ and update the variables below if needed.
#>
[CmdletBinding()]
param(
    [string]$ProjectDir = (Get-Location).Path,
    [string]$ServerName = 'atlassian',
    [ValidateSet('local', 'project', 'user')][string]$Scope = 'local',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\scripts\mkboot-lib.ps1"

# ---- Atlassian Rovo MCP Server (verify at build time; see .NOTES) ----
$AtlassianMcpUrl = 'https://mcp.atlassian.com/v1/mcp'

if (-not (Test-MkCommand 'claude')) {
    Write-MkError "The 'claude' CLI is not on PATH. Run this from a Claude Code environment (or install the CLI), then re-run."
    exit 3
}

try { $cfg = Read-MkConfig -ProjectDir $ProjectDir } catch { Write-MkError $_.Exception.Message; exit 2 }
$email = [string]$cfg.jira.email
$token = [string]$cfg.jira.apiToken
if ([string]::IsNullOrWhiteSpace($email) -or [string]::IsNullOrWhiteSpace($token)) {
    Write-MkError "Jira email + API token not found in .client-config.json. Run the jira-credentials skill first."
    exit 2
}

# Idempotency: already registered?
$already = $false
try {
    $list = & claude mcp list 2>$null
    if ($LASTEXITCODE -eq 0 -and ($list -join "`n") -match [regex]::Escape($ServerName)) { $already = $true }
} catch { }

if ($already -and -not $Force) {
    Write-MkInfo "MCP server '$ServerName' is already registered. Use -Force to re-register. Skipping."
}
else {
    if ($already -and $Force) { & claude mcp remove $ServerName 2>$null | Out-Null }

    $pair = '{0}:{1}' -f $email, $token
    $b64  = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($pair))
    $authHeader = "Authorization: Basic $b64"

    Write-MkInfo "Registering Atlassian MCP server '$ServerName' (transport: http, scope: $Scope)..."
    & claude mcp add --transport http --scope $Scope $ServerName $AtlassianMcpUrl --header $authHeader
    if ($LASTEXITCODE -ne 0) {
        Write-MkError "claude mcp add failed (exit $LASTEXITCODE). Jira MCP not registered."
        exit $LASTEXITCODE
    }
}

# Mark the config flag.
$writeConfig = Join-Path $PSScriptRoot '..\..\client-config-write\scripts\write-config.ps1'
& powershell -NoProfile -ExecutionPolicy Bypass -File $writeConfig -ProjectDir $ProjectDir -JiraMcpRegistered 'true'
if ($LASTEXITCODE -ne 0) { Write-MkWarn "Registered MCP but updating .client-config.json failed (exit $LASTEXITCODE)." }

Write-MkInfo "Atlassian MCP ready (covers Jira + Confluence). Verify in Claude Code with: /mcp"
exit 0
