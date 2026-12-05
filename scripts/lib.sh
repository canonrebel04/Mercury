# shellcheck shell=bash
# Shared helpers for Mercury's shell scripts. Source it, don't run it:
#   . "<repo>/scripts/lib.sh"
# Callers should `set -euo pipefail` first.

# Terminal colours. They are printf %b escapes: print them with say/sayn.
# shellcheck disable=SC2034  # every script uses only some of these
{
YEL='\033[1;33m' # Yellow
CYA='\033[1;96m' # Cyan
RED='\033[1;31m' # Red
GRE='\033[1;32m' # Green
c0='\033[0m' # Reset Text
bold='\033[1m' # Bold Text
underline='\033[4m' # Underline Text
}

# say "text" prints text plus a newline, sayn "text" prints it as is. Colour
# variables and \n escapes in the text are expanded; "%" is never special.
say() { printf '%b\n' "$*"; }
sayn() { printf '%b' "$*"; }
tty_reset() { tput sgr0 2>/dev/null || true; }

# Error handling: die prints "<script>: message" to stderr and exits 111.
yell() { printf '%s: %b\n' "$0" "$*" >&2; }
die() { yell "$*"; exit 111; }

# parse_help_only HELP_FN "$@": for scripts whose only option is --help/-h.
# Runs HELP_FN and exits 0 for it; any other argument is an error (exit 2).
parse_help_only() {
	local help_fn="$1"
	shift
	case "${1:-}" in
		--help|-h) "${help_fn}"; exit 0;;
		"") ;;
		*) say "${RED}Unknown option: $1 (use --help)${c0}" >&2; exit 2;;
	esac
}

# Mozilla source dir (a git checkout of mozilla-firefox/firefox; the variable
# keeps its old Mercurial-era name).
resolve_hg_src_dir() {
	: "${HG_SRC_DIR:=$HOME/mozilla-unified}"
	export HG_SRC_DIR
}

# Guards for scripts that write into the Firefox tree (require_mach_tree) or
# destroy local changes in it (require_git_tree).
require_mach_tree() {
	if [ ! -f "${HG_SRC_DIR}/mach" ]; then
		say "${RED}${HG_SRC_DIR} does not look like a Firefox source tree (no ./mach). Aborting.${c0}"
		exit 1
	fi
}
require_git_tree() {
	if [ ! -f "${HG_SRC_DIR}/mach" ] || [ ! -d "${HG_SRC_DIR}/.git" ]; then
		say "${RED}${HG_SRC_DIR} is not a git checkout of Firefox (missing ./mach or .git). Aborting.${c0}"
		exit 1
	fi
}

# Wipe build output and untracked files from the Firefox tree, then cd into it.
wipe_tree() {
	cd "${HG_SRC_DIR}" || die "Failed to cd to ${HG_SRC_DIR}"
	rm -r -f ./obj-*
	git clean -fd
}

# Shared body of version.sh and tot.sh: wipe the tree, fetch REF from origin,
# check it out and run `./mach bootstrap`.
#   sync_tree tag FIREFOX_162_0b5_RELEASE   (release tag)
#   sync_tree branch main                   (tip of tree)
sync_tree() {
	local kind="$1" ref="$2" target
	say ""
	say "${bold}${GRE}Script to Rebase/Sync Mozilla repo.${c0}"
	say ""
	say "${YEL}Rebasing/Syncing with the mozilla-firefox/firefox git repository...${c0}"
	export MERCURY_BRANCH="${ref}"
	wipe_tree
	if [ "${kind}" = tag ]; then
		git fetch --no-tags origin "refs/tags/${ref}:refs/tags/${ref}"
		target="${ref}"
	else
		git fetch origin "${ref}"
		target=FETCH_HEAD
	fi
	say ""
	say "${GRE}Checking out the ${ref} ${kind}...${c0}"
	git checkout --force "${target}"
	say ""
	say "${GRE}Running \`./mach bootstrap\`...${c0}"
	./mach bootstrap
	say ""
	say "${GRE}Done! ${YEL}You can now run ./setup.sh${c0}"
	tty_reset
}

# Applies one Mercury patch to the Firefox tree. Fails loudly (and aborts the
# calling script) if the patch does not apply cleanly, e.g. because the
# upstream Firefox file changed. Already-applied patches are skipped so
# setup.sh can be re-run.
apply_patch () {
	local patch_file="$1"
	if (cd "${HG_SRC_DIR}" && git apply --check "${patch_file}" 2>/dev/null); then
		(cd "${HG_SRC_DIR}" && git apply --whitespace=nowarn "${patch_file}")
		say "${GRE}Applied ${patch_file##*/}${c0}"
	elif (cd "${HG_SRC_DIR}" && git apply --reverse --check "${patch_file}" 2>/dev/null); then
		say "${YEL}Already applied, skipping ${patch_file##*/}${c0}"
	else
		say "${RED}ERROR: ${patch_file##*/} does not apply to ${HG_SRC_DIR}.${c0}"
		say "${RED}The upstream Firefox file has probably changed; rebase the patch.${c0}"
		(cd "${HG_SRC_DIR}" && git apply --check -v "${patch_file}") || true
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
series_applied () {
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
