# mkboot-lib.ps1 — shared helpers for all mk-boot skill scripts.
#
# Dot-source it from a skill script (scripts live three levels under the plugin root):
#     . "$PSScriptRoot\..\..\..\scripts\mkboot-lib.ps1"
#
# Compatible with Windows PowerShell 5.1 and PowerShell 7+. Keep it dependency-free:
# skill scripts may be run individually, and the whole plugin is copied as one unit.

Set-Variable -Name MkConfigFileName -Value '.client-config.json' -Scope Script -Force

function Write-MkInfo  { param([Parameter(Mandatory = $true)][string]$Message) Write-Host "[mk-boot] $Message" }
function Write-MkWarn  { param([Parameter(Mandatory = $true)][string]$Message) Write-Host "[mk-boot][warn] $Message"  -ForegroundColor Yellow }
function Write-MkError { param([Parameter(Mandatory = $true)][string]$Message) Write-Host "[mk-boot][error] $Message" -ForegroundColor Red }

# True when an executable/command is resolvable on PATH (e.g. sf, gh, git, claude, npx).
function Test-MkCommand {
    param([Parameter(Mandatory = $true)][string]$Name)
    $cmd = Get-Command -Name $Name -ErrorAction SilentlyContinue
    return ($null -ne $cmd)
}

# Coerce assorted truthy/falsey inputs (bool, "true"/"false", "1"/"0", "yes"/"no") to [bool].
function ConvertTo-MkBool {
    param($Value, [bool]$Default = $false)
    if ($null -eq $Value) { return $Default }
    if ($Value -is [bool]) { return $Value }
    $s = "$Value".Trim().ToLowerInvariant()
    if ($s -in @('true', '1', 'yes', 'y'))      { return $true }
    if ($s -in @('false', '0', 'no', 'n', ''))  { return $false }
    return $Default
}

function Get-MkConfigPath {
    param([string]$ProjectDir = (Get-Location).Path)
    return (Join-Path -Path $ProjectDir -ChildPath $script:MkConfigFileName)
}

# Returns the parsed config as a PSCustomObject, or $null when the file is absent/empty.
# On malformed JSON: backs the file up to <file>.bak and throws (never silently overwrites).
function Read-MkConfig {
    param([string]$ProjectDir = (Get-Location).Path)
    $path = Get-MkConfigPath -ProjectDir $ProjectDir
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    $raw = Get-Content -LiteralPath $path -Raw -ErrorAction Stop
    if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
    try {
        return ($raw | ConvertFrom-Json -ErrorAction Stop)
    } catch {
        $bak = "$path.bak"
        Copy-Item -LiteralPath $path -Destination $bak -Force
        throw "Existing $script:MkConfigFileName is not valid JSON. Backed it up to '$bak' rather than overwriting. Parse error: $($_.Exception.Message)"
    }
}

# Serializes $Config to pretty JSON and writes it as UTF-8 *without* a BOM (BOMs upset git diffs / some JSON readers).
function Save-MkConfig {
    param(
        [Parameter(Mandatory = $true)]$Config,
        [string]$ProjectDir = (Get-Location).Path
    )
    $path = Get-MkConfigPath -ProjectDir $ProjectDir
    $json = $Config | ConvertTo-Json -Depth 12
    $enc  = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($path, $json, $enc)
    return $path
}

# Ensures each entry exists as its own line in <ProjectDir>\.gitignore (creating the file if needed).
# Idempotent: only missing lines are appended, under a single "# Added by mk-boot" header.
# Returns $true if anything was written, $false if every entry was already present.
function Add-MkGitIgnoreEntry {
    param(
        [string]$ProjectDir = (Get-Location).Path,
        [Parameter(Mandatory = $true)][string[]]$Entries
    )
    $path = Join-Path -Path $ProjectDir -ChildPath '.gitignore'
    $existing = @()
    if (Test-Path -LiteralPath $path) { $existing = @(Get-Content -LiteralPath $path) }
    $existingTrimmed = @($existing | ForEach-Object { $_.Trim() })

    $toAdd = @()
    foreach ($e in $Entries) {
        if ($existingTrimmed -notcontains $e.Trim()) { $toAdd += $e }
    }
    if ($toAdd.Count -eq 0) { return $false }

    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($l in $existing) { $lines.Add($l) }
    if ($lines.Count -gt 0 -and -not [string]::IsNullOrWhiteSpace($lines[$lines.Count - 1])) { $lines.Add('') }
    $lines.Add('# Added by mk-boot')
    foreach ($e in $toAdd) { $lines.Add($e) }

    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($path, (($lines -join "`r`n") + "`r`n"), $enc)
    return $true
}
