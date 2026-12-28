#!/bin/bash, exec flags = ./godot-nvim.sh {line} "{file}"

nvim --server /tmp/godot-nvim.pipe --remote-send "<Esc>:edit +$1 $2<CR>"