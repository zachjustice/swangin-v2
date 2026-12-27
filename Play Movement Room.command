#!/bin/zsh
set -eu
exec "${0:A:h}/Play Canopy Adventure.command" "$@" -- --canyon --no-save
