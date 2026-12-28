#!/bin/sh
set -eu
script="$(dirname "$0")/setup_data.py"
# Finder may put Apple's system Python ahead of the python.org installer.
if [ -x /Library/Frameworks/Python.framework/Versions/Current/bin/python3 ]; then
  exec /Library/Frameworks/Python.framework/Versions/Current/bin/python3 "$script" "$@"
fi
if ! command -v python3 >/dev/null; then
  echo "Install Python 3.11 or newer from https://www.python.org/downloads/ first."
  exit 1
fi
exec python3 "$script" "$@"
