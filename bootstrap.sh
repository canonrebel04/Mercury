#!/bin/bash

# Copyright (c) 2024 Alex313031.

set -euo pipefail

MERCURY_SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "${MERCURY_SRC_DIR}/scripts/lib.sh"

BOOTSTRAP_URL=https://raw.githubusercontent.com/mozilla-firefox/firefox/refs/heads/main/python/mozboot/bin/bootstrap.py

say ""
say "${bold}${GRE}Script to clone and initialize the Mozilla source tree.${c0}"
say "${bold}${YEL}Use the --win flag for Windows.${c0}"
say "${bold}${YEL}Use the --linux flag for Linux.${c0}"
say "${bold}${YEL}Use the --mac flag for MacOS.${c0}"

# Download Mozilla's bootstrap.py into $1 and run it (it clones the git tree).
bootstrap_into () {
	cd "$1" || die "Failed to cd to $1"
	say ""
	say "${YEL}Bootstrapping Mozilla Repo..."
	say ""
	tty_reset
	curl -fsSLO "${BOOTSTRAP_URL}"
	python3 bootstrap.py --vcs=git
}
case "${1:-}" in
	--win) mkdir -p /c/mozilla-source/; bootstrap_into /c/mozilla-source/;;
	--linux|--mac) bootstrap_into "${HOME}";;
	"") ;;
	*) say "${RED}Unknown option: $1 (use --win, --linux or --mac)${c0}" >&2; exit 2;;
esac

tty_reset
