#!/bin/bash

# Copyright (c) 2024 Alex313031.

set -euo pipefail

MERCURY_SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "${MERCURY_SRC_DIR}/scripts/lib.sh"

# One row per target flag: flag | mozconfig suffix | label | steps
# steps: car = check for the macOS Assets.car, ffp = apply patches/optional/
# ffp-contract-fast.patch, midl = apply patches/optional/win-cross-midl-clang-cl.patch,
# android = copy the Fenix assets.
TARGETS=(
	"--win|win|Windows (Native Build)|"
	"--cross|win-cross|Windows (Cross Compile)|"
	"--sse3|sse3|SSE3|"
	"--win-sse3|win-sse3|Windows SSE3|"
	"--sse4|sse4|SSE4.1|"
	"--win-sse4|win-sse4|Windows SSE4.1|"
	"--avx2|avx2|AVX2|ffp"
	"--win-avx2|win-avx2|Windows AVX2|ffp"
	"--cross-avx2|win-avx2-cross|Windows AVX2 (Cross Compile)|ffp midl"
	"--debug|debug|debug|"
	"--win-debug|win-debug|Windows debug|"
	"--mac|macos-x64|MacOS x64|car ffp"
	"--mac-arm|macos-arm64|MacOS ARM64|car"
	"--mac-cross|macos-x64-cross|MacOS x64 (Cross Compile)|car ffp"
	"--mac-arm-cross|macos-arm64-cross|MacOS ARM64 (Cross Compile)|car"
	"--arm64|arm64|Linux ARM64|ffp"
	"--raspi|arm64|Linux ARM64|ffp"
	"--android|android-arm64|Android ARM64 (GeckoView + Fenix)|ffp android"
	"--android-x86_64|android-x86_64|Android x86_64 (GeckoView + Fenix)|ffp android"
)

# --help
displayHelp () {
	say ""
	say "${bold}${GRE}Script to copy Mercury source files over the Mozilla source tree.${c0}"
	say "${bold}${YEL}  Use the --win flag to copy the Windows mozconfig${c0}"
	say "${bold}${YEL}  Use the --cross flag to copy the Windows cross-compile mozconfig${c0}"
	say "${bold}${YEL}  Use the --cross-avx2 flag to copy the Windows AVX2 cross-compile mozconfig${c0}"
	say "${bold}${YEL}  Use the --sse3 flag to make an SSE3 build${c0}"
	say "${bold}${YEL}  Use the --win-sse3 flag to make an SSE3 Windows build${c0}"
	say "${bold}${YEL}  Use the --sse4 flag to make an SSE4.1 build${c0}"
	say "${bold}${YEL}  Use the --win-sse4 flag to make an SSE4.1 Windows build${c0}"
	say "${bold}${YEL}  Use the --avx2 flag to make an AVX2 build${c0}"
	say "${bold}${YEL}  Use the --win-avx2 flag to make an AVX2 Windows build${c0}"
	say "${bold}${YEL}  Use the --debug flag to make a debug Linux build${c0}"
	say "${bold}${YEL}  Use the --win-debug flag to make a debug Windows build${c0}"
	say "${bold}${YEL}  Use the --mac flag to make a MacOS x64 build${c0}"
	say "${bold}${YEL}  Use the --mac-arm flag to make a MacOS arm64 build${c0}"
	say "${bold}${YEL}  Use the --mac-cross flag to to copy the MacOS x64 cross-compile mozconfig${c0}"
	say "${bold}${YEL}  Use the --mac-arm-cross flag to to copy the MacOS arm64 cross-compile mozconfig${c0}"
	say "${bold}${YEL}  Use the --arm64 or --raspi flag to make a Linux arm64 build${c0}"
	say "${bold}${YEL}  Use the --android flag to make an Android ARM64 (GeckoView + Fenix) build${c0}"
	say "${bold}${YEL}  Use the --android-x86_64 flag to make an Android x86_64 build${c0}"
	say "${bold}${YEL}  Use the --help or -h flag to show this help${c0}"
	say "${bold}${CYA}  Env overrides: MERCURY_FAST_BUILD=1, MERCURY_PGO_PROFILE=/abs/merged.profdata, MERCURY_LTO_MODE, MERCURY_BOLT=1${c0}"
	say "${bold}${CYA}  Multi-platform release pipeline: scripts/build-release.sh --help${c0}"
	say ""
}

# Pick the target row for the (single, optional) flag.
flag="${1:-}"
case "${flag}" in
	--help|-h) displayHelp; exit 0;;
esac
suffix="" label="" steps=""
if [ -n "${flag}" ]; then
	for row in "${TARGETS[@]}"; do
		IFS='|' read -r row_flag row_suffix row_label row_steps <<<"${row}"
		if [ "${row_flag}" = "${flag}" ]; then suffix=${row_suffix} label=${row_label} steps=${row_steps}; fi
	done
	if [ -z "${suffix}" ]; then
		say "${RED}Unknown option: ${flag} (use --help)${c0}" >&2
		exit 2
	fi
	if [ $# -gt 1 ]; then
		say "${RED}Too many arguments: only one target flag is accepted (use --help)${c0}" >&2
		exit 2
	fi
fi

resolve_hg_src_dir

say ""
say "${YEL}Copying Mercury source files over the Mozilla tree...${c0}"

# Sanity check: make sure HG_SRC_DIR really is a Firefox source checkout.
require_mach_tree

cd "${MERCURY_SRC_DIR}"

# Mercury's changes to upstream Firefox files are kept as small patches, so
# that newer upstream code (including security fixes) is never overwritten.
# series_applied (scripts/lib.sh) detects a tree that already has the whole
# series, so re-running setup.sh is a no-op for the patches.
if [ "${MERCURY_RELEASE_PATCHES_APPLIED:-0}" != 1 ]; then
	MERCURY_PATCHES=("${MERCURY_SRC_DIR}"/patches/firefox/*.patch)
	if series_applied "${MERCURY_PATCHES[@]}"; then
		say "${YEL}All ${#MERCURY_PATCHES[@]} Mercury patches are already applied, skipping${c0}"
	else
		for p in "${MERCURY_PATCHES[@]}"; do
			apply_patch "${p}"
		done
	fi
fi

# Mercury-only files (branding, icons, policies, etc.) are copied as-is.
cp -r -v ./app/. "${HG_SRC_DIR}/browser/app/"
cp -r -v ./browser/. "${HG_SRC_DIR}/browser/"
cp -r -v ./build/. "${HG_SRC_DIR}/build/"
cp -r -v ./devtools/. "${HG_SRC_DIR}/devtools/"
cp -r -v ./other-licenses/. "${HG_SRC_DIR}/other-licenses/"
mkdir -p -v "${HG_SRC_DIR}/policies"
cp -r -v ./policies/. "${HG_SRC_DIR}/policies/"
# The mozconfigs include shared settings via $topsrcdir/mozconfig.d/.
mkdir -p -v "${HG_SRC_DIR}/mozconfig.d"
cp -r -v ./mozconfigs/mozconfig.d/. "${HG_SRC_DIR}/mozconfig.d/"
cp -v ./mozconfigs/mozconfig "${HG_SRC_DIR}"

# macOS: Firefox 159+ expects browser/branding/<brand>/Assets.car (compiled
# app icon). It can only be generated on macOS (see infra/make_assets_car.sh).
# If Mercury's branding doesn't have one yet, stop requiring it so the build
# falls back to the Mercury firefox.icns.
macAssetsCar () {
	if [ -f "${MERCURY_SRC_DIR}/browser/branding/mercury/Assets.car" ]; then
		say "${GRE}Using Mercury Assets.car for the macOS app icon${c0}"
	else
		say "${YEL}WARNING: browser/branding/mercury/Assets.car is missing; using firefox.icns only.${c0}"
		say "${YEL}Run infra/make_assets_car.sh on a Mac to generate it.${c0}"
		apply_patch "${MERCURY_SRC_DIR}/patches/optional/macos-no-assets-car.patch"
	fi
}

copyAndroidAssets () {
	local fenix="${HG_SRC_DIR}/mobile/android/fenix/app/src"
	if [ -d "./android/res" ]; then
		rm -f \
			"${fenix}/main/res/drawable-nodpi/ic_wordmark_text_normal.xml" \
			"${fenix}/main/res/drawable-nodpi/ic_wordmark_text_private.xml" \
			"${fenix}/main/res/drawable-night/ic_logo_wordmark_normal.xml"
		cp -r ./android/res/. "${fenix}/main/res/"
		cp -r ./android/res/. "${fenix}/release/res/"
	fi
	if [ -d "./android/java" ]; then
		cp -r ./android/java/. "${fenix}/main/java/"
	fi
}

# Install the selected target's mozconfig (the default one is already in place).
if [ -n "${suffix}" ]; then
	case " ${steps} " in *" car "*) macAssetsCar;; esac
	say ""
	say "${GRE}Copying ${label} mozconfig${c0}"
	say ""
	case " ${steps} " in *" ffp "*) apply_patch "${MERCURY_SRC_DIR}/patches/optional/ffp-contract-fast.patch";; esac
	case " ${steps} " in *" midl "*) apply_patch "${MERCURY_SRC_DIR}/patches/optional/win-cross-midl-clang-cl.patch";; esac
	case " ${steps} " in *" android "*) copyAndroidAssets;; esac
	cp -v "./mozconfigs/mozconfig-${suffix}" "${HG_SRC_DIR}/mozconfig"
fi

say ""
say "${GRE}Done!"
say ""
say "${GRE}Enjoy Mercury!"
tty_reset
