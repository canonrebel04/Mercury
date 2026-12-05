#!/bin/bash

# Copyright (c) 2024 Alex313031.

set -euo pipefail

MERCURY_SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "${MERCURY_SRC_DIR}/scripts/lib.sh"

# --help
displayHelp () {
	say ""
	say "${bold}${GRE}Script to package Mercury Browser.${c0}"
	say "${underline}${YEL}Usage:${c0} package.sh"
	say "You can also run ${CYA}export MOZ_MAKE_FLAGS=\"-j#\"${c0} where # is the number of jobs."
	say ""
}
parse_help_only displayHelp "$@"

resolve_hg_src_dir

say ""
say "${YEL}Packaging Mercury.."
say "${GRE}"
cd "${HG_SRC_DIR}" || die "Failed to cd to ${HG_SRC_DIR}"

pkg_status=0
./mach package -v || pkg_status=$?
tty_reset
if [ $pkg_status -ne 0 ]; then
	die "${RED}Packaging failed with exit code ${pkg_status}${c0}"
fi

say "${GRE}${bold}Done. ${YEL}${bold}You can find the generated package(s) in:"
found_pkg=0
for cand in \
	"${HG_SRC_DIR}"/obj-*/dist/mercury-*.tar.xz \
	"${HG_SRC_DIR}"/obj-*/dist/install/sea/mercury-*.installer.exe \
	"${HG_SRC_DIR}"/obj-*/dist/mercury-*.win64.zip \
	"${HG_SRC_DIR}"/obj-*/dist/mercury-*.dmg \
	"${HG_SRC_DIR}"/obj-*/gradle/build/mobile/android/fenix/app/outputs/apk/*/*.apk \
	"${HG_SRC_DIR}"/obj-*/dist/*.apk; do
	if [ -f "$cand" ]; then
		printf '%s\n' "$cand"
		found_pkg=1
	fi
done
if [ $found_pkg -eq 0 ]; then
	printf '%s\n' "${HG_SRC_DIR}/obj-*/dist/"
fi
tty_reset
