#!/bin/bash

# Copyright (c) 2024 Alex313031.

set -euo pipefail

MERCURY_SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "${MERCURY_SRC_DIR}/scripts/lib.sh"

displayHelp () {
	say ""
	say "${bold}${GRE}Script to run Mercury in dev mode.${c0}"
	say ""
}
parse_help_only displayHelp "$@"

resolve_hg_src_dir

say ""
say "${bold}${GRE}Script to run Mercury in dev mode.${c0}"
say ""
tty_reset

cd "${HG_SRC_DIR}" || die "Failed to cd to ${HG_SRC_DIR}"
./mach run
