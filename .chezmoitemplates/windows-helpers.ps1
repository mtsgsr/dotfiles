try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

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

function Ensure-UserPathEntry {
    param([string]$Directory)
    if ([string]::IsNullOrWhiteSpace($Directory)) {
        return
    }
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $parts = @()
    if ($userPath) {
        $parts = @($userPath -split ';' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | ForEach-Object { $_.Trim() })
    }
    $alreadyPresent = $false
    foreach ($p in $parts) {
        if ($p.TrimEnd('\').Equals($Directory.TrimEnd('\'), [System.StringComparison]::OrdinalIgnoreCase)) {
            $alreadyPresent = $true
            break
        }
    }
    if (-not $alreadyPresent) {
        $newParts = @($Directory) + $parts
        [Environment]::SetEnvironmentVariable('Path', ($newParts -join ';'), 'User')
        Write-Host "Added $Directory to User Path." -ForegroundColor Cyan
    }
}
