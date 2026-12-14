#!/bin/sh
set -eu

DOTFILES_REPO="${DOTFILES_REPO:-mtsgsr/dotfiles}"
SETUP_REF="${SETUP_REF:-main}"
DRY_RUN="${DRY_RUN:-0}"

export DOTFILES_REPO SETUP_REF DRY_RUN

# Ensure user-local binaries take precedence (especially important on WSL).
case ":${PATH}:" in
    *":${HOME}/.local/bin:"*) ;;
    *) PATH="${HOME}/.local/bin:${PATH}" ;;
esac
export PATH

log() {
    printf '[setup] %s\n' "$*" >&2
}

ok() {
    printf '[ok] %s\n' "$*" >&2
}

warn() {
    printf '[warn] %s\n' "$*" >&2
}

err() {
    printf '[error] %s\n' "$*" >&2
}

run_cmd() {
    if [ "${DRY_RUN}" = "1" ]; then
        printf '[dry-run] Would run:' >&2
        for _rc_arg in "$@"; do
            printf ' %s' "$_rc_arg" >&2
        done
        printf '\n' >&2
        return 0
    fi
    "$@"
}

is_wsl() {
    if [ -n "${WSL_DISTRO_NAME:-}" ]; then
        return 0
    fi
    _proc_ver="${PROC_VERSION_FILE:-/proc/version}"
    if [ -r "$_proc_ver" ] && grep -qiE 'microsoft|wsl' "$_proc_ver" 2>/dev/null; then
        return 0
    fi
    return 1
}

has_native_cmd() {
    _hnc_path="$(command -v "$1" 2>/dev/null || true)"
    if [ -z "$_hnc_path" ]; then
        return 1
    fi
    case "$_hnc_path" in
        /mnt/[a-zA-Z]/*)
            if is_wsl; then
                return 1
            fi
            ;;
    esac
    return 0
}

SUDO=""
detect_sudo() {
    if [ "$(id -u)" -eq 0 ]; then
        SUDO=""
    elif has_native_cmd sudo; then
        SUDO="sudo"
    elif has_native_cmd doas; then
        SUDO="doas"
    else
        SUDO=""
    fi
}

run_priv() {
    if [ "$(id -u)" -ne 0 ] && [ -z "$SUDO" ]; then
        err "Root privileges (sudo or doas) are required to install missing system packages."
        return 1
    fi
    if [ -n "$SUDO" ]; then
        run_cmd "$SUDO" "$@"
    else
        run_cmd "$@"
    fi
}

detect_linux_distro() {
    _os_rel="${OS_RELEASE_FILE:-/etc/os-release}"
    _d_id=""
    _d_like=""
    if [ -r "$_os_rel" ]; then
        while IFS='=' read -r _k _v || [ -n "$_k" ]; do
            case "$_k" in
                ID)
                    _d_id="$(printf '%s' "$_v" | tr -d "\"'" | tr '[:upper:]' '[:lower:]')"
                    ;;
                ID_LIKE)
                    _d_like="$(printf '%s' "$_v" | tr -d "\"'" | tr '[:upper:]' '[:lower:]')"
                    ;;
            esac
        done < "$_os_rel"
    fi

    _combined=" ${_d_id} ${_d_like} "
    case "$_combined" in
        *" arch "* | *" manjaro "* | *" endeavouros "* | *" cachyos "* | *" garuda "*)
            printf 'arch\n'
            return 0
            ;;
        *" debian "* | *" ubuntu "* | *" pop "* | *" linuxmint "* | *" kali "* | *" raspbian "*)
            printf 'debian\n'
            return 0
            ;;
        *" fedora "* | *" rhel "* | *" centos "* | *" rocky "* | *" almalinux "*)
            printf 'fedora\n'
            return 0
            ;;
        *" suse "* | *" opensuse "* | *" opensuse-tumbleweed "* | *" opensuse-leap "* | *" sles "*)
            printf 'suse\n'
            return 0
            ;;
    esac

    if has_native_cmd pacman; then
        printf 'arch\n'
    elif has_native_cmd apt-get; then
        printf 'debian\n'
    elif has_native_cmd dnf; then
        printf 'fedora\n'
    elif has_native_cmd zypper; then
        printf 'suse\n'
    else
        printf 'unknown\n'
    fi
}

install_chezmoi_official() {
    if has_native_cmd chezmoi; then
        ok "chezmoi already installed ($(command -v chezmoi))"
        return 0
    fi
    log "Installing chezmoi into ${HOME}/.local/bin..."
    if [ "${DRY_RUN}" = "1" ]; then
        log "[dry-run] Would run: mkdir -p \"${HOME}/.local/bin\" && curl -fsLS https://get.chezmoi.io | sh -s -- -b \"${HOME}/.local/bin\""
        return 0
    fi
    mkdir -p "${HOME}/.local/bin"
    _cm_installer="$(mktemp "${TMPDIR:-/tmp}/get-chezmoi.XXXXXX.sh")"
    if curl -fsLS https://get.chezmoi.io -o "$_cm_installer"; then
        sh "$_cm_installer" -b "${HOME}/.local/bin"
        rm -f "$_cm_installer"
    else
        rm -f "$_cm_installer"
        err "Failed to download chezmoi installer."
        return 1
    fi
}

install_mise_official() {
    if has_native_cmd mise; then
        ok "mise already installed ($(command -v mise))"
        return 0
    fi
    log "Installing mise into ${HOME}/.local/bin via https://mise.run..."
    if [ "${DRY_RUN}" = "1" ]; then
        log "[dry-run] Would run: curl -fsSL https://mise.run | sh"
        return 0
    fi
    _mise_installer="$(mktemp "${TMPDIR:-/tmp}/get-mise.XXXXXX.sh")"
    if curl -fsSL https://mise.run -o "$_mise_installer"; then
        sh "$_mise_installer"
        rm -f "$_mise_installer"
    else
        rm -f "$_mise_installer"
        err "Failed to download mise installer."
        return 1
    fi
}

install_prereqs_macos() {
    if [ -d /opt/homebrew/bin ]; then
        PATH="/opt/homebrew/bin:${PATH}"
    fi
    if [ -d /usr/local/bin ]; then
        PATH="/usr/local/bin:${PATH}"
    fi
    export PATH

    _brew_bin=""
    if has_native_cmd brew; then
        _brew_bin="$(command -v brew)"
        ok "Homebrew already installed ($_brew_bin)"
    elif [ -x /opt/homebrew/bin/brew ]; then
        _brew_bin="/opt/homebrew/bin/brew"
        ok "Homebrew already installed ($_brew_bin)"
    elif [ -x /usr/local/bin/brew ]; then
        _brew_bin="/usr/local/bin/brew"
        ok "Homebrew already installed ($_brew_bin)"
    else
        log "Homebrew not found; installing Homebrew..."
        if [ "${DRY_RUN}" = "1" ]; then
            log "[dry-run] Would install Homebrew from https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh"
        else
            NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
            if [ -x /opt/homebrew/bin/brew ]; then
                _brew_bin="/opt/homebrew/bin/brew"
            elif [ -x /usr/local/bin/brew ]; then
                _brew_bin="/usr/local/bin/brew"
            fi
        fi
    fi

    if [ -n "$_brew_bin" ] && [ "${DRY_RUN}" != "1" ]; then
        eval "$("$_brew_bin" shellenv)"
    fi

    set --
    if has_native_cmd git; then
        ok "git already installed ($(command -v git))"
    else
        set -- "$@" git
    fi
    if has_native_cmd chezmoi; then
        ok "chezmoi already installed ($(command -v chezmoi))"
    else
        set -- "$@" chezmoi
    fi

    if [ "$#" -gt 0 ]; then
        log "Installing missing macOS prerequisites via Homebrew: $*"
        run_cmd brew install "$@"
    fi

    install_mise_official
}

install_prereqs_arch() {
    set --
    if has_native_cmd curl; then
        ok "curl already installed ($(command -v curl))"
    else
        set -- "$@" curl
    fi
    if has_native_cmd git; then
        ok "git already installed ($(command -v git))"
    else
        set -- "$@" git
    fi
    if has_native_cmd chezmoi; then
        ok "chezmoi already installed ($(command -v chezmoi))"
    else
        set -- "$@" chezmoi
    fi

    if [ "$#" -gt 0 ]; then
        log "Installing missing Arch prerequisites via pacman: $*"
        run_priv pacman -Sy --needed --noconfirm "$@"
    fi

    install_mise_official
}

install_prereqs_debian() {
    set --
    if has_native_cmd curl; then
        ok "curl already installed ($(command -v curl))"
    else
        set -- "$@" curl
    fi
    if has_native_cmd git; then
        ok "git already installed ($(command -v git))"
    else
        set -- "$@" git
    fi
    if dpkg -s ca-certificates >/dev/null 2>&1; then
        ok "ca-certificates already installed"
    else
        set -- "$@" ca-certificates
    fi

    if [ "$#" -gt 0 ]; then
        log "Installing missing Debian/Ubuntu prerequisites via apt: $*"
        run_priv apt-get update
        run_priv env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"
    fi

    install_chezmoi_official
    install_mise_official
}

install_prereqs_fedora() {
    set --
    if has_native_cmd curl; then
        ok "curl already installed ($(command -v curl))"
    else
        set -- "$@" curl
    fi
    if has_native_cmd git; then
        ok "git already installed ($(command -v git))"
    else
        set -- "$@" git
    fi

    if [ "$#" -gt 0 ]; then
        log "Installing missing Fedora prerequisites via dnf: $*"
        run_priv dnf install -y "$@"
    fi

    install_chezmoi_official
    install_mise_official
}

install_prereqs_suse() {
    set --
    if has_native_cmd curl; then
        ok "curl already installed ($(command -v curl))"
    else
        set -- "$@" curl
    fi
    if has_native_cmd git; then
        ok "git already installed ($(command -v git))"
    else
        set -- "$@" git
    fi

    if [ "$#" -gt 0 ]; then
        log "Installing missing openSUSE prerequisites via zypper: $*"
        run_priv zypper --non-interactive --gpg-auto-import-keys install "$@"
    fi

    if has_native_cmd chezmoi; then
        ok "chezmoi already installed ($(command -v chezmoi))"
    elif zypper search -x chezmoi >/dev/null 2>&1; then
        log "Installing chezmoi via zypper..."
        run_priv zypper --non-interactive --gpg-auto-import-keys install chezmoi
    else
        install_chezmoi_official
    fi

    install_mise_official
}

install_prereqs_unknown() {
    warn "Unrecognized Linux distribution; checking required tools..."
    _missing=""
    if has_native_cmd curl; then
        ok "curl already installed ($(command -v curl))"
    else
        _missing="${_missing} curl"
    fi
    if has_native_cmd git; then
        ok "git already installed ($(command -v git))"
    else
        _missing="${_missing} git"
    fi

    if has_native_cmd curl; then
        install_chezmoi_official
        install_mise_official
    else
        _missing="${_missing} chezmoi mise"
    fi

    if [ -n "$_missing" ]; then
        err "Missing required tools on unsupported distro:${_missing}. Please install them manually and re-run."
        return 1
    fi
}

delegate_windows_shell() {
    log "Detected Windows shell environment ($1); delegating to PowerShell..."
    _ps_bin=""
    if command -v powershell.exe >/dev/null 2>&1; then
        _ps_bin="powershell.exe"
    elif command -v pwsh >/dev/null 2>&1; then
        _ps_bin="pwsh"
    else
        err "Neither powershell.exe nor pwsh was found on PATH."
        return 1
    fi

    _local_ps1=""
    if [ -n "${SETUP_LOCAL_DIR:-}" ] && [ -f "${SETUP_LOCAL_DIR}/setup.ps1" ]; then
        _local_ps1="${SETUP_LOCAL_DIR}/setup.ps1"
    elif [ -f "$0" ]; then
        _script_dir="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
        if [ -f "${_script_dir}/setup.ps1" ]; then
            _local_ps1="${_script_dir}/setup.ps1"
        fi
    fi

    if [ -n "$_local_ps1" ]; then
        _win_path="$_local_ps1"
        if command -v cygpath >/dev/null 2>&1; then
            _win_path="$(cygpath -w "$_local_ps1")"
        fi
        exec "$_ps_bin" -NoProfile -ExecutionPolicy Bypass -File "$_win_path"
    fi

    _ps1_url="https://raw.githubusercontent.com/${DOTFILES_REPO}/${SETUP_REF}/setup.ps1"
    exec "$_ps_bin" -NoProfile -ExecutionPolicy Bypass -Command \
        "[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12; Invoke-RestMethod -Uri '${_ps1_url}' | Invoke-Expression"
}

apply_dotfiles() {
    _cm_src="${XDG_DATA_HOME:-${HOME}/.local/share}/chezmoi"
    if [ -d "${_cm_src}/.git" ]; then
        log "Existing chezmoi checkout detected at ${_cm_src}; updating and applying..."
        run_cmd chezmoi update --init
    else
        log "Initializing and applying ${DOTFILES_REPO} via chezmoi..."
        run_cmd chezmoi init --apply "https://github.com/${DOTFILES_REPO}.git"
    fi
}

main() {
    _os="${SETUP_OS_OVERRIDE:-$(uname -s)}"

    case "$_os" in
        MINGW* | MSYS* | CYGWIN*)
            delegate_windows_shell "$_os"
            exit 0
            ;;
        Darwin*)
            detect_sudo
            log "Platform: macOS"
            install_prereqs_macos
            ;;
        Linux*)
            detect_sudo
            _distro="$(detect_linux_distro)"
            if is_wsl; then
                log "Platform: Linux (WSL - distro family: ${_distro})"
            else
                log "Platform: Linux (distro family: ${_distro})"
            fi
            case "$_distro" in
                arch) install_prereqs_arch ;;
                debian) install_prereqs_debian ;;
                fedora) install_prereqs_fedora ;;
                suse) install_prereqs_suse ;;
                *) install_prereqs_unknown ;;
            esac
            ;;
        *)
            err "Unsupported OS: $(uname -a)"
            exit 1
            ;;
    esac

    apply_dotfiles

    log "Setup complete! Please open a new terminal session so shell and PATH changes take effect."
}

main "$@"
