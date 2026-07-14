[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Command,
    [string]$Cwd = (Get-Location).Path,
    [string]$Distro = $env:CODEX_WSL_DISTRO,
    [switch]$Login
)

Set-StrictMode -Version 3.0
$ErrorActionPreference = "Stop"
if ($null -ne (Get-Variable -Name PSNativeCommandUseErrorActionPreference -ErrorAction SilentlyContinue)) {
    $PSNativeCommandUseErrorActionPreference = $false
}

if ([string]::IsNullOrWhiteSpace($Command)) {
    throw "Pass a non-empty bash command with -Command."
}

function Remove-ProviderPrefix {
    param([Parameter(Mandatory = $true)][string]$Path)

    if ($Path -match '^[^:]+::(?<ProviderPath>.*)$') {
        return $Matches["ProviderPath"]
    }

    return $Path
}

function Invoke-WslForOutput {
    param(
        [AllowEmptyString()][string]$SelectedDistro,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )

    $allArgs = @()
    if (-not [string]::IsNullOrWhiteSpace($SelectedDistro)) {
        $allArgs += @("-d", $SelectedDistro)
    }
    $allArgs += $Arguments

    $output = & wsl.exe @allArgs
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
        throw "wsl.exe failed with exit code $exitCode while running: $($allArgs -join ' ')"
    }

    $firstLine = $output | Select-Object -First 1
    if ($null -eq $firstLine) {
        throw "wsl.exe returned no output while resolving a path."
    }

    return [string]$firstLine
}

function Resolve-WslLocation {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [AllowEmptyString()][string]$RequestedDistro
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        throw "The working directory cannot be empty."
    }

    $cleanPath = Remove-ProviderPrefix -Path $Path

    if ($cleanPath -notmatch '^(?:/|~(?:/|$)|[A-Za-z]:[\\/]|[\\/]{2})') {
        try {
            $cleanPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($cleanPath)
            $cleanPath = Remove-ProviderPrefix -Path $cleanPath
        }
        catch {
            throw "Cannot resolve working directory '$Path': $($_.Exception.Message)"
        }
    }

    $selectedDistro = $RequestedDistro
    $wslUncPattern = '^[\\/]{2}(?:wsl\.localhost|wsl\$)[\\/]+(?<Distro>[^\\/]+)(?<Rest>[\\/].*)?$'

    if ($cleanPath -match $wslUncPattern) {
        $pathDistro = $Matches["Distro"]
        $rest = $Matches["Rest"]

        if (
            -not [string]::IsNullOrWhiteSpace($selectedDistro) -and
            -not [string]::Equals($selectedDistro, $pathDistro, [StringComparison]::OrdinalIgnoreCase)
        ) {
            throw "Working directory '$Path' belongs to WSL distribution '$pathDistro', but -Distro specifies '$selectedDistro'."
        }

        if ([string]::IsNullOrWhiteSpace($selectedDistro)) {
            $selectedDistro = $pathDistro
        }

        $linuxPath = "/"
        if (-not [string]::IsNullOrEmpty($rest)) {
            $linuxPath = $rest -replace '\\', '/'
        }

        return [pscustomobject]@{
            Path = $linuxPath
            Distro = $selectedDistro
        }
    }

    if ($cleanPath -match '^~(?<Rest>/.*)?$') {
        $homeRelativePath = [string]$Matches["Rest"]
        $homePath = Invoke-WslForOutput -SelectedDistro $selectedDistro -Arguments @(
            "--exec", "bash", "-c", 'printf "%s\n" "$HOME"'
        )
        $linuxPath = $homePath + $homeRelativePath

        return [pscustomobject]@{
            Path = $linuxPath
            Distro = $selectedDistro
        }
    }

    if ($cleanPath -match '^/') {
        return [pscustomobject]@{
            Path = $cleanPath
            Distro = $selectedDistro
        }
    }

    if ($cleanPath -match '^([A-Za-z]):[\\/](.*)$') {
        $normalizedWindowsPath = $cleanPath -replace '\\', '/'
        $linuxPath = Invoke-WslForOutput -SelectedDistro $selectedDistro -Arguments @(
            "wslpath", "-a", "-u", $normalizedWindowsPath
        )

        return [pscustomobject]@{
            Path = $linuxPath
            Distro = $selectedDistro
        }
    }

    $normalizedPath = $cleanPath -replace '\\', '/'
    $linuxPath = Invoke-WslForOutput -SelectedDistro $selectedDistro -Arguments @(
        "wslpath", "-a", "-u", $normalizedPath
    )

    return [pscustomobject]@{
        Path = $linuxPath
        Distro = $selectedDistro
    }
}

$location = Resolve-WslLocation -Path $Cwd -RequestedDistro $Distro

$temporaryScript = [IO.Path]::GetTempFileName()
$exitCode = 1

try {
    $scriptText = @'
cd -- "$1" || {
    printf 'wsl-run: cannot enter working directory: %s\n' "$1" >&2
    exit 125
}
shift
'@
    $scriptText = ($scriptText -replace "`r`n", "`n") + "`n" + $Command + "`n"
    $utf8NoBom = New-Object System.Text.UTF8Encoding -ArgumentList $false
    [IO.File]::WriteAllText($temporaryScript, $scriptText, $utf8NoBom)

    $temporaryLocation = Resolve-WslLocation -Path $temporaryScript -RequestedDistro $location.Distro
    $wslArgs = @()
    if (-not [string]::IsNullOrWhiteSpace($location.Distro)) {
        $wslArgs += @("-d", $location.Distro)
    }
    $wslArgs += @("--exec", "bash")
    if ($Login) {
        $wslArgs += "-l"
    }
    $wslArgs += @($temporaryLocation.Path, $location.Path)

    & wsl.exe @wslArgs
    $exitCode = $LASTEXITCODE
}
finally {
    Remove-Item -LiteralPath $temporaryScript -Force -ErrorAction SilentlyContinue
}

exit $exitCode
