#!/bin/bash

# Copyright (c) 2024 Alex313031.

YEL='\033[1;33m' # Yellow
CYA='\033[1;96m' # Cyan
RED='\033[1;31m' # Red
GRE='\033[1;32m' # Green
c0='\033[0m' # Reset Text
bold='\033[1m' # Bold Text
underline='\033[4m' # Underline Text

# Error handling
yell() { echo "$0: $*" >&2; }
die() { yell "$*"; exit 111; }
try() { "$@" || die "${RED}Failed $*"; }

# --help
displayHelp () {
	printf "\n" &&
	printf "${bold}${GRE}Script to copy Mercury source files over the Mozilla source tree.${c0}\n" &&
	printf "${bold}${YEL}  Use the --win flag to copy the Windows mozconfig${c0}\n" &&
	printf "${bold}${YEL}  Use the --cross flag to copy the Windows cross-compile mozconfig${c0}\n" &&
	printf "${bold}${YEL}  Use the --cross-avx2 flag to copy the Windows AVX2 cross-compile mozconfig${c0}\n" &&
	printf "${bold}${YEL}  Use the --sse3 flag to make an SSE3 build${c0}\n" &&
	printf "${bold}${YEL}  Use the --win-sse3 flag to make an SSE3 Windows build${c0}\n" &&
	printf "${bold}${YEL}  Use the --sse4 flag to make an SSE4.1 build${c0}\n" &&
	printf "${bold}${YEL}  Use the --win-sse4 flag to make an SSE4.1 Windows build${c0}\n" &&
	printf "${bold}${YEL}  Use the --avx2 flag to make an AVX2 build${c0}\n" &&
	printf "${bold}${YEL}  Use the --win-avx2 flag to make an AVX2 Windows build${c0}\n" &&
	printf "${bold}${YEL}  Use the --debug flag to make a debug Linux build${c0}\n" &&
	printf "${bold}${YEL}  Use the --win-debug flag to make a debug Windows build${c0}\n" &&
	printf "${bold}${YEL}  Use the --mac flag to make a MacOS x64 build${c0}\n" &&
	printf "${bold}${YEL}  Use the --mac-arm flag to make a MacOS arm64 build${c0}\n" &&
	printf "${bold}${YEL}  Use the --mac-cross flag to to copy the MacOS x64 cross-compile mozconfig${c0}\n" &&
	printf "${bold}${YEL}  Use the --mac-arm-cross flag to to copy the MacOS arm64 cross-compile mozconfig${c0}\n" &&
	printf "${bold}${YEL}  Use the --arm64 or --raspi flag to make a Linux arm64 build${c0}\n" &&
	printf "${bold}${YEL}  Use the --android flag to make an Android ARM64 (GeckoView + Fenix) build${c0}\n" &&
	printf "${bold}${YEL}  Use the --android-x86_64 flag to make an Android x86_64 build${c0}\n" &&
	printf "${bold}${YEL}  Use the --help or -h flag to show this help${c0}\n" &&
	printf "${bold}${CYA}  Env overrides: MERCURY_FAST_BUILD=1, MERCURY_PGO_PROFILE=/abs/merged.profdata, MERCURY_LTO_MODE, MERCURY_BOLT=1${c0}\n" &&
	printf "${bold}${CYA}  Multi-platform release pipeline: scripts/build-release.sh --help${c0}\n" &&
	printf "\n"
}
case $1 in
	--help) displayHelp; exit 0;;
esac
case $1 in
	-h) displayHelp; exit 0;;
esac

# mozilla source dir env variable
if [ -z "${HG_SRC_DIR}" ]; then 
    HG_SRC_DIR="$HOME/mozilla-unified"
    export HG_SRC_DIR
else 
    HG_SRC_DIR="${HG_SRC_DIR}"
    export HG_SRC_DIR
fi

printf "\n" &&
printf "${YEL}Copying Mercury source files over the Mozilla tree...${c0}\n" &&

# Sanity check: make sure HG_SRC_DIR really is a Firefox source checkout.
if [ ! -f "${HG_SRC_DIR}/mach" ]; then
	printf "${RED}${HG_SRC_DIR} does not look like a Firefox source tree (no ./mach). Aborting.${c0}\n"
	exit 1
fi

# Applies one Mercury patch to the Firefox tree. Fails loudly (and aborts
# setup.sh) if the patch does not apply cleanly, e.g. because the upstream
# Firefox file changed. Already-applied patches are skipped so setup.sh can be
# re-run.
applyPatch () {
	local patch_file="$1"
	if (cd "${HG_SRC_DIR}" && git apply --check "${patch_file}" 2>/dev/null); then
		(cd "${HG_SRC_DIR}" && git apply --whitespace=nowarn "${patch_file}") &&
		printf "${GRE}Applied ${patch_file##*/}${c0}\n"
	elif (cd "${HG_SRC_DIR}" && git apply --reverse --check "${patch_file}" 2>/dev/null); then
		printf "${YEL}Already applied, skipping ${patch_file##*/}${c0}\n"
	else
		printf "${RED}ERROR: ${patch_file##*/} does not apply to ${HG_SRC_DIR}.${c0}\n"
		printf "${RED}The upstream Firefox file has probably changed; rebase the patch.${c0}\n"
		(cd "${HG_SRC_DIR}" && git apply --check -v "${patch_file}")
		exit 1
	fi
}

# Returns 0 if the whole Mercury patch series is already applied to the tree.
# Checking each patch on its own with `git apply --reverse --check` is not
# enough: when a later patch edits lines next to an earlier one (0044 builds on
# 0037 in dom/canvas/DrawTargetWebgl.*), the earlier patch no longer
# reverse-applies by itself and a re-run would stop with a false error. So
# reverse the whole series, newest first, in a throwaway git index seeded with
# the touched files from the working tree. The working tree is not modified.
# Takes a few seconds.
seriesApplied () {
	local -a series=("$@")
	local -a reversed=()
	local i
	for (( i=${#series[@]}-1; i>=0; i-- )); do reversed+=("${series[i]}"); done
	(
		cd "${HG_SRC_DIR}" || exit 1
		git rev-parse --git-dir >/dev/null 2>&1 || exit 1
		tmp_index="$(mktemp "${TMPDIR:-/tmp}/mercury-index.XXXXXX")" || exit 1
		rm -f "${tmp_index}"
		trap 'rm -f "${tmp_index}"' EXIT
		export GIT_INDEX_FILE="${tmp_index}"
		mapfile -t paths < <(git apply --numstat "${series[@]}" 2>/dev/null | cut -f3 | sort -u)
		[ "${#paths[@]}" -gt 0 ] || exit 1
		# Only the touched paths go into the index: present files from the
		# working tree, missing ones (deleted by a patch) from HEAD.
		present=() missing=()
		for f in "${paths[@]}"; do
			if [ -e "${f}" ]; then present+=("${f}"); else missing+=("${f}"); fi
		done
		[ "${#present[@]}" -eq 0 ] || git add -f -- "${present[@]}" 2>/dev/null || exit 1
		if [ "${#missing[@]}" -gt 0 ]; then
			git ls-tree HEAD -- "${missing[@]}" | git update-index --index-info || exit 1
		fi
		for p in "${reversed[@]}"; do
			git apply --cached --reverse "${p}" 2>/dev/null || exit 1
		done
	)
}

MERCURY_SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${MERCURY_SRC_DIR}" || exit 1

# Mercury's changes to upstream Firefox files are kept as small patches, so
# that newer upstream code (including security fixes) is never overwritten.
if [ "${MERCURY_RELEASE_PATCHES_APPLIED:-0}" != 1 ]; then
	MERCURY_PATCHES=("${MERCURY_SRC_DIR}"/patches/firefox/*.patch)
	if seriesApplied "${MERCURY_PATCHES[@]}"; then
		printf "${YEL}All ${#MERCURY_PATCHES[@]} Mercury patches are already applied, skipping${c0}\n"
	else
		for p in "${MERCURY_PATCHES[@]}"; do
			applyPatch "${p}" || exit 1
		done
	fi
fi

# Mercury-only files (branding, icons, policies, etc.) are copied as-is.
cp -r -v ./app/. "${HG_SRC_DIR}/browser/app/" &&
cp -r -v ./browser/. "${HG_SRC_DIR}/browser/" &&
cp -r -v ./build/. "${HG_SRC_DIR}/build/" &&
cp -r -v ./devtools/. "${HG_SRC_DIR}/devtools/" &&
cp -r -v ./other-licenses/. "${HG_SRC_DIR}/other-licenses/" &&
mkdir -p -v "${HG_SRC_DIR}/policies" &&
cp -r -v ./policies/. "${HG_SRC_DIR}/policies/" &&
# The mozconfigs include shared settings via $topsrcdir/mozconfig.d/.
mkdir -p -v "${HG_SRC_DIR}/mozconfig.d" &&
cp -r -v ./mozconfigs/mozconfig.d/. "${HG_SRC_DIR}/mozconfig.d/" &&
cp -v ./mozconfigs/mozconfig "${HG_SRC_DIR}" &&

# macOS: Firefox 159+ expects browser/branding/<brand>/Assets.car (compiled
# app icon). It can only be generated on macOS (see infra/make_assets_car.sh).
# If Mercury's branding doesn't have one yet, stop requiring it so the build
# falls back to the Mercury firefox.icns.
macAssetsCar () {
	if [ -f "${MERCURY_SRC_DIR}/browser/branding/mercury/Assets.car" ]; then
		printf "${GRE}Using Mercury Assets.car for the macOS app icon${c0}\n"
	else
		printf "${YEL}WARNING: browser/branding/mercury/Assets.car is missing; using firefox.icns only.${c0}\n"
		printf "${YEL}Run infra/make_assets_car.sh on a Mac to generate it.${c0}\n"
		applyPatch "${MERCURY_SRC_DIR}/patches/optional/macos-no-assets-car.patch"
	fi
}

copyWin () {
	printf "\n" &&
	printf "${GRE}Copying Windows (Native Build) mozconfig${c0}\n" &&
	printf "\n" &&
	cp -v ./mozconfigs/mozconfig-win "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--win) copyWin;
esac

copyWinCross () {
	printf "\n" &&
	printf "${GRE}Copying Windows (Cross Compile) mozconfig${c0}\n" &&
	printf "\n" &&
	cp -v ./mozconfigs/mozconfig-win-cross "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--cross) copyWinCross;
esac

copySSE3 () {
	printf "\n" &&
	printf "${GRE}Copying SSE3 mozconfig${c0}\n" &&
	printf "\n" &&
	cp -v ./mozconfigs/mozconfig-sse3 "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--sse3) copySSE3;
esac

copyWinSSE3 () {
	printf "\n" &&
	printf "${GRE}Copying Windows SSE3 mozconfig${c0}\n" &&
	printf "\n" &&
	cp -v ./mozconfigs/mozconfig-win-sse3 "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--win-sse3) copyWinSSE3;
esac

copySSE41 () {
	printf "\n" &&
	printf "${GRE}Copying SSE4.1 mozconfig${c0}\n" &&
	printf "\n" &&
	cp -v ./mozconfigs/mozconfig-sse4 "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--sse4) copySSE41;
esac

copyWinSSE41 () {
	printf "\n" &&
	printf "${GRE}Copying Windows SSE4.1 mozconfig${c0}\n" &&
	printf "\n" &&
	cp -v ./mozconfigs/mozconfig-win-sse4 "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--win-sse4) copyWinSSE41;
esac

copyAVX2 () {
	printf "\n" &&
	printf "${GRE}Copying AVX2 mozconfig${c0}\n" &&
	printf "\n" &&
	applyPatch "${MERCURY_SRC_DIR}/patches/optional/ffp-contract-fast.patch" &&
	cp -v ./mozconfigs/mozconfig-avx2 "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--avx2) copyAVX2;
esac

copyWinAVX2 () {
	printf "\n" &&
	printf "${GRE}Copying Windows AVX2 mozconfig${c0}\n" &&
	printf "\n" &&
	applyPatch "${MERCURY_SRC_DIR}/patches/optional/ffp-contract-fast.patch" &&
	cp -v ./mozconfigs/mozconfig-win-avx2 "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--win-avx2) copyWinAVX2;
esac

copyWinCrossAVX2 () {
	printf "\n" &&
	printf "${GRE}Copying Windows AVX2 (Cross Compile) mozconfig${c0}\n" &&
	printf "\n" &&
	applyPatch "${MERCURY_SRC_DIR}/patches/optional/ffp-contract-fast.patch" &&
	applyPatch "${MERCURY_SRC_DIR}/patches/optional/win-cross-midl-clang-cl.patch" &&
	cp -v ./mozconfigs/mozconfig-win-avx2-cross "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--cross-avx2) copyWinCrossAVX2;
esac

copyDebug () {
	printf "\n" &&
	printf "${GRE}Copying debug mozconfig${c0}\n" &&
	printf "\n" &&
	cp -v ./mozconfigs/mozconfig-debug "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--debug) copyDebug;
esac

copyWinDebug () {
	printf "\n" &&
	printf "${GRE}Copying Windows debug mozconfig${c0}\n" &&
	printf "\n" &&
	cp -v ./mozconfigs/mozconfig-win-debug "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--win-debug) copyWinDebug;
esac

copyMac () {
	macAssetsCar &&
	printf "\n" &&
	printf "${GRE}Copying MacOS x64 mozconfig${c0}\n" &&
	printf "\n" &&
	applyPatch "${MERCURY_SRC_DIR}/patches/optional/ffp-contract-fast.patch" &&
	cp -v ./mozconfigs/mozconfig-macos-x64 "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--mac) copyMac;
esac

copyMacArm () {
	macAssetsCar &&
	printf "\n" &&
	printf "${GRE}Copying MacOS ARM64 mozconfig${c0}\n" &&
	printf "\n" &&
	cp -v ./mozconfigs/mozconfig-macos-arm64 "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--mac-arm) copyMacArm;
esac

copyMacCross () {
	macAssetsCar &&
	printf "\n" &&
	printf "${GRE}Copying MacOS x64 (Cross Compile) mozconfig${c0}\n" &&
	printf "\n" &&
	applyPatch "${MERCURY_SRC_DIR}/patches/optional/ffp-contract-fast.patch" &&
	cp -v ./mozconfigs/mozconfig-macos-x64-cross "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--mac-cross) copyMacCross;
esac

copyMacArmCross () {
	macAssetsCar &&
	printf "\n" &&
	printf "${GRE}Copying MacOS ARM64 (Cross Compile) mozconfig${c0}\n" &&
	printf "\n" &&
	cp -v ./mozconfigs/mozconfig-macos-arm64-cross "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--mac-arm-cross) copyMacArmCross;
esac

copyLinuxArm64 () {
	printf "\n" &&
	printf "${GRE}Copying Linux ARM64 mozconfig${c0}\n" &&
	printf "\n" &&
	applyPatch "${MERCURY_SRC_DIR}/patches/optional/ffp-contract-fast.patch" &&
	cp -v ./mozconfigs/mozconfig-arm64 "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--arm64) copyLinuxArm64;
esac
case $1 in
	--raspi) copyLinuxArm64;
esac

copyAndroidAssets () {
	if [ -d "./android/res" ]; then
		rm -f \
			"${HG_SRC_DIR}/mobile/android/fenix/app/src/main/res/drawable-nodpi/ic_wordmark_text_normal.xml" \
			"${HG_SRC_DIR}/mobile/android/fenix/app/src/main/res/drawable-nodpi/ic_wordmark_text_private.xml" \
			"${HG_SRC_DIR}/mobile/android/fenix/app/src/main/res/drawable-night/ic_logo_wordmark_normal.xml"
		cp -r ./android/res/. "${HG_SRC_DIR}/mobile/android/fenix/app/src/main/res/"
		cp -r ./android/res/. "${HG_SRC_DIR}/mobile/android/fenix/app/src/release/res/"
	fi
	if [ -d "./android/java" ]; then
		cp -r ./android/java/. "${HG_SRC_DIR}/mobile/android/fenix/app/src/main/java/"
	fi
}

copyAndroidArm64 () {
	printf "\n" &&
	printf "${GRE}Copying Android ARM64 (GeckoView + Fenix) mozconfig${c0}\n" &&
	printf "\n" &&
	applyPatch "${MERCURY_SRC_DIR}/patches/optional/ffp-contract-fast.patch" &&
	copyAndroidAssets &&
	cp -v ./mozconfigs/mozconfig-android-arm64 "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--android) copyAndroidArm64;
esac

copyAndroidX86_64 () {
	printf "\n" &&
	printf "${GRE}Copying Android x86_64 (GeckoView + Fenix) mozconfig${c0}\n" &&
	printf "\n" &&
	applyPatch "${MERCURY_SRC_DIR}/patches/optional/ffp-contract-fast.patch" &&
	copyAndroidAssets &&
	cp -v ./mozconfigs/mozconfig-android-x86_64 "${HG_SRC_DIR}/mozconfig"
}
case $1 in
	--android-x86_64) copyAndroidX86_64;
esac

printf "\n" &&
printf "${GRE}Done!\n" &&
printf "\n" &&
printf "${YEL}Setting aliases\n" &&

export EDITOR=nano &&

export VISUAL=nano &&

alias ffpurge='git clean -fd' &&

alias ffrebase='git checkout --force' &&

printf "\n" &&
printf "${YEL}Look in this file to see the aliases and what they're for.\n" &&
printf "\n" &&
printf "${GRE}Enjoy Mercury!\n" &&
tput sgr0 2>/dev/null || true
