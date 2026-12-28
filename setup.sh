#!/bin/sh
set -eu

DOTFILES_REPO="${DOTFILES_REPO:-mtsgsr/dotfiles}"
DRY_RUN="${DRY_RUN:-0}"

# Ensure user-local binaries take precedence (especially on WSL).
case ":${PATH}:" in
    *":${HOME}/.local/bin:"*) ;;
    *) PATH="${HOME}/.local/bin:${PATH}" ;;
esac
export PATH

log() { printf '[setup] %s\n' "$*" >&2; }
ok() { printf '[ok] %s\n' "$*" >&2; }
err() { printf '[error] %s\n' "$*" >&2; }

run_cmd() {
    if [ "${DRY_RUN}" = "1" ]; then
        printf '[dry-run] Would run:' >&2
        for _arg in "$@"; do
            printf ' %s' "$_arg" >&2
        done
        printf '\n' >&2
        return 0
    fi
    "$@"
}

is_wsl() {
    [ -n "${WSL_DISTRO_NAME:-}" ] ||
        { [ -r /proc/version ] && grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; }
}

has_native_cmd() {
    _path="$(command -v "$1" 2>/dev/null || true)"
    [ -n "$_path" ] || return 1
    case "$_path" in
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

detect_distro() {
    _id=""
    _like=""
    if [ -r /etc/os-release ]; then
        while IFS='=' read -r _k _v || [ -n "$_k" ]; do
            case "$_k" in
                ID) _id="$(printf '%s' "$_v" | tr -d "\"'" | tr '[:upper:]' '[:lower:]')" ;;
                ID_LIKE) _like="$(printf '%s' "$_v" | tr -d "\"'" | tr '[:upper:]' '[:lower:]')" ;;
            esac
        done < /etc/os-release
    fi

    case " ${_id} ${_like} " in
        *" arch "* | *" manjaro "* | *" endeavouros "* | *" cachyos "* | *" garuda "*) printf 'arch\n'; return 0 ;;
        *" debian "* | *" ubuntu "* | *" pop "* | *" linuxmint "* | *" kali "* | *" raspbian "*) printf 'debian\n'; return 0 ;;
        *" fedora "* | *" rhel "* | *" centos "* | *" rocky "* | *" almalinux "*) printf 'fedora\n'; return 0 ;;
        *" suse "* | *" opensuse "* | *" opensuse-tumbleweed "* | *" opensuse-leap "* | *" sles "*) printf 'suse\n'; return 0 ;;
    esac

    if has_native_cmd pacman; then printf 'arch\n'
    elif has_native_cmd apt-get; then printf 'debian\n'
    elif has_native_cmd dnf; then printf 'fedora\n'
    elif has_native_cmd zypper; then printf 'suse\n'
    else printf 'unknown\n'
    fi
}

install_chezmoi() {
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
    _installer="$(mktemp "${TMPDIR:-/tmp}/get-chezmoi.XXXXXX.sh")"
    trap 'rm -f "${_installer:-}"' EXIT INT TERM
    curl -fsLS https://get.chezmoi.io -o "$_installer"
    sh "$_installer" -b "${HOME}/.local/bin"
    rm -f "$_installer"
    trap - EXIT INT TERM
}

install_prereqs() {
    _distro="$1"
    set --

    for _cmd in curl git; do
        if has_native_cmd "$_cmd"; then
            ok "$_cmd already installed ($(command -v "$_cmd"))"
        else
            set -- "$@" "$_cmd"
        fi
    done

    if [ "$_distro" = "debian" ]; then
        if dpkg-query -W -f='${Status}\n' ca-certificates 2>/dev/null | grep -qx 'install ok installed'; then
            ok "ca-certificates already installed"
        else
            set -- "$@" ca-certificates
        fi
    fi

    if [ "$_distro" = "arch" ]; then
        if has_native_cmd chezmoi; then
            ok "chezmoi already installed ($(command -v chezmoi))"
        else
            set -- "$@" chezmoi
        fi
    fi

    if [ "$#" -gt 0 ]; then
        log "Installing missing ${_distro} prerequisites: $*"
        case "$_distro" in
            arch) run_priv pacman -Sy --needed --noconfirm "$@" ;;
            debian)
                run_priv apt-get update
                run_priv env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"
                ;;
            fedora) run_priv dnf install -y "$@" ;;
            suse) run_priv zypper --non-interactive --gpg-auto-import-keys install "$@" ;;
            *)
                err "Unsupported Linux distribution; install missing tools manually: $*"
                return 1
                ;;
        esac
    fi

    if [ "$_distro" != "arch" ]; then
        install_chezmoi
    fi
}

apply_dotfiles() {
    _src="${XDG_DATA_HOME:-${HOME}/.local/share}/chezmoi"
    if [ -d "${_src}/.git" ]; then
        log "Existing chezmoi checkout detected at ${_src}; updating and applying..."
        run_cmd chezmoi update --init
    else
        log "Initializing and applying ${DOTFILES_REPO} via chezmoi..."
        run_cmd chezmoi init --apply "https://github.com/${DOTFILES_REPO}.git"
    fi
}

main() {
    if [ "$(uname -s)" != "Linux" ]; then
        err "setup.sh only supports Linux and WSL. On Windows, run setup.ps1."
        exit 1
    fi

    detect_sudo
    _distro="$(detect_distro)"
    if is_wsl; then
        log "Platform: Linux (WSL - distro family: ${_distro})"
    else
        log "Platform: Linux (distro family: ${_distro})"
    fi

    install_prereqs "$_distro"
    apply_dotfiles

    log "Setup complete! Please open a new terminal session so shell and PATH changes take effect."
}

main "$@"
