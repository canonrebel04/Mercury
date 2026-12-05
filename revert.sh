#!/bin/bash

# Copyright (c) 2024 Alex313031.

set -euo pipefail

MERCURY_SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "${MERCURY_SRC_DIR}/scripts/lib.sh"

displayHelp () {
	say ""
	say "${bold}${GRE}Script to restore the Mozilla repo to a vanilla state.${c0}"
	say "${bold}${YEL}Useful for making changes without updating the Firefox version.${c0}"
	say ""
}
parse_help_only displayHelp "$@"

resolve_hg_src_dir
# Refuse to run destructive commands anywhere but a Firefox git checkout.
require_git_tree

say ""
say "${bold}${GRE}Script to restore the Mozilla repo to a vanilla state.${c0}"
say "${bold}${YEL}Useful for making changes without updating the Firefox version.${c0}"
say ""
say "${YEL}Removing/reverting changes made by Mercury to the Mozilla repo...${c0}"
wipe_tree
git checkout --force -- .
say ""
say "${GRE}Done! ${YEL}You can now run ./setup.sh or make changes.${c0}"
tty_reset
