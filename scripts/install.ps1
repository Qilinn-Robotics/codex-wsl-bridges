[CmdletBinding()]
param(
    [string]$DestinationRoot = (Join-Path $env:USERPROFILE ".codex\skills"),

    [string[]]$Skills = @("use-wsl-bash", "publish-wsl-preview"),

    [switch]$Force
)

$ErrorActionPreference = "Stop"

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$skillsRoot = Join-Path $repositoryRoot "skills"

New-Item -ItemType Directory -Force -Path $DestinationRoot | Out-Null
$resolvedDestinationRoot = [IO.Path]::GetFullPath($DestinationRoot).TrimEnd("\")
$selectedSkills = @(
    $Skills |
        ForEach-Object { $_ -split ',' } |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ }
)

foreach ($skillName in $selectedSkills) {
    if ($skillName -notmatch '^[a-z0-9-]+$') {
        throw "Invalid skill name: $skillName"
    }

    $source = Join-Path $skillsRoot $skillName
    $destination = Join-Path $resolvedDestinationRoot $skillName

    if (-not (Test-Path -LiteralPath $source -PathType Container)) {
        throw "Skill source directory is missing: $source"
    }

    if (Test-Path -LiteralPath $destination) {
        if (-not $Force) {
            Write-Host "Skipped existing $skillName -> $destination"
            continue
        }

        $resolvedDestination = [IO.Path]::GetFullPath($destination)
        if (-not $resolvedDestination.StartsWith($resolvedDestinationRoot + "\", [StringComparison]::OrdinalIgnoreCase)) {
            throw "Refusing to remove a path outside the destination root: $resolvedDestination"
        }
        Remove-Item -LiteralPath $resolvedDestination -Recurse -Force
    }

    Copy-Item -LiteralPath $source -Destination $destination -Recurse
    Write-Host "Installed $skillName -> $destination"
}

Write-Host "Restart Codex Desktop to load the installed skills."
