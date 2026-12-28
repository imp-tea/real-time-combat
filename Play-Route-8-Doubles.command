#!/bin/zsh
set -eu
print -r -- "Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)"
cd "${0:A:h}"
export POKEPORT_IDENTITY=real-time-combat-firered-doubles
export POKEPORT_VERSION=firered
unset POKEPORT_DRIVER POKEPORT_AUTOPILOT POKEPORT_IMPORT_ONLY POKEPORT_SPEED
exec "$PWD/.local/love.app/Contents/MacOS/love" "$PWD/.local/engine" --game=firered
