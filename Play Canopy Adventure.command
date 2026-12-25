#!/bin/zsh
set -eu
cd "${0:A:h}"

# Finder starts with a limited PATH. Prefer an explicit override or the
# shell's Godot, then the installed macOS application.
engine=${GODOT:-${commands[godot]:-/Applications/Godot.app/Contents/MacOS/Godot}}
if ! command -v "$engine" >/dev/null 2>&1; then
    print -u2 "Install Godot 4.8, set GODOT to its executable or open build/delivery/Canopy Adventure.app."
    exit 1
fi

mkdir -p build/home
HOME="$PWD/build/home" "$engine" --headless --path game --log-file "$PWD/build/godot.log" --import
exec "$engine" --path game "$@"
