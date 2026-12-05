#!/bin/bash

# Copyright (c) 2024 Alex313031.

set -euo pipefail

MERCURY_SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "${MERCURY_SRC_DIR}/scripts/lib.sh"

# --help
displayHelp () {
	say ""
	say "${bold}${GRE}Script to build Mercury Browser.${c0}"
	say "${underline}${YEL}Usage:${c0} build.sh [--fast]"
	say "  ${YEL}--fast${c0}    Set MERCURY_FAST_BUILD=1 (disables PGO, LTO, BOLT, and geckodriver; -O2; Rust cgu=16)"
	say ""
	say "Environment variables:"
	say "  ${CYA}MOZ_MAKE_FLAGS=\"-j#\"${c0}          Parallel job count"
	say "  ${CYA}MERCURY_FAST_BUILD=1${c0}          Fast developer iteration mode"
	say "  ${CYA}MERCURY_PGO_PROFILE=/abs/path${c0} Reuse shared merged.profdata (Cross-PGO)"
	say "  ${CYA}MERCURY_LTO_MODE=full|cross,full|thin|off${c0}"
	say "  ${CYA}MERCURY_BOLT=1${c0}                Emit ELF relocations (-Wl,--emit-relocs) for scripts/bolt-optimize.sh"
	say ""
	say "For multi-platform Profile-Once Cross-PGO + Full-LTO + BOLT releases, see ${CYA}scripts/build-release.sh --help${c0}."
	say ""
}
for arg in "$@"; do
	case "$arg" in
		--help|-h) displayHelp; exit 0;;
		--fast) export MERCURY_FAST_BUILD=1;;
		*) die "${RED}Unknown option: ${arg} (use --help)${c0}";;
	esac
done

resolve_hg_src_dir

say ""
say "${GRE}Building Mercury..."
say "${CYA}"

cd "${HG_SRC_DIR}" || die "Failed to cd to ${HG_SRC_DIR}"

build_status=0
./mach build -v || build_status=$?
tty_reset
if [ $build_status -ne 0 ]; then
	die "${RED}Build failed with exit code ${build_status}${c0}"
fi

say ""
say "${GRE}${bold}Build Completed!"
say "${GRE}${bold}You can now run \`./package.sh\` to generate installation packages."
tty_reset
