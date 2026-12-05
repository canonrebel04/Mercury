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

# Tip of tree (Nightly). For development only, never for releases.
MERCURY_BRANCH="main"
sync_tree branch "${MERCURY_BRANCH}"
