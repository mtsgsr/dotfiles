param(
    [string]$DotfilesRepo = $(if ($env:DOTFILES_REPO) { $env:DOTFILES_REPO } else { 'mtsgsr/dotfiles' }),
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

if (-not ($PSVersionTable.PSVersion.Major -lt 6 -or $IsWindows)) {
    throw 'setup.ps1 is for Windows only. On Linux or WSL, run setup.sh.'
}

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

$isDryRun = $DryRun.IsPresent -or ($env:DRY_RUN -eq '1')
$env:DOTFILES_REPO = $DotfilesRepo
$env:DRY_RUN = if ($isDryRun) { '1' } else { '0' }

function Write-Step {
    param([string]$Message)
    Write-Host "[setup] $Message" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Message)
    Write-Host "[ok] $Message" -ForegroundColor Green
}

function Write-Warn {
    param([string]$Message)
    Write-Host "[warn] $Message" -ForegroundColor Yellow
}

function Get-NativeCommand {
    param([string]$Name)
    return Get-Command -Name $Name -CommandType Application, ExternalScript -ErrorAction SilentlyContinue | Select-Object -First 1
}

function Test-Command {
    param([string]$Name)
    return $null -ne (Get-NativeCommand -Name $Name)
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

function Update-SessionPath {
    $candidates = New-Object System.Collections.Generic.List[string]
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)

    $scoopRoot = if ($env:SCOOP) { $env:SCOOP } else { Join-Path $env:USERPROFILE 'scoop' }
    $wellKnown = @(
        (Join-Path $scoopRoot 'shims'),
        (Join-Path (Join-Path $env:LOCALAPPDATA 'Microsoft') 'WindowsApps'),
        (Join-Path $env:ProgramFiles 'Git\cmd'),
        (Join-Path (Join-Path $env:USERPROFILE '.local') 'bin'),
        (Join-Path (Join-Path $env:LOCALAPPDATA 'mise') 'bin'),
        (Join-Path (Join-Path $env:LOCALAPPDATA 'mise') 'shims')
    )
    if (${env:ProgramFiles(x86)}) {
        $wellKnown += (Join-Path ${env:ProgramFiles(x86)} 'Git\cmd')
    }

    $rawSegments = @()
    foreach ($dir in $wellKnown) {
        if ($dir -and (Test-Path -LiteralPath $dir)) {
            $rawSegments += $dir
        }
    }
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    if ($userPath) { $rawSegments += ($userPath -split ';') }
    if ($machinePath) { $rawSegments += ($machinePath -split ';') }
    if ($env:PATH) { $rawSegments += ($env:PATH -split ';') }

    foreach ($segment in $rawSegments) {
        if (-not [string]::IsNullOrWhiteSpace($segment)) {
            $trimmed = $segment.Trim()
            if ($seen.Add($trimmed)) {
                $candidates.Add($trimmed)
            }
        }
    }

    $env:PATH = ($candidates -join ';')
}

function Ensure-ExecutionPolicy {
    $effectivePolicy = Get-ExecutionPolicy
    $processPolicy = Get-ExecutionPolicy -Scope Process
    if (($effectivePolicy -eq 'Restricted' -or $effectivePolicy -eq 'AllSigned') -and
        ($processPolicy -ne 'Bypass' -and $processPolicy -ne 'Unrestricted')) {
        if ($isDryRun) {
            Write-Step '[dry-run] Would run: Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser -Force'
            return
        }
        Write-Step "ExecutionPolicy is '$effectivePolicy'; setting RemoteSigned for CurrentUser..."
        try {
            Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser -Force -ErrorAction Stop
            Write-Ok 'ExecutionPolicy set to RemoteSigned (CurrentUser)'
        } catch {
            Write-Warn "Could not update CurrentUser ExecutionPolicy: $($_.Exception.Message)"
        }
    } else {
        Write-Ok "PowerShell ExecutionPolicy is compatible ($effectivePolicy)"
    }
}

function Ensure-Winget {
    if (Test-Command 'winget') {
        Write-Ok 'winget already installed'
        return $true
    }

    if ($isDryRun) {
        Write-Step '[dry-run] Would bootstrap winget via Microsoft.WinGet.Client (Repair-WinGetPackageManager) or AppInstaller msixbundle'
        return $true
    }

    Write-Step 'winget not found; attempting bootstrap via Microsoft.WinGet.Client...'
    try {
        if (-not (Get-PackageProvider -Name NuGet -ListAvailable -ErrorAction SilentlyContinue)) {
            Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser | Out-Null
        }
        if (-not (Get-Module -Name Microsoft.WinGet.Client -ListAvailable -ErrorAction SilentlyContinue)) {
            Install-Module -Name Microsoft.WinGet.Client -Repository PSGallery -Scope CurrentUser -Force -AllowClobber | Out-Null
        }
        Import-Module Microsoft.WinGet.Client -ErrorAction Stop
        Repair-WinGetPackageManager -Force -Latest | Out-Null
        Update-SessionPath
    } catch {
        Write-Warn "Microsoft.WinGet.Client bootstrap failed: $($_.Exception.Message)"
    }

    if (Test-Command 'winget') {
        Write-Ok 'winget installed via Microsoft.WinGet.Client'
        return $true
    }

    Write-Step 'Attempting fallback winget installation from GitHub releases...'
    $tmpBundle = $null
    try {
        $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/microsoft/winget-cli/releases/latest' -UseBasicParsing
        $asset = $release.assets | Where-Object { $_.name -like '*.msixbundle' } | Select-Object -First 1
        if ($asset) {
            $tmpBundle = Join-Path ([IO.Path]::GetTempPath()) $asset.name
            Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $tmpBundle -UseBasicParsing
            Add-AppxPackage -Path $tmpBundle
            Update-SessionPath
        }
    } catch {
        Write-Warn "Fallback AppInstaller msixbundle installation failed: $($_.Exception.Message)"
    } finally {
        if ($tmpBundle) {
            Remove-Item -LiteralPath $tmpBundle -Force -ErrorAction SilentlyContinue
        }
    }

    if (Test-Command 'winget') {
        Write-Ok 'winget installed via AppInstaller msixbundle'
        return $true
    }

    Write-Warn 'winget could not be installed automatically. Continuing with Scoop-based bootstrap...'
    return $false
}

function Ensure-Scoop {
    Update-SessionPath
    $scoopRoot = if ($env:SCOOP) { $env:SCOOP } else { Join-Path $env:USERPROFILE 'scoop' }
    $scoopShim = Join-Path (Join-Path $scoopRoot 'shims') 'scoop.ps1'
    if ((Test-Command 'scoop') -or (Test-Path -LiteralPath $scoopShim)) {
        Write-Ok 'scoop already installed'
        return
    }

    if ($isDryRun) {
        Write-Step '[dry-run] Would download https://get.scoop.sh and install scoop'
        return
    }

    Write-Step 'scoop not found; installing scoop...'
    $tmpScoop = Join-Path ([IO.Path]::GetTempPath()) ("get-scoop-" + [Guid]::NewGuid().ToString('N') + '.ps1')
    try {
        $scoopScript = Invoke-RestMethod -Uri 'https://get.scoop.sh' -UseBasicParsing
        Set-Content -LiteralPath $tmpScoop -Value $scoopScript -Encoding UTF8
        if (Test-IsAdmin) {
            & $tmpScoop -RunAsAdmin
        } else {
            & $tmpScoop
        }
    } finally {
        Remove-Item -LiteralPath $tmpScoop -Force -ErrorAction SilentlyContinue
    }

    Update-SessionPath
    if (-not ((Test-Command 'scoop') -or (Test-Path -LiteralPath $scoopShim))) {
        throw 'scoop installation finished, but scoop was not found on PATH.'
    }
    Write-Ok 'scoop installed'
}

function Ensure-Pwsh {
    if (Test-Command 'pwsh') {
        Write-Ok "PowerShell 7 (pwsh) already installed ($((Get-NativeCommand 'pwsh').Source))"
        return
    }
    if (-not (Test-Command 'winget')) {
        Write-Warn 'winget not available to install PowerShell 7; continuing with Windows PowerShell.'
        return
    }
    if ($isDryRun) {
        Write-Step '[dry-run] Would install PowerShell 7 via: winget install --exact --id Microsoft.PowerShell --source winget'
        return
    }

    Write-Step 'Installing PowerShell 7 (Microsoft.PowerShell) via winget...'
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & winget install --exact --id Microsoft.PowerShell --source winget --accept-source-agreements --accept-package-agreements --disable-interactivity
    } finally {
        $ErrorActionPreference = $prevEap
    }
    Update-SessionPath
    if (Test-Command 'pwsh') {
        Write-Ok 'PowerShell 7 (pwsh) installed'
    } else {
        Write-Warn 'Microsoft.PowerShell install ran, but pwsh is not yet on PATH (will be available after restart).'
    }
}

function Ensure-PrereqTool {
    param(
        [string]$CommandName,
        [string]$ScoopPackage,
        [string]$WingetId
    )

    if (Test-Command $CommandName) {
        Write-Ok "$CommandName already installed ($((Get-NativeCommand $CommandName).Source))"
        return
    }

    if ($isDryRun) {
        Write-Step "[dry-run] Would install $CommandName via: scoop install $ScoopPackage (fallback winget id $WingetId)"
        return
    }

    Write-Step "Installing $CommandName via scoop..."
    if (Test-Command 'scoop') {
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            & scoop install $ScoopPackage
        } finally {
            $ErrorActionPreference = $prevEap
        }
        Update-SessionPath
    }

    if (-not (Test-Command $CommandName) -and (Test-Command 'winget')) {
        Write-Warn "scoop install $ScoopPackage did not provide $CommandName; falling back to winget ($WingetId)..."
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            & winget install --exact --id $WingetId --source winget --accept-source-agreements --accept-package-agreements --disable-interactivity
        } finally {
            $ErrorActionPreference = $prevEap
        }
        Update-SessionPath
    }

    if (-not (Test-Command $CommandName)) {
        throw "Failed to install prerequisite '$CommandName'."
    }
    Write-Ok "$CommandName installed ($((Get-NativeCommand $CommandName).Source))"
}

function Invoke-ChezmoiApply {
    $cmSource = Join-Path (Join-Path (Join-Path $env:USERPROFILE '.local') 'share') 'chezmoi'
    $cmGit = Join-Path $cmSource '.git'

    if (Test-Path -LiteralPath $cmGit) {
        Write-Step "Existing chezmoi checkout detected at $cmSource; updating and applying..."
        if ($isDryRun) {
            Write-Step '[dry-run] Would run: chezmoi update --init'
            return
        }
        & chezmoi update --init
        if ($LASTEXITCODE -ne 0) {
            throw "chezmoi update --init failed with exit code $LASTEXITCODE"
        }
    } else {
        Write-Step "Initializing and applying $DotfilesRepo via chezmoi..."
        if ($isDryRun) {
            Write-Step "[dry-run] Would run: chezmoi init --apply https://github.com/$DotfilesRepo.git"
            return
        }
        & chezmoi init --apply "https://github.com/$DotfilesRepo.git"
        if ($LASTEXITCODE -ne 0) {
            throw "chezmoi init --apply failed with exit code $LASTEXITCODE"
        }
    }
}

Write-Step 'Detected OS: Windows'
Ensure-ExecutionPolicy
Ensure-Winget | Out-Null
Ensure-Scoop
Ensure-Pwsh
Ensure-PrereqTool -CommandName 'git' -ScoopPackage 'git' -WingetId 'Git.Git'
Ensure-PrereqTool -CommandName 'chezmoi' -ScoopPackage 'chezmoi' -WingetId 'twpayne.chezmoi'
Invoke-ChezmoiApply
Write-Ok 'Setup complete! Please open a new terminal session so PATH and environment changes take effect.'
