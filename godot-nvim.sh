#!/bin/bash

SOCKET="/tmp/godot-nvim.pipe"

# Start Neovim if it isn't already running
if ! nvim --server "$SOCKET" --remote-expr "1" >/dev/null 2>&1; then
    rm -f "$SOCKET"

    nvim --listen "$SOCKET" &

    # Wait for Neovim to become available
    for i in {1..50}; do
        if nvim --server "$SOCKET" --remote-expr "1" >/dev/null 2>&1; then
            break
        fi
        sleep 0.1
    done
fi

# Open the requested file at the requested line
nvim --server "$SOCKET" --remote-send "<Esc>:edit +$1 $2<CR>"