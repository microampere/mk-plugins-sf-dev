<#
.SYNOPSIS
    Create and incrementally update a client project's .client-config.json (and keep it gitignored).
.DESCRIPTION
    The single source of truth for "what mk-boot has set up so far" in a client folder.
    Pass only the fields you want to change; everything else is preserved. Re-runnable and idempotent.
    Schema follows mk-boot-design.md section 5.1. Credentials are stored in plaintext, local-only,
    and the file is never committed (it is added to .gitignore on first write).
.NOTES
    All other mk-boot skills call this script after completing their step.
#>
[CmdletBinding()]
param(
    [string]$ProjectDir = (Get-Location).Path,

    # No-op convenience flag: ensures the file + .gitignore exist even when no other field is supplied.
    [switch]$Init,

    [string]$ClientName,
    [ValidateSet('client', 'personal')][string]$ProjectType,

    # Salesforce org upsert (matched/deduped by alias). Provide -OrgAlias to add or update one org.
    [string]$OrgAlias,
    [string]$OrgUsername,
    [string]$OrgEnvironment,
    [string]$OrgIsDefault,         # true|false — when true, clears isDefault on all other orgs

    [string]$GithubRepoUrl,
    [string]$GithubVisibility,
    [string]$GithubCreatedNew,     # true|false

    [string]$JiraSite,
    [string]$JiraEmail,
    [string]$JiraApiToken,
    [string]$JiraProjectKey,
    [string]$JiraMcpRegistered,    # true|false

    [string]$NotebookEnabled,      # true|false
    [string]$NotebookId,
    [string]$NotebookMcpRegistered # true|false
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\scripts\mkboot-lib.ps1"

if (-not (Test-Path -LiteralPath $ProjectDir)) {
    Write-MkError "Project directory not found: $ProjectDir"
    exit 2
}

try {
    $existing = Read-MkConfig -ProjectDir $ProjectDir
} catch {
    Write-MkError $_.Exception.Message
    exit 2
}

$nowUtc = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')

# Resolution rule for every field below: use the supplied parameter if it was passed,
# otherwise keep the existing value, otherwise fall back to a default. Assigning an `if`
# expression to a variable is well-supported in PowerShell 5.1; property reads on a missing
# section return $null (no Set-StrictMode), so $existing.jira.site is safe even when absent.

# ---- Top-level scalars -------------------------------------------------------
$clientName  = if ($PSBoundParameters.ContainsKey('ClientName'))  { $ClientName }  elseif ($existing) { [string]$existing.clientName } else { '' }
$projectType = if ($PSBoundParameters.ContainsKey('ProjectType')) { $ProjectType } elseif ($existing -and $existing.projectType) { [string]$existing.projectType } else { 'client' }
$createdAt   = if ($existing -and $existing.createdAt) { [string]$existing.createdAt } else { $nowUtc }

# ---- Salesforce orgs (carry forward, then upsert the supplied one) -----------
$orgs = New-Object System.Collections.Generic.List[object]
if ($existing -and $existing.salesforce -and $existing.salesforce.orgs) {
    foreach ($o in @($existing.salesforce.orgs)) {
        $orgs.Add([ordered]@{
            alias       = [string]$o.alias
            username    = [string]$o.username
            isDefault   = (ConvertTo-MkBool $o.isDefault $false)
            environment = [string]$o.environment
        })
    }
}
if ($PSBoundParameters.ContainsKey('OrgAlias') -and -not [string]::IsNullOrWhiteSpace($OrgAlias)) {
    $match = $null
    foreach ($o in $orgs) { if ($o.alias -eq $OrgAlias) { $match = $o; break } }
    if ($null -eq $match) {
        $match = [ordered]@{ alias = $OrgAlias; username = ''; isDefault = $false; environment = '' }
        $orgs.Add($match)
    }
    if ($PSBoundParameters.ContainsKey('OrgUsername'))    { $match.username = $OrgUsername }
    if ($PSBoundParameters.ContainsKey('OrgEnvironment')) { $match.environment = $OrgEnvironment }
    if ($PSBoundParameters.ContainsKey('OrgIsDefault')) {
        $isDef = ConvertTo-MkBool $OrgIsDefault $false
        if ($isDef) { foreach ($o in $orgs) { $o.isDefault = $false } }
        $match.isDefault = $isDef
    }
}

# ---- GitHub ------------------------------------------------------------------
$ghRepoUrl    = if ($PSBoundParameters.ContainsKey('GithubRepoUrl'))    { $GithubRepoUrl }    elseif ($existing) { [string]$existing.github.repoUrl }    else { '' }
$ghVisibility = if ($PSBoundParameters.ContainsKey('GithubVisibility')) { $GithubVisibility } elseif ($existing) { [string]$existing.github.visibility } else { '' }
$ghCreatedNew = if ($PSBoundParameters.ContainsKey('GithubCreatedNew')) { ConvertTo-MkBool $GithubCreatedNew $false } elseif ($existing) { ConvertTo-MkBool $existing.github.createdNew $false } else { $false }
$github = [ordered]@{ repoUrl = $ghRepoUrl; visibility = $ghVisibility; createdNew = $ghCreatedNew }

# ---- Jira --------------------------------------------------------------------
$jSite  = if ($PSBoundParameters.ContainsKey('JiraSite'))       { $JiraSite }       elseif ($existing) { [string]$existing.jira.site }       else { '' }
$jEmail = if ($PSBoundParameters.ContainsKey('JiraEmail'))      { $JiraEmail }      elseif ($existing) { [string]$existing.jira.email }      else { '' }
$jToken = if ($PSBoundParameters.ContainsKey('JiraApiToken'))   { $JiraApiToken }   elseif ($existing) { [string]$existing.jira.apiToken }   else { '' }
$jKey   = if ($PSBoundParameters.ContainsKey('JiraProjectKey')) { $JiraProjectKey } elseif ($existing) { [string]$existing.jira.projectKey } else { '' }
$jMcp   = if ($PSBoundParameters.ContainsKey('JiraMcpRegistered')) { ConvertTo-MkBool $JiraMcpRegistered $false } elseif ($existing) { ConvertTo-MkBool $existing.jira.mcpRegistered $false } else { $false }
$jira = [ordered]@{ site = $jSite; email = $jEmail; apiToken = $jToken; projectKey = $jKey; mcpRegistered = $jMcp }

# ---- NotebookLM --------------------------------------------------------------
$nEnabled = if ($PSBoundParameters.ContainsKey('NotebookEnabled'))       { ConvertTo-MkBool $NotebookEnabled $false }       elseif ($existing) { ConvertTo-MkBool $existing.notebookLM.enabled $false }       else { $false }
$nId      = if ($PSBoundParameters.ContainsKey('NotebookId'))            { $NotebookId }                                    elseif ($existing) { [string]$existing.notebookLM.notebookId }                   else { '' }
$nMcp     = if ($PSBoundParameters.ContainsKey('NotebookMcpRegistered')) { ConvertTo-MkBool $NotebookMcpRegistered $false } elseif ($existing) { ConvertTo-MkBool $existing.notebookLM.mcpRegistered $false } else { $false }
$notebookLM = [ordered]@{ enabled = $nEnabled; notebookId = $nId; mcpRegistered = $nMcp }

# ---- Assemble & persist ------------------------------------------------------
$config = [ordered]@{
    clientName  = $clientName
    projectType = $projectType
    createdAt   = $createdAt
    salesforce  = [ordered]@{ orgs = @($orgs.ToArray()) }
    github      = $github
    jira        = $jira
    notebookLM  = $notebookLM
}

try {
    $gitignoreChanged = Add-MkGitIgnoreEntry -ProjectDir $ProjectDir -Entries @('.client-config.json')
    $saved = Save-MkConfig -Config $config -ProjectDir $ProjectDir
} catch {
    Write-MkError "Failed to write config: $($_.Exception.Message)"
    exit 2
}

$verb = if ($existing) { 'Updated' } else { 'Created' }
Write-MkInfo "$verb $saved"
if ($gitignoreChanged) { Write-MkInfo 'Ensured .client-config.json is listed in .gitignore' }
$defaultAlias = ($orgs | Where-Object { $_.isDefault } | ForEach-Object { $_.alias }) -join ','
Write-MkInfo ("Salesforce orgs: {0} | default: {1}" -f $orgs.Count, $defaultAlias)
exit 0
