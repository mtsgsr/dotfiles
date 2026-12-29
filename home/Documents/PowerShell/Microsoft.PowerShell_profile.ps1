# ===========================================================================
# ENVIRONMENT & TOOLS
# ===========================================================================

# Add mise tool shims directly to PATH (avoids spawning mise.exe on startup)
$miseShims = "$env:LOCALAPPDATA\mise\shims"
if ($env:PATH -notlike "*$miseShims*") {
    $env:PATH = "$miseShims;$env:PATH"
}

# Resolve starship.exe directly to skip PATH lookup on every prompt
$scoopStarship = "$HOME\scoop\apps\starship\current\starship.exe"
$script:StarshipExe = if ([IO.File]::Exists($scoopStarship)) { $scoopStarship } else { 'starship' }

$env:STARSHIP_SHELL = 'pwsh'
$env:VIRTUAL_ENV_DISABLE_PROMPT = '1'

# Read current directory via SessionState to avoid loading Get-Location at startup
$script:LastTrackedPath = $ExecutionContext.SessionState.Path.CurrentFileSystemLocation.ProviderPath

# Remove built-in aliases so custom functions with the same names take precedence
Remove-Alias cd, h, ls -Force -ErrorAction Ignore

# ===========================================================================
# PROMPT (STARSHIP + ZOXIDE TRACKING)
# ===========================================================================
function prompt {
    # Capture previous command status before anything inside prompt overwrites it
    $lastSucceeded = $global:?
    $lastExitCode = $global:LASTEXITCODE

    # Update zoxide database only when the working directory actually changed
    $location = $ExecutionContext.SessionState.Path.CurrentLocation
    $currentPath = $location.ProviderPath
    if ($location.Provider.Name -eq 'FileSystem' -and $currentPath -ne $script:LastTrackedPath) {
        $script:LastTrackedPath = $currentPath
        $null = zoxide add -- $currentPath
    }

    $exitStatus = if ($lastSucceeded) { 0 } elseif ($lastExitCode) { $lastExitCode } else { 1 }
    $lastHistory = Get-History -Count 1
    $durationMs = if ($lastHistory) {
        [int]($lastHistory.EndExecutionTime - $lastHistory.StartExecutionTime).TotalMilliseconds
    } else {
        0
    }

    $starshipArgs = @(
        'prompt'
        '--path', $currentPath
        '--terminal-width', $Host.UI.RawUI.WindowSize.Width
        '--status', $exitStatus
        '--cmd-duration', $durationMs
    )
    $promptText = (& $script:StarshipExe @starshipArgs) -join "`n"

    # Tell PSReadLine how many extra lines the prompt spans so redraws stay aligned
    if (-not [Console]::IsOutputRedirected) {
        Set-PSReadLineOption -ExtraPromptLineCount ($promptText.Split("`n").Length - 1)
    }

    $promptText

    # Restore $LASTEXITCODE and read-only $? so subsequent commands see the real previous status
    $global:LASTEXITCODE = $lastExitCode
    if ($global:? -ne $lastSucceeded) {
        if ($lastSucceeded) {
            $null = 1
        } else {
            Write-Error '' -ErrorAction Ignore
        }
    }
}

# ===========================================================================
# NAVIGATION (ZOXIDE)
# ===========================================================================
function cd {
    if (-not $args) {
        Set-Location $HOME
        return
    }

    if ($args.Count -eq 1) {
        $target = $args[0]
        if ($target -in '-', '+') {
            Set-Location $target
            return
        }
        # Use -LiteralPath so folders with brackets (e.g. Next.js app/[id]) aren't treated as wildcards
        if (Test-Path -LiteralPath $target -PathType Container) {
            Set-Location -LiteralPath $target
            return
        }
    }

    $match = zoxide query --exclude $PWD.ProviderPath -- @args
    if ($match) {
        Set-Location -LiteralPath $match
    }
}

function cdi {
    $match = zoxide query -i -- @args
    if ($match) {
        Set-Location -LiteralPath $match
    }
}

# ===========================================================================
# PSREADLINE
# ===========================================================================
# Guard against redirected/non-interactive shells where PredictionSource throws
if (-not [Console]::IsOutputRedirected -and -not [Console]::IsInputRedirected) {
    # Set UTF-8 once so Starship symbols and accented Zoxide paths render cleanly
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new()

    $psReadLineOptions = @{
        PredictionSource              = 'History'
        HistorySearchCursorMovesToEnd = $true
        # Pre-baked Starship continuation prompt (dimmed "∙ ") avoids spawning starship.exe on startup
        ContinuationPrompt            = "`e[90m∙`e[0m "
    }
    Set-PSReadLineOption @psReadLineOptions

    Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
    Set-PSReadLineKeyHandler -Chord 'Shift+RightArrow' -Function MenuComplete
    Set-PSReadLineKeyHandler -Key Tab -Function AcceptSuggestion
}

# ===========================================================================
# UTILITY FUNCTIONS
# ===========================================================================
function rr { wt new-tab -d .; exit } # Reload PowerShell profile
function c { Clear-Host } # Clear console
function q { exit } # Exit PowerShell
function h { Set-Location $HOME } # Change directory to home directory
function ls { eza -lh --group-directories-first --git --icons --hyperlink --no-permissions @args } # List files
function lsa { eza -lah --group-directories-first --git --icons --hyperlink --no-permissions @args } # List all files
function mkcd($dir) { New-Item -ItemType Directory -Path $dir -Force | Set-Location } # Create a directory and change to it
function pkill($name) { Get-Process $name -ErrorAction SilentlyContinue | Stop-Process -ErrorAction SilentlyContinue } # Kill a process by name
function pgrep($name) { Get-Process $name } # Search for a process by name
function export($name, $value) { Set-Item -Path "env:$name" -Value $value } # Set an environment variable
function fdns { Clear-DnsClientCache; Write-Host "DNS has been flushed" } # Flush DNS cache
function pubip { (Resolve-DnsName myip.opendns.com -Server 208.67.222.222 -Type A).IPAddress } # Get public IP address

# Winget shortcuts
function ws { winget search @args } # Search for a package
function wi { winget install -h --accept-package-agreements --accept-source-agreements @args } # Install a package
function wu { winget uninstall @args } # Uninstall a package
function wp { winget upgrade @args } # Upgrade a package
function wup { winget upgrade --all -h --accept-package-agreements --accept-source-agreements @args } # Upgrade all packages

function winutil { irm https://christitus.com/win | iex } # Chris Titus Tech Windows Utilities

function utils { # Display all utilities inside the profile
    Write-Host ("{0,-12} {1}" -f 'Name', 'Description') -ForegroundColor Cyan
    Write-Host ('-' * 60) -ForegroundColor DarkGray

    $pattern = '(?im)^\s*function\s+([\w.-]+).+?#\s*(.+)$'
    foreach ($match in [regex]::Matches((Get-Content $PROFILE -Raw), $pattern)) {
        $name = $match.Groups[1].Value
        $description = $match.Groups[2].Value.Trim()
        if ($name -eq 'utils') { continue }

        Write-Host ("{0,-12} " -f $name) -ForegroundColor Yellow -NoNewline
        Write-Host $description
    }
}
