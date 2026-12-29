# Dotfiles

This repository stores personal configuration files managed by [chezmoi](https://www.chezmoi.io/) and [mise](https://mise.jdx.dev/).

## Set up a machine

Run one of the commands below to install missing prerequisites and apply the repository. You do not need a GitHub token or the GitHub CLI.

The short links `mtsgsr.com/win`, `mtsgsr.com/setup`, and `mtsgsr.com/sh` redirect to `win.ps1`, `setup.ps1`, and `setup.sh` under `https://raw.githubusercontent.com/mtsgsr/dotfiles/main/`. You can call those raw URLs directly if the custom domain is unavailable.

### Windows

#### Fresh Windows install

Run this command in an **Administrator** PowerShell terminal to debloat Windows, apply tweaks, reboot, and install your dotfiles:

```powershell
irm mtsgsr.com/win | iex
```

`win.ps1` downloads WinUtil `26.12.13` and runs it headlessly with [the WinUtil config](windows/winutil.json). If WinUtil exits with code `0`, the script writes a resume helper to `%LOCALAPPDATA%\dotfiles-resume.ps1`, registers it under `HKCU\Software\Microsoft\Windows\CurrentVersion\RunOnce`, and reboots after 10 seconds. Press `Ctrl+C` during the countdown to cancel the reboot. After you sign back in, a standard PowerShell window opens, waits up to 60 seconds for network access, and runs `setup.ps1`.

To preview the steps without changes, set `DRY_RUN` first:

```powershell
$env:DRY_RUN = '1'
irm mtsgsr.com/win | iex
Remove-Item Env:\DRY_RUN
```

#### Dotfiles and apps only

Run this command in a standard Windows PowerShell 5.1 or PowerShell 7 terminal to skip WinUtil and the reboot:

```powershell
irm mtsgsr.com/setup | iex
```

If you want to preview the commands without changes, set `DRY_RUN` first:

```powershell
$env:DRY_RUN = '1'
irm mtsgsr.com/setup | iex
Remove-Item Env:\DRY_RUN
```

### Linux and WSL

Run this command in a POSIX shell:

```sh
sh -c "$(curl -fsSL https://mtsgsr.com/sh)"
```

If you want to preview the commands without changes, set `DRY_RUN=1` first:

```sh
DRY_RUN=1 sh -c "$(curl -fsSL https://mtsgsr.com/sh)"
```

## What setup runs

Each setup script follows three steps in order:

1. Check and install the prerequisites for your operating system. On Windows, `setup.ps1` sets the PowerShell execution policy and installs `winget`, `scoop`, `pwsh`, `git`, and `chezmoi`. On Linux and WSL, `setup.sh` detects `pacman`, `apt-get`, `dnf`, or `zypper` and installs `curl`, `git`, and `chezmoi` (plus `ca-certificates` on Debian and Ubuntu).
2. `chezmoi` clones or updates this repository, installs missing OS packages from [the package manifest](home/.chezmoidata/packages.yml), and writes the managed configuration files into your home directory.
3. The post-apply `mise` script installs `mise` if it is missing and installs global CLI tools from [the mise configuration template](home/private_dot_config/mise/config.toml.tmpl).

## Package ownership

Packages are split across three layers:

- Windows apps, utilities, and fonts live in [the package manifest](home/.chezmoidata/packages.yml) under `packages.windows`. Scoop installs `gsudo`, `ddu`, `bulk-crap-uninstaller`, `JetBrainsMono-NF`, `Maple-Mono`, `Maple-Mono-NF`, and `starship`. Winget installs `abbodi1406.vcredist`, `Valve.Steam`, `LifetimeLabs.PrivacyNotes`, `ZedIndustries.Zed`, Discord, WhatsApp, and Raycast. `setup.ps1` installs `git` and `Microsoft.PowerShell` if they are missing.
- Linux base packages live in [the package manifest](home/.chezmoidata/packages.yml) under `packages.linux`. Arch, Fedora, and openSUSE install `curl`, `git`, `fish`, `gcc`, `unzip`, and `tar`. Debian and Ubuntu install `curl`, `git`, `fish`, `build-essential`, `unzip`, `tar`, and `ca-certificates`.
- Cross-platform CLI tools live in [the mise configuration template](home/private_dot_config/mise/config.toml.tmpl). Every operating system installs `eza`, `fd`, `fzf`, `ripgrep`, and `zoxide`. Linux also installs `neovim` and `zellij`.

## Daily commands

Use these commands to inspect and update your environment after setup:

- Run `chezmoi diff` to inspect pending file changes.
- Run `chezmoi apply` to apply local repository changes.
- Run `chezmoi update` to pull remote commits and apply them.
- Run `mise upgrade` to upgrade global tools managed by `mise`.
