[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)]
    [string]$Source,

    [string]$Distro = $env:CODEX_WSL_DISTRO,

    [string[]]$PreferredDriveLetters = @("W", "V", "U", "T", "S"),

    [switch]$ForceCopy,

    [string]$CopyDestination
)

$ErrorActionPreference = "Stop"

function Get-WslDistribution {
    param([string]$Requested)

    if (-not [string]::IsNullOrWhiteSpace($Requested)) {
        return $Requested
    }

    $rawNames = @(& wsl.exe -l -q 2>$null)
    if ($LASTEXITCODE -ne 0) {
        throw "Unable to list WSL distributions."
    }

    $names = @(
        $rawNames |
            ForEach-Object { ($_ -replace "`0", "").Trim() } |
            Where-Object { $_ -and $_ -notlike "docker-desktop*" }
    )

    if ($names.Count -eq 0) {
        throw "No usable WSL distribution was found. Pass -Distro explicitly."
    }

    return $names[0]
}

function Get-MediaMarkdown {
    param(
        [string]$Path,
        [string]$Name
    )

    $extension = [IO.Path]::GetExtension($Path).ToLowerInvariant()
    $imageExtensions = @(".png", ".jpg", ".jpeg", ".gif", ".webp", ".bmp", ".svg")
    if ($imageExtensions -contains $extension) {
        return "![$Name]($Path)"
    }
    return "[$Name]($Path)"
}

function Convert-ToMarkdownPath {
    param([string]$Path)
    return ($Path -replace "\\", "/")
}

function Get-WslSourceInfo {
    param(
        [string]$InputPath,
        [string]$RequestedDistro
    )

    if ($InputPath -match '^\\\\wsl(?:\.localhost|\$)\\([^\\]+)\\(.*)$') {
        return [pscustomobject]@{
            Kind = "wsl"
            Distro = $Matches[1]
            LinuxPath = "/" + ($Matches[2] -replace "\\", "/")
            WindowsPath = $InputPath
        }
    }

    if ($InputPath -match '^/') {
        $resolvedDistro = Get-WslDistribution -Requested $RequestedDistro
        return [pscustomobject]@{
            Kind = "wsl"
            Distro = $resolvedDistro
            LinuxPath = $InputPath
            WindowsPath = "\\wsl.localhost\$resolvedDistro" + ($InputPath -replace "/", "\")
        }
    }

    if ($InputPath -match '^[A-Za-z]:[\\/]' -or $InputPath -match '^\\\\') {
        return [pscustomobject]@{
            Kind = "windows"
            Distro = $null
            LinuxPath = $null
            WindowsPath = $InputPath
        }
    }

    throw "Source must be an absolute WSL, UNC, or Windows path: $InputPath"
}

function Find-OrCreateWslDrive {
    param(
        [string]$Distribution,
        [string[]]$Letters
    )

    $uncRoot = "\\wsl.localhost\$Distribution"
    $normalizedRoot = $uncRoot.TrimEnd("\")

    foreach ($drive in @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
        if ($drive.DisplayRoot -and $drive.DisplayRoot.TrimEnd("\") -ieq $normalizedRoot) {
            return [pscustomobject]@{ Letter = $drive.Name; Created = $false; Root = $uncRoot }
        }
    }

    foreach ($candidate in $Letters) {
        $letter = $candidate.TrimEnd(":").ToUpperInvariant()
        if ($letter -notmatch '^[A-Z]$') {
            continue
        }

        $existing = Get-PSDrive -Name $letter -ErrorAction SilentlyContinue
        if ($existing) {
            continue
        }

        & net.exe use "$letter`:" $uncRoot /persistent:no | Out-Null
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath "$letter`:\")) {
            return [pscustomobject]@{ Letter = $letter; Created = $true; Root = $uncRoot }
        }
    }

    return $null
}

function Get-CopyDestination {
    param([string]$RequestedDestination)

    if (-not [string]::IsNullOrWhiteSpace($RequestedDestination)) {
        return $RequestedDestination
    }

    $threadId = $env:CODEX_THREAD_ID
    $visualizationRoot = Join-Path $env:USERPROFILE ".codex\visualizations"
    if ($threadId -and (Test-Path -LiteralPath $visualizationRoot)) {
        $matches = @(
            Get-ChildItem -LiteralPath $visualizationRoot -Directory -Recurse -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -eq $threadId } |
                Sort-Object LastWriteTime -Descending
        )
        if ($matches.Count -gt 0) {
            return $matches[0].FullName
        }
    }

    $fallbackId = if ($threadId) { $threadId } else { "manual" }
    $tempRoot = if ($env:TEMP) { $env:TEMP } else { [IO.Path]::GetTempPath() }
    return Join-Path $tempRoot "codex-wsl-previews\$fallbackId"
}

$info = Get-WslSourceInfo -InputPath $Source -RequestedDistro $Distro
if (-not (Test-Path -LiteralPath $info.WindowsPath -PathType Leaf)) {
    throw "Source file does not exist or is not readable from Windows: $($info.WindowsPath)"
}

$displayName = [IO.Path]::GetFileName($info.WindowsPath)

if ($info.Kind -eq "windows" -and -not $ForceCopy) {
    $markdownPath = Convert-ToMarkdownPath -Path ([IO.Path]::GetFullPath($info.WindowsPath))
    [pscustomobject]@{
        mode = "windows-direct"
        source = $Source
        distro = $null
        windows_path = $markdownPath
        markdown_path = $markdownPath
        markdown = Get-MediaMarkdown -Path $markdownPath -Name $displayName
        copied = $false
        drive = $null
        mapping_created = $false
    } | ConvertTo-Json -Compress
    exit 0
}

if ($info.Kind -eq "wsl" -and -not $ForceCopy) {
    $mapping = Find-OrCreateWslDrive -Distribution $info.Distro -Letters $PreferredDriveLetters
    if ($mapping) {
        $mappedWindowsPath = "$($mapping.Letter):" + ($info.LinuxPath -replace "/", "\")
        if (Test-Path -LiteralPath $mappedWindowsPath -PathType Leaf) {
            $markdownPath = Convert-ToMarkdownPath -Path $mappedWindowsPath
            [pscustomobject]@{
                mode = "mapped-drive"
                source = $Source
                distro = $info.Distro
                windows_path = $markdownPath
                markdown_path = $markdownPath
                markdown = Get-MediaMarkdown -Path $markdownPath -Name $displayName
                copied = $false
                drive = "$($mapping.Letter):"
                mapping_created = $mapping.Created
            } | ConvertTo-Json -Compress
            exit 0
        }
    }
}

$destinationRoot = Get-CopyDestination -RequestedDestination $CopyDestination
New-Item -ItemType Directory -Force -Path $destinationRoot | Out-Null

$hash = (Get-FileHash -LiteralPath $info.WindowsPath -Algorithm SHA256).Hash.ToLowerInvariant()
$extension = [IO.Path]::GetExtension($displayName).ToLowerInvariant()
$stem = [IO.Path]::GetFileNameWithoutExtension($displayName) -replace '[^A-Za-z0-9._-]', '-'
if ([string]::IsNullOrWhiteSpace($stem)) {
    $stem = "artifact"
}
$destinationName = "$stem-$($hash.Substring(0, 12))$extension"
$destinationPath = Join-Path $destinationRoot $destinationName
Copy-Item -LiteralPath $info.WindowsPath -Destination $destinationPath -Force

$markdownPath = Convert-ToMarkdownPath -Path ([IO.Path]::GetFullPath($destinationPath))
[pscustomobject]@{
    mode = "copied-fallback"
    source = $Source
    distro = $info.Distro
    windows_path = $markdownPath
    markdown_path = $markdownPath
    markdown = Get-MediaMarkdown -Path $markdownPath -Name $displayName
    copied = $true
    drive = $null
    mapping_created = $false
    sha256 = $hash
} | ConvertTo-Json -Compress
