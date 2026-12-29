param(
    [string]$DotfilesRepo = $(if ($env:DOTFILES_REPO) { $env:DOTFILES_REPO } else { 'mtsgsr/dotfiles' }),
    [string]$WinUtilVersion = '26.12.13',
    [string]$ConfigPath = '',
    [int]$RebootDelaySeconds = 10,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

if (-not ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows)) {
    throw 'win.ps1 is for Windows only.'
}

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

$isDryRun = $DryRun.IsPresent -or ($env:DRY_RUN -eq '1')

function Write-Step {
    param([string]$Message)
    Write-Host "[win] $Message" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Message)
    Write-Host "[ok] $Message" -ForegroundColor Green
}

function Write-Warn {
    param([string]$Message)
    Write-Host "[warn] $Message" -ForegroundColor Yellow
}

function Test-IsAdmin {
    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($identity)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Resolve-WinUtilConfig {
    if (-not [string]::IsNullOrWhiteSpace($ConfigPath)) {
        return $ConfigPath
    }
    if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        $localConfig = Join-Path (Join-Path $PSScriptRoot 'windows') 'winutil.json'
        if (Test-Path -LiteralPath $localConfig) {
            return $localConfig
        }
    }
    return "https://raw.githubusercontent.com/$DotfilesRepo/main/windows/winutil.json"
}

function Invoke-WinUtilHeadless {
    param(
        [string]$Version,
        [string]$ConfigSource
    )

    $winutilUrl = "https://github.com/ChrisTitusTech/winutil/releases/download/$Version/winutil.ps1"
    if ($isDryRun) {
        Write-Step "[dry-run] Would download $winutilUrl and run headless with -Config $ConfigSource"
        return
    }

    Write-Step "Downloading WinUtil $Version..."
    $tmpWinUtil = Join-Path ([IO.Path]::GetTempPath()) ("winutil-" + [Guid]::NewGuid().ToString('N') + '.ps1')
    $winutilExit = 1
    $prevEap = $ErrorActionPreference

    try {
        Invoke-WebRequest -Uri $winutilUrl -OutFile $tmpWinUtil -UseBasicParsing -ErrorAction Stop

        $psExe = try { (Get-Process -Id $PID).Path } catch { $null }
        if ([string]::IsNullOrWhiteSpace($psExe)) {
            $psExe = 'powershell.exe'
        }

        Write-Step "Running WinUtil $Version headlessly with config: $ConfigSource"
        $ErrorActionPreference = 'Continue'
        $global:LASTEXITCODE = 0
        & $psExe -NoProfile -ExecutionPolicy Bypass -File $tmpWinUtil -Config $ConfigSource
        $winutilExit = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prevEap
        Remove-Item -LiteralPath $tmpWinUtil -Force -ErrorAction SilentlyContinue
    }

    if ($winutilExit -ne 0) {
        throw "WinUtil exited with code $winutilExit. Check logs in $(Join-Path $env:LOCALAPPDATA 'winutil\logs') before continuing."
    }
    Write-Ok 'WinUtil finished successfully.'
}

function Register-PostRebootSetup {
    $resumeScriptPath = Join-Path $env:LOCALAPPDATA 'dotfiles-resume.ps1'
    $setupUrl = "https://raw.githubusercontent.com/$DotfilesRepo/main/setup.ps1"
    $runOnceKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce'
    $runOnceName = 'DotfilesSetup'
    $runOnceCommand = "powershell.exe -NoProfile -ExecutionPolicy Bypass -NoExit -File `"$resumeScriptPath`""

    if ($isDryRun) {
        Write-Step "[dry-run] Would write resume script to $resumeScriptPath"
        Write-Step "[dry-run] Would register RunOnce: $runOnceKey\$runOnceName = $runOnceCommand"
        return
    }

    $escapedRepo = $DotfilesRepo.Replace("'", "''")
    $escapedSetupUrl = $setupUrl.Replace("'", "''")

    $resumeTemplate = @'
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

$dotfilesRepo = '__DOTFILES_REPO__'
$setupUrl = '__SETUP_URL__'
$tmpSetup = Join-Path ([IO.Path]::GetTempPath()) ("dotfiles-setup-" + [Guid]::NewGuid().ToString('N') + '.ps1')

try {
    Write-Host '[dotfiles] Resuming post-reboot setup...' -ForegroundColor Cyan

    $online = $false
    for ($i = 0; $i -lt 30; $i++) {
        try {
            [void][System.Net.Dns]::GetHostAddresses('raw.githubusercontent.com')
            $online = $true
            break
        } catch {
            Start-Sleep -Seconds 2
        }
    }

    if (-not $online) {
        throw 'Could not reach raw.githubusercontent.com after 60 seconds.'
    }

    Invoke-WebRequest -Uri $setupUrl -OutFile $tmpSetup -UseBasicParsing -ErrorAction Stop
    & $tmpSetup -DotfilesRepo $dotfilesRepo
} catch {
    Write-Host "[dotfiles][error] $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "To retry manually, run: irm $setupUrl | iex" -ForegroundColor Yellow
} finally {
    Remove-Item -LiteralPath $tmpSetup -Force -ErrorAction SilentlyContinue
    if ($PSCommandPath) {
        Remove-Item -LiteralPath $PSCommandPath -Force -ErrorAction SilentlyContinue
    }
}
'@

    $resumeContent = $resumeTemplate.Replace('__DOTFILES_REPO__', $escapedRepo).Replace('__SETUP_URL__', $escapedSetupUrl)
    Set-Content -LiteralPath $resumeScriptPath -Value $resumeContent -Encoding UTF8

    if (-not (Test-Path -LiteralPath $runOnceKey)) {
        New-Item -Path $runOnceKey -Force | Out-Null
    }
    Set-ItemProperty -LiteralPath $runOnceKey -Name $runOnceName -Value $runOnceCommand
    Write-Ok "Scheduled post-reboot setup in $runOnceKey ($runOnceName)"
}

if (-not (Test-IsAdmin)) {
    if ($isDryRun) {
        Write-Warn 'Not running as Administrator; continuing because dry-run mode is enabled.'
    } else {
        throw 'win.ps1 must be run from an Administrator PowerShell terminal (Right-click Start -> Terminal (Admin)).'
    }
}

$configSource = Resolve-WinUtilConfig
Write-Step "Using WinUtil config: $configSource"
Invoke-WinUtilHeadless -Version $WinUtilVersion -ConfigSource $configSource
Register-PostRebootSetup

if ($isDryRun) {
    Write-Step "[dry-run] Would reboot automatically in $RebootDelaySeconds seconds via: Restart-Computer -Force"
    Write-Ok 'Dry-run complete.'
} else {
    Write-Step "Rebooting automatically in $RebootDelaySeconds seconds to finish applying Windows changes (press Ctrl+C to cancel)..."
    if ($RebootDelaySeconds -gt 0) {
        Start-Sleep -Seconds $RebootDelaySeconds
    }
    Restart-Computer -Force
}
