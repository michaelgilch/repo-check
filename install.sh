#!/usr/bin/env bash
# Install the repo-check TOOL only: symlink the executable onto PATH and seed
# the config. Idempotent.
#
# This installs nothing desktop-specific. The polybar alert, jgmenu, and the
# scheduled timer live in ~/dotfiles (helper scripts deploy via deploy.sh; the
# systemd units live in ~/dotfiles/systemd/user/). See README.md.
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/bin"
CFG="$HOME/.config/repo-check"

mkdir -p "$BIN" "$CFG" "$HOME/.local/state/repo-check"

ln -sf "$SRC/repo-check" "$BIN/repo-check"
echo "linked $BIN/repo-check -> $SRC/repo-check"

if [[ ! -f "$CFG/config.toml" ]]; then
    cp "$SRC/config.example.toml" "$CFG/config.toml"
    echo "created $CFG/config.toml (edit your scan_dirs / repos)"
else
    echo "kept existing $CFG/config.toml"
fi

echo
echo "Tool installed. Try:"
echo "  repo-check run             # check now (human report + report.json)"
echo "  repo-check run --json      # machine-readable report on stdout"
echo "  repo-check run --no-fetch  # instant, no network"
echo "  repo-check list            # list discovered repos"
echo
echo "For scheduled runs + the polybar/jgmenu alert, see the desktop wiring in"
echo "  ~/dotfiles  (bin/repo-check-* and systemd/user/repo-check.*)"
