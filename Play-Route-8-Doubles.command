#!/bin/zsh
set -eu
cd "${0:A:h}"
export POKEPORT_IDENTITY=field-rush-firered-doubles
export POKEPORT_VERSION=firered
unset POKEPORT_DRIVER POKEPORT_AUTOPILOT POKEPORT_IMPORT_ONLY POKEPORT_SPEED
exec "$PWD/.local/love.app/Contents/MacOS/love" "$PWD/.local/engine" --game=firered
