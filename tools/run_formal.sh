#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Kari Vierimaa, Kempele, Finland
#
# Ancillary repository file (not Covered Source). RTL is under Apache-2.0; see NOTICE.
# Run SymbiYosys formal proofs under fv/.

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OUT="${OUT_DIR:-build/formal}"
mkdir -p "$OUT"

pass=0
fail=0
mapfile -t sby_files < <(find fv -name '*.sby' | sort)
for sby_file in "${sby_files[@]}"; do
  name="$(basename "$sby_file" .sby)"
  echo "=== SBY ${name} ==="
  sby_dir="$(dirname "$sby_file")"
  sby_base="$(basename "$sby_file")"
  if (cd "$sby_dir" && sby -f --prefix "${ROOT}/${OUT}/${name}" "$sby_base"); then
    echo "PASS ${name}"
    pass=$((pass + 1))
  else
    echo "FAIL ${name}"
    fail=$((fail + 1))
  fi
done

echo
echo "Summary: ${pass} passed, ${fail} failed, $((pass + fail)) total"
[[ $fail -eq 0 ]]
