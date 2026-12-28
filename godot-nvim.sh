#!/usr/bin/env bash

# Godot exec flags:
# ./godot-nvim.sh {line} "{file}"

LINE="${1:-1}"
FILE="${2}"

NVIM="nvim"
SERVER="/tmp/godot-nvim.sock"

# Ensure line is a valid positive integer
if ! [[ "$LINE" =~ ^[0-9]+$ ]] || (( LINE < 1 )); then
    LINE=1
fi

# Check whether Neovim is already running
if ! "$NVIM" --server "$SERVER" --remote-expr "1" >/dev/null 2>&1; then

    # Start Neovim in a new terminal window
    if command -v kitty >/dev/null 2>&1; then
        kitty nvim --listen "$SERVER" &
    elif command -v alacritty >/dev/null 2>&1; then
        alacritty -e nvim --listen "$SERVER" &
    elif command -v xterm >/dev/null 2>&1; then
        xterm -e nvim --listen "$SERVER" &
    else
        echo "No supported terminal emulator found."
        exit 1
    fi

    # Wait for the Neovim server to become available
    CONNECTED=false

    for ((i = 0; i < 50; i++)); do
        sleep 0.2

        if "$NVIM" --server "$SERVER" --remote-expr "1" >/dev/null 2>&1; then
            CONNECTED=true
            break
        fi
    done

    if [[ "$CONNECTED" != true ]]; then
        echo "Could not start Neovim server."
        exit 1
    fi
fi

# Open the requested file in the existing instance
"$NVIM" --server "$SERVER" --remote-send \
    "<Cmd>execute 'edit' fnameescape('$FILE')<CR><Cmd>call cursor($LINE, 1)<CR>"