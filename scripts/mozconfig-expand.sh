#!/bin/sh
# Print the effective settings of a mozconfig the way Mozilla's mozconfig
# loader sees them: every ac_add_options / mk_add_options argument, every
# exported environment change and every new non-exported shell variable.
# The mozconfig is sourced by a POSIX /bin/sh with `set -e`, `topsrcdir` set
# and the working directory at the source tree, exactly like the real loader.
#
# Usage: scripts/mozconfig-expand.sh <mozconfig> [<mozconfigs-dir>]
#   <mozconfigs-dir> (default: the mozconfigs/ dir next to this script) is
#   staged as the top source dir, so `. "$topsrcdir/mozconfig.d/..."` includes
#   resolve the same way they do after setup.sh has copied them into a tree.
set -eu

here="$(cd "$(dirname "$0")" && pwd)"
mc="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
mcdir="${2:-${here}/../mozconfigs}"
# A private staging dir per run; MERCURY_EXPAND_TOP pins the path (and so $PWD
# in the output) when two expansions must be compared byte for byte.
if [ -n "${MERCURY_EXPAND_TOP:-}" ]; then
	top="${MERCURY_EXPAND_TOP}"
	rm -rf "${top}"
	mkdir -p "${top}"
else
	top="$(mktemp -d "${TMPDIR:-/tmp}/mercury-mozconfig-top.XXXXXX")"
	trap 'rm -rf "${top}"' EXIT
fi
if [ -d "${mcdir}/mozconfig.d" ]; then
	cp -r "${mcdir}/mozconfig.d" "${top}/mozconfig.d"
fi

cd "${top}"
topsrcdir="${top}" sh -e -c '
	ac_add_options() { for _mozconfig_opt; do printf "AC %s\n" "$_mozconfig_opt"; done; }
	mk_add_options() { for _mozconfig_opt; do printf "MK %s\n" "$_mozconfig_opt"; done; }
	export -p | sort > "$3.env0"
	set | sort > "$3.var0"
	topsrcdir="$1"
	. "$2"
	unset topsrcdir
	export -p | sort > "$3.env1"
	set | sort > "$3.var1"
' _ "${top}" "${mc}" "${top}/dump"

# Environment and variable changes (`export -p`/`set` quote values safely).
diff "${top}/dump.env0" "${top}/dump.env1" | sed -n 's/^> /ENV /p'
diff "${top}/dump.env0" "${top}/dump.env1" | sed -n 's/^< export \([A-Za-z_][A-Za-z0-9_]*\)=.*/UNSET? \1/p' |
	while read -r _ name; do
		grep -q "^export ${name}=" "${top}/dump.env1" || echo "ENVUNSET ${name}"
	done
diff "${top}/dump.var0" "${top}/dump.var1" | sed -n 's/^> /VAR /p' |
	grep -v -e '^VAR _mozconfig_opt=' -e '^VAR \(topsrcdir\|OLDPWD\|PWD\|_\)=' || true
