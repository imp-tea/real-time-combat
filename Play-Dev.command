#!/bin/zsh
# Install a standalone copy on the Desktop beside the real-time-combat folder.
set -euo pipefail
if [[ -t 1 ]]; then printf '\033]0;Real Time Combat — DEV\007'; fi
print -r -- "Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC (https://github.com/bryanthaboi/gen1recomp)"
cd "${0:A:h}"
if [[ -d real-time-combat/.git ]]; then cd real-time-combat; fi
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
repo="$PWD"
if [[ "$(git branch --show-current)" == dev ]]; then
  # Include edits being tested before commit.
  python3 dev_launcher.py "$repo" "$@"
else
  # Keep the current checkout and any pending edits untouched.
  snapshot="$(mktemp -d "${TMPDIR:-/tmp}/rtc-dev.XXXXXXXX")"
  trap 'rm -rf -- "$snapshot"' EXIT
  git archive refs/heads/dev | tar -x -C "$snapshot"
  python3 "$snapshot/dev_launcher.py" "$repo" "$@"
fi
