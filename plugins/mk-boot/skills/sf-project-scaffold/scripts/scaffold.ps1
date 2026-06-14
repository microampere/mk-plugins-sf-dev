<#
.SYNOPSIS
    Scaffold a new Salesforce DX project in-place using the modern `sf` CLI (defaults, no custom template).
.DESCRIPTION
    Generates a standard SFDX project into a temp directory, then moves the files into the *current*
    project folder so the user's intended root is not nested under an extra subfolder. A .gitignore
    produced by `sf` is merged with any existing one rather than clobbered, and .client-config.json is
    never touched.
.NOTES
    Uses `sf` only (never the deprecated `sfdx`). Does not install the CLI — surfaces a clear error if missing.
#>
[CmdletBinding()]
param(
    [string]$ProjectDir = (Get-Location).Path,
    [string]$Name        # defaults to the current folder's name
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\scripts\mkboot-lib.ps1"

if ([string]::IsNullOrWhiteSpace($Name)) { $Name = Split-Path -Path $ProjectDir -Leaf }

if (-not (Test-MkCommand 'sf')) {
    Write-MkError "The Salesforce CLI ('sf') is not on PATH. Install it, then re-run."
    Write-MkError "  npm install -g @salesforce/cli    (or see https://developer.salesforce.com/tools/salesforcecli)"
    exit 3
}

# Idempotency: an SFDX project is already present.
if (Test-Path -LiteralPath (Join-Path $ProjectDir 'sfdx-project.json')) {
    Write-MkInfo "sfdx-project.json already exists - project is already initialized. Skipping scaffold."
    exit 0
}

$tmpParent = Join-Path ([System.IO.Path]::GetTempPath()) ("mkboot_scaffold_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmpParent | Out-Null
try {
    Write-MkInfo "Running: sf project generate --name `"$Name`" --template standard"
    & sf project generate --name $Name --template standard --output-dir $tmpParent
    if ($LASTEXITCODE -ne 0) {
        Write-MkError "sf project generate failed (exit $LASTEXITCODE). Nothing was written to $ProjectDir."
        exit $LASTEXITCODE
    }

    # `sf` creates <output-dir>\<name>; fall back to the output-dir itself if a version differs.
    $generated = Join-Path $tmpParent $Name
    if (-not (Test-Path -LiteralPath $generated)) { $generated = $tmpParent }

    Get-ChildItem -LiteralPath $generated -Force | ForEach-Object {
        $target = Join-Path $ProjectDir $_.Name
        if ($_.Name -ieq '.gitignore' -and (Test-Path -LiteralPath $target)) {
            # Merge sf's ignore patterns into the existing .gitignore instead of overwriting.
            Add-MkGitIgnoreEntry -ProjectDir $ProjectDir -Entries @(Get-Content -LiteralPath $_.FullName) | Out-Null
        }
        elseif ($_.Name -ieq '.client-config.json') {
            # Never overwrite the onboarding record (sf won't generate this; guard anyway).
        }
        else {
            Move-Item -LiteralPath $_.FullName -Destination $target -Force
        }
    }
}
finally {
    if (Test-Path -LiteralPath $tmpParent) { Remove-Item -Recurse -Force $tmpParent }
}

# Make sure the onboarding record stays gitignored even when scaffold runs first.
Add-MkGitIgnoreEntry -ProjectDir $ProjectDir -Entries @('.client-config.json') | Out-Null

Write-MkInfo "Scaffolded Salesforce project '$Name' into $ProjectDir"
Write-MkInfo "Created: sfdx-project.json, force-app/, .forceignore, config/ (per sf defaults)"
exit 0
