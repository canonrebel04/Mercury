#!/bin/bash

# Copyright (c) 2024 Alex313031.

set -euo pipefail

MERCURY_SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "${MERCURY_SRC_DIR}/scripts/lib.sh"

displayHelp () {
	say ""
	say "${bold}${GRE}Script to Rebase/Sync the Mozilla repo.${c0}"
	say ""
}
parse_help_only displayHelp "$@"

resolve_hg_src_dir
# Refuse to run destructive commands anywhere but a Firefox git checkout.
require_git_tree

# Firefox release tag Mercury is based on (Firefox 162.0b5).
MERCURY_BRANCH="FIREFOX_162_0b5_RELEASE"
sync_tree tag "${MERCURY_BRANCH}"
