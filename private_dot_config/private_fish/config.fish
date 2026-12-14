# Environment variables
set -gx EDITOR nvim
set -gx PAGER more
set -g fish_greeting ""

# PATH additions
fish_add_path -g ~/.local/bin
if test -d /opt/homebrew/bin
    fish_add_path -g /opt/homebrew/bin
end
if test -d /usr/local/bin
    fish_add_path -g /usr/local/bin
end

# Functions
function rr
    source ~/.config/fish/config.fish
end

function h
    cd ~
end

function c
    clear
end

function q
    exit
end

function ls
    eza -l --icons --group-directories-first --no-user --no-permissions -h --time-style '+%d/%m/%Y %H:%M' $argv
end

function lsa
    eza -l -a --icons --group-directories-first --no-user --no-permissions -h --time-style '+%d/%m/%Y %H:%M' $argv
end

# Shell integrations
if status is-interactive
    if type -q mise
        mise activate fish | source
    end
    if type -q zoxide
        zoxide init fish | source
    end
else
    if type -q mise
        mise activate fish --shims | source
    end
end
