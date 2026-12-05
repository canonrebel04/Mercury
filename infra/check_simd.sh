#!/bin/bash

# Copyright (c) 2024 Alex313031.

set -euo pipefail

# shellcheck source=../scripts/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib.sh"

program="Thorium Browser." # The program we are checking for.

# description | /proc/cpuinfo flag
CHECKS=(
	"64-bit x86 CPU|lm" # Long mode
	"Streaming SIMD Extensions 2|sse2"
	"Streaming SIMD Extensions 3|pni"
	"Streaming SIMD Extensions 4.1|sse4_1"
	"Streaming SIMD Extensions 4.2|sse4_2"
	"Advanced Encryption Standard Extensions|aes"
	"Advanced Vector Extensions|avx"
	"Advanced Vector Extensions 2|avx2"
)

clear 2>/dev/null || true

# The flags line of the first CPU only.
cpu_flags="$(grep -m1 '^flags' /proc/cpuinfo || true)"

say ""
say " ${YEL}Checking host CPU instruction extensions...${c0}"
say ""
for check in "${CHECKS[@]}"; do
	IFS='|' read -r desc feature <<<"${check}"
	if grep -Eq "(^|[[:space:]])${feature}([[:space:]]|$)" <<<"${cpu_flags}"; then
		say " ${GRE}SUCCESS:${c0} ${desc} (${feature})"
	else
		say " ${RED}FAIL:${c0} ${desc} (${feature})"
	fi
done
say ""
say " ${YEL}If your CPU has AVX, you can build/run ${program}${c0}"
tty_reset
say ""
