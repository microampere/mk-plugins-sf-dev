<#
.SYNOPSIS
    Register a community NotebookLM MCP server with Claude Code for this project.
.DESCRIPTION
    Registers a stdio MCP server (run via npx) so Claude Code can query the client's NotebookLM.
    Marks notebookLM.enabled = true and notebookLM.mcpRegistered = true. First use requires a one-time
    interactive Google login in the browser, which this script cannot perform.

    SCOPE: registered at `local` scope (stored in ~/.claude.json keyed to this project path) - per-project
    and not written into the repo, consistent with the Jira MCP registration.

.NOTES
    NotebookLM has no official API, so this relies on a community MCP server. That ecosystem moves fast.
    The server choice is centralized in the two variables below so swapping forks is a one-line change.
#>
[CmdletBinding()]
param(
    [string]$ProjectDir = (Get-Location).Path,
    [string]$ServerName = 'notebooklm',
    [ValidateSet('local', 'project', 'user')][string]$Scope = 'local',
    [string]$NotebookId = '',
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\scripts\mkboot-lib.ps1"

# =====================================================================================================
# NotebookLM MCP server choice - CENTRALIZED. Verify the best-maintained fork at build time and edit
# here only. Known forks: roomi-fields, PleasePrompto, Pantheon-Security (secure), julianoczkowski, ...
# Default: roomi-fields/notebooklm-mcp via npx  (npm package: @roomi-fields/notebooklm-mcp)
$NlmCommand = 'npx'
$NlmArgs    = @('-y', '@roomi-fields/notebooklm-mcp')
# =====================================================================================================

if (-not (Test-MkCommand 'claude')) {
    Write-MkError "The 'claude' CLI is not on PATH. Run this from a Claude Code environment (or install the CLI), then re-run."
    exit 3
}
if (-not (Test-MkCommand 'npx')) {
    Write-MkWarn "'npx' (Node.js >= 18) was not found on PATH. The server will register but won't start until Node.js is installed."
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
    Write-MkInfo "Registering NotebookLM MCP server '$ServerName' (transport: stdio, scope: $Scope)..."
    & claude mcp add --transport stdio --scope $Scope $ServerName -- $NlmCommand @NlmArgs
    if ($LASTEXITCODE -ne 0) {
        Write-MkError "claude mcp add failed (exit $LASTEXITCODE). NotebookLM MCP not registered."
        exit $LASTEXITCODE
    }
}

# Update the config record.
$writeConfig = Join-Path $PSScriptRoot '..\..\client-config-write\scripts\write-config.ps1'
$cfgArgs = @('-ProjectDir', $ProjectDir, '-NotebookEnabled', 'true', '-NotebookMcpRegistered', 'true')
if (-not [string]::IsNullOrWhiteSpace($NotebookId)) { $cfgArgs += @('-NotebookId', $NotebookId) }
& powershell -NoProfile -ExecutionPolicy Bypass -File $writeConfig @cfgArgs
if ($LASTEXITCODE -ne 0) { Write-MkWarn "Registered MCP but updating .client-config.json failed (exit $LASTEXITCODE)." }

Write-MkWarn "ONE-TIME STEP: first use needs a Google login. In Claude Code, say 'Log me in to NotebookLM' and complete the browser sign-in. This script cannot do that for you."
Write-MkInfo "Verify in Claude Code with: /mcp"
exit 0
