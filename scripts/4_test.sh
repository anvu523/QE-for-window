#!/usr/bin/env bash
# Run QE's own tests: the unit tests (ctest) and the test-suite, with QE's
# reference results and tolerances. One testcode process per test directory,
# several directories at a time.
# usage: 4_test.sh [test directory ...]     default: every directory below
# TEST_SKIP: directories to leave out of the default list (shell patterns),
# for example TEST_SKIP="epw_mob* hp_*"
set -e
. "$(dirname "$0")/env.sh"
PREFIXES="pw cp ph pp hp tddfpt epw kcw zg pioud QEHeat"
# tddfpt_hyb: its input reads the pseudopotentials from /home/ivan/pseudo, a
# folder on its author's computer
skip_dirs="tddfpt_hyb"
if [ "$QE_VARIANT" = mpi ]; then
  # Microsoft MPI processes spin while they wait: never start more of them
  # than there are cores. QE's reference results were made with 4 processes;
  # the default here is 2, which fits small machines (three tests then differ,
  # see tests/known_deviations.txt)
  MPI_TEST_PROCS=${MPI_TEST_PROCS:-2}
  PREFIXES="$PREFIXES image"     # parallelization over images
  TEST_JOBS=${TEST_JOBS:-$(( $(nproc) / (2 * MPI_TEST_PROCS) > 0 ? $(nproc) / (2 * MPI_TEST_PROCS) : 1 ))}
  export QE_USE_MPI=$MPI_TEST_PROCS
else
  TEST_JOBS=${TEST_JOBS:-$(( $(nproc) > 3 ? $(nproc) / 2 : 1 ))}
  unset QE_USE_MPI
fi
TEST_TIMEOUT=${TEST_TIMEOUT:-7200}          # seconds, for one test directory
export TESTS TEST_TIMEOUT SCRIPTS=$REPO/scripts
export ESPRESSO_BUILD=$(cygpath -m "$BLD") ESPRESSO_PSEUDO=$(cygpath -m "$TESTS/pseudo")
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
unset ESPRESSO_TMPDIR    # scratch files go to the test directory: some tests rely on it
unset QE_USE_BGRP

# --- private copy of the suite (same layout as in the source tree: inputs
#     refer to ../../pseudo and ../../EPW/bin), and the pseudopotentials
mkdir -p "$TESTS/test-suite" "$TESTS/pseudo" "$TESTS/logs" "$TESTS/shims" "$TESTS/EPW"
if [ ! -f "$TESTS/.ready" ]; then
  cd "$SRC/test-suite"
  for p in $PREFIXES; do cp -r ${p}_* "$TESTS/test-suite/"; done
  cp -r testcode jobconfig run-*.sh extract-*.sh "$TESTS/test-suite/"
  cp -r "$SRC/EPW/bin" "$TESTS/EPW/"
  find ../pseudo -maxdepth 1 -type f -exec cp -n {} "$TESTS/pseudo/" \;
  sed "s|XXXXXX|$(cygpath -m "$TESTS")|" userconfig.tmp > "$TESTS/test-suite/userconfig"
  for i in 1 2 3 4; do touch "$TESTS/test-suite/ph_multipole/ph.in.0$i"; done  # as QE's Makefile does
  touch "$TESTS/.ready"
fi
# "directory file" for every pseudopotential that an input names; comment
# lines do not count. (QE's check_pseudo.sh looks for ".UPF" only; some inputs
# have ".upf")
cd "$TESTS/test-suite"
find . -mindepth 2 -type f -name '*.in' ! -name 'test.*' ! -name 'benchmark.*' -print0 |
  xargs -0 awk '{ sub(/\r$/, "") }
    $1 !~ /^[#!]/ && tolower($3) ~ /\.upf$/ { split(FILENAME, a, "/"); print a[2], $3 }' |
  sort -u > "$TESTS/pp.needed"
# those that are neither in the common folder nor in the test directory: from
# QE's server
while read -r d f; do [ -s "$TESTS/pseudo/$f" ] || [ -s "$d/$f" ] || echo "$f"; done \
  < "$TESTS/pp.needed" | sort -u > "$TESTS/pp.missing"
if [ -s "$TESTS/pp.missing" ]; then
  echo "downloading $(wc -l < "$TESTS/pp.missing") pseudopotentials"
  xargs -r -P 8 -I{} curl -sfL --retry 3 -m 120 -o "$TESTS/pseudo/{}" "$PSEUDO_URL/{}" \
    < "$TESTS/pp.missing" || true
  find "$TESTS/pseudo" -type f -size 0 -delete
fi
# a test directory is not run if a pseudopotential it needs is still missing
nopp_dirs=$(while read -r d f; do [ -s "$TESTS/pseudo/$f" ] || [ -s "$d/$f" ] || echo "$d"; done \
  < "$TESTS/pp.needed" | sort -u | tr '\n' ' ')
# QE's run scripts call "mpirun -np N .../bin/pw.x": Microsoft MPI has
# mpiexec, and it wants the full file name of the program
cat > "$TESTS/shims/mpirun" <<'EOF'
#!/bin/bash
args=()
for a in "$@"; do
  [ -f "$a.exe" ] && a=$a.exe
  args+=("$a")
done
exec mpiexec "${args[@]}"
EOF
export PATH="$TESTS/shims:$PATH"

# --- unit tests
if [ $# -eq 0 ]; then
  rm -f "$TESTS"/logs/*.log
  echo ">>> unit tests"
  ctest --test-dir "$BLD" -L unit -j "$TEST_JOBS" --timeout 600 > "$TESTS/logs/unit.log" 2>&1 || true
  grep -E 'tests passed|\*\*\*Failed|\*\*\*Timeout|Not Run' "$TESTS/logs/unit.log" || tail -n 5 "$TESTS/logs/unit.log"
fi

# --- test-suite
cd "$TESTS/test-suite"
if [ $# -eq 0 ]; then
  # ph_multipole runs a Python script that needs numpy, scipy and spglib
  python -c 'import numpy, scipy, spglib' 2>/dev/null || skip_dirs="$skip_dirs ph_multipole"
  for pat in ${TEST_SKIP:-}; do
    for d in $(compgen -G "$pat"); do [ -d "$d" ] && skip_dirs="$skip_dirs $d"; done
  done
  skip_dirs=$(printf '%s\n' $skip_dirs $nopp_dirs | sort -u | tr '\n' ' ')
  # longest first, so that they do not end up running alone
  first='epw_mob epw_base epw_polar ph_base pw_lda+U pw_vdw pw_lattice-ibrav epw_metal ph_metal epw_soc'
  all=$(for p in $PREFIXES; do ls -d ${p}_*/ 2>/dev/null; done | tr -d / | grep -vxF "$(tr ' ' '\n' <<< "$skip_dirs")")
  echo "not run:" $skip_dirs
  for d in $skip_dirs; do rm -f "$TESTS/logs/$d.log"; done
  set -- $(for d in $first; do [ -d "$d" ] && echo "$d"; done) $(grep -vxF "$(tr ' ' '\n' <<< "$first")" <<< "$all")
fi
one() {
  local d=$1 t0=$SECONDS rc=0
  rm -f "$d"/test.out.* "$d"/test.err.* "$d"/CRASH
  timeout -k 60 "$TEST_TIMEOUT" python "$(cygpath -m "$SCRIPTS/testcode_win.py")" \
    "$(cygpath -m "$PWD")" -v -c "$d" > "$TESTS/logs/$d.log" 2>&1 || rc=$?
  [ $rc = 124 ] && echo "TIMEOUT after $TEST_TIMEOUT s" >> "$TESTS/logs/$d.log"
  printf '%-30s %5ds  %s\n' "$d" $((SECONDS-t0)) "$(tail -n 1 "$TESTS/logs/$d.log" | cut -c1-80)"
}
export -f one
echo ">>> test-suite: $# directories, $TEST_JOBS at a time${QE_USE_MPI:+, $QE_USE_MPI MPI processes each}"
printf '%s\n' "$@" | xargs -P "$TEST_JOBS" -I{} bash -c 'one "$1"' _ {}

bash "$REPO/scripts/test_summary.sh"
