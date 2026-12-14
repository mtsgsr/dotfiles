# Dotfiles

This repository stores personal configuration files managed by [chezmoi](https://www.chezmoi.io/) and [mise](https://mise.jdx.dev/).

## Set up a machine

Run one of the commands below to install missing prerequisites and apply the repository. You do not need a GitHub token or the GitHub CLI.

### Windows

Run this command in Windows PowerShell 5.1 or PowerShell 7:

```powershell
irm https://raw.githubusercontent.com/mtsgsr/dotfiles/main/setup.ps1 | iex
```

If you want to preview the commands without changes, set `DRY_RUN` first:

```powershell
$env:DRY_RUN = '1'
irm https://raw.githubusercontent.com/mtsgsr/dotfiles/main/setup.ps1 | iex
Remove-Item Env:\DRY_RUN
```

### Linux, macOS, and WSL

Run this command in a POSIX shell:

```sh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/mtsgsr/dotfiles/main/setup.sh)"
```

If you want to preview the commands without changes, set `DRY_RUN=1` first:

```sh
DRY_RUN=1 sh -c "$(curl -fsSL https://raw.githubusercontent.com/mtsgsr/dotfiles/main/setup.sh)"
```

## What setup runs

Each setup script follows three steps in order:

1. Check and install the prerequisites for your operating system. On Windows, `setup.ps1` configures the PowerShell execution policy and installs `winget`, `scoop`, `pwsh`, `git`, `chezmoi`, and `mise`. On Linux and macOS, `setup.sh` detects `pacman`, `apt-get`, `dnf`, `zypper`, or Homebrew and installs `curl`, `git`, `chezmoi`, and `mise`.
2. Clone or update this repository with `chezmoi` and write the managed configuration files into your home directory.
3. Install OS packages from [the package manifest](.chezmoidata/packages.yml) and global CLI tools from [the mise configuration template](private_dot_config/mise/config.toml.tmpl).

## Package ownership

Packages are split across three layers:

- Windows apps, utilities, and fonts live in [the package manifest](.chezmoidata/packages.yml) under `packages.windows`. Scoop installs `git`, `gsudo`, `ddu`, `bulk-crap-uninstaller`, `JetBrainsMono-NF`, `Maple-Mono`, `Maple-Mono-NF`, and `starship`. Winget installs `abbodi1406.vcredist`, `Valve.Steam`, `LifetimeLabs.PrivacyNotes`, `ZedIndustries.Zed`, Discord, WhatsApp, and Raycast. Winget also installs `Microsoft.PowerShell` if `pwsh` is not installed.
- Linux and macOS base packages live in [the package manifest](.chezmoidata/packages.yml) under `packages.linux` and `packages.darwin`. Linux installs `curl`, `git`, `fish`, `gcc`, `unzip`, and `tar` through the native package manager. Debian and Ubuntu also install `build-essential` and `ca-certificates`. macOS installs `fish` through Homebrew.
- Cross-platform CLI tools live in [the mise configuration template](private_dot_config/mise/config.toml.tmpl). Every operating system installs `eza`, `fd`, `fzf`, `ripgrep`, and `zoxide`. Linux and macOS also install `neovim`, `starship`, and `zellij`.

## Daily commands

Use these commands to inspect and update your environment after setup:

- Run `chezmoi diff` to inspect pending file changes.
- Run `chezmoi apply` to apply local repository changes.
- Run `chezmoi update` to pull remote commits and apply them.
- Run `mise upgrade` to upgrade global tools managed by `mise`.
