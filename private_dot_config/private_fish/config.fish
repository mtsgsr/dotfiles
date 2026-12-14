# Environment variables
set -gx EDITOR nvim
set -gx PAGER more
set -g fish_greeting ""

# Functions
if status is-interactive
    # Commands to run in interactive sessions can go here
end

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
    eza -l --icons --group-directories-first --no-user --no-permissions -h --time-style '+%d/%m/%Y %H:%M'
end

function lsa
    eza -l -a --icons --group-directories-first --no-user --no-permissions -h --time-style '+%d/%m/%Y %H:%M'
end

# PATH additions
fish_add_path -g ~/.local/bin
if test -d /opt/homebrew/bin
    fish_add_path -g /opt/homebrew/bin
end
if test -d /usr/local/bin
    fish_add_path -g /usr/local/bin
end

# Shell integrations
if type -q mise
    mise activate fish | source
end
if type -q zoxide
    zoxide init fish | source
end
if type -q starship
    starship init fish | source
end
