#!/usr/bin/env bash
# Run the tests that come with the sources, with their own reference results
# and tolerances:
#   - QE's unit tests (ctest) and test-suite
#   - Environ's test-suite; its tests are called environ-pw_water, ...
#   - the checks of the plugins gipaw, d3q and pw2qmcpack (plugin_tests.sh),
#     called "plugins"
# One process per test directory, several directories at a time.
# usage: 4_test.sh [test ...]     default: all of them
# With names, those tests are run again in their folders as they are, and the
# summary is made again from the logs of all tests.
# TEST_SKIP: tests to leave out of the default list (shell patterns), for
# example TEST_SKIP="epw_mob* hp_* environ-*"
set -e
. "$(dirname "$0")/env.sh"
PREFIXES="pw cp ph pp hp tddfpt epw kcw zg pioud QEHeat oscdft"
# tddfpt_hyb: its input reads the pseudopotentials from /home/ivan/pseudo, a
# folder on its author's computer
skip_dirs="tddfpt_hyb"
if [ "$QE_VARIANT" = mpi ]; then
  # Microsoft MPI processes spin while they wait: never start more of them
  # than there are cores. Most of QE's reference results were made with 4
  # processes; the default here is 2, which fits small machines (some tests
  # then differ, see tests/known_deviations.txt)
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

# --- private copy of QE's suite (same layout as in the source tree: inputs
#     refer to ../../pseudo, ../../EPW/bin and ../../EPW/irobjs), and the
#     pseudopotentials. A run of all tests starts from a fresh copy: files that
#     an earlier run left, above all one that was cut short, change what some
#     tests do (EPW goes on from its restart files)
if [ $# -eq 0 ]; then
  rm -rf "${TESTS:?}/.ready" "$TESTS/test-suite" "$TESTS/environ-suite" "$TESTS/EPW" "$TESTS/tempdir"
fi
mkdir -p "$TESTS/test-suite" "$TESTS/environ-suite" "$TESTS/pseudo" "$TESTS/logs" "$TESTS/shims" "$TESTS/EPW"
if [ ! -f "$TESTS/.ready" ]; then
  cd "$SRC/test-suite"
  for p in $PREFIXES; do cp -r ${p}_* "$TESTS/test-suite/"; done
  cp -r testcode jobconfig run-*.sh extract-*.sh "$TESTS/test-suite/"
  cp -r "$SRC/EPW/bin" "$SRC/EPW/irobjs" "$TESTS/EPW/"
  find ../pseudo -maxdepth 1 -type f -exec cp -n {} "$TESTS/pseudo/" \;
  sed "s|XXXXXX|$(cygpath -m "$TESTS")|" userconfig.tmp > "$TESTS/test-suite/userconfig"
  for i in 1 2 3 4; do touch "$TESTS/test-suite/ph_multipole/ph.in.0$i"; done  # as QE's Makefile does
  # Environ's suite: its tests and tolerances, run by QE's copy of testcode
  # (Environ's own is older) with a run script for this build
  cd "$ENVIRON_SRC/tests"
  cp -r pw_* jobconfig extract-pw.sh "$TESTS/environ-suite/"
  cp -r "$SRC/test-suite/testcode" "$TESTS/environ-suite/"
  cp "$REPO/scripts/run-environ.sh" "$TESTS/environ-suite/run-pw.sh"
  sed "s|XXXXXX/tests|$(cygpath -m "$TESTS/environ-suite")|" userconfig.tmp > "$TESTS/environ-suite/userconfig"
  # pw_spin: its reference was made by QE 7.0, where starting_magnetization = 1
  # meant full polarization. QE 7.6 reads a value of 1 or more as Bohr
  # magnetons (here a quarter of the polarization) and the run then ends in
  # another spin state. Ask for what the reference had.
  sed -i 's|^\( *starting_magnetization(1) *= *\)1 *$|\10.9999999|' "$TESTS/environ-suite/pw_spin/radical.in"
  grep -q 'starting_magnetization(1) *= *0.9999999' "$TESTS/environ-suite/pw_spin/radical.in" ||
    echo "warning: pw_spin/radical.in of Environ has changed; look at 4_test.sh"
  touch "$TESTS/.ready"
fi
# "test, its directory, file" for every pseudopotential that an input names;
# comment lines do not count. (QE's check_pseudo.sh looks for ".UPF" only; some
# inputs have ".upf")
pp_of() { # directory of a suite, what the names of its tests begin with
  cd "$1"
  find . -mindepth 2 -type f -name '*.in' ! -name 'test.*' ! -name 'benchmark.*' -print0 |
    xargs -0 awk -v pre="$2" -v top="$1" '{ sub(/\r$/, "") }
      $1 !~ /^[#!]/ && tolower($3) ~ /\.upf$/ { split(FILENAME, a, "/"); print pre a[2] "\t" top "/" a[2] "\t" $3 }'
}
{ pp_of "$TESTS/test-suite" ""; pp_of "$TESTS/environ-suite" environ-; } | sort -u > "$TESTS/pp.needed"
# those that are neither in the common folder nor in the test directory: from
# QE's server
while IFS=$'\t' read -r t d f; do [ -s "$TESTS/pseudo/$f" ] || [ -s "$d/$f" ] || echo "$f"; done \
  < "$TESTS/pp.needed" | sort -u > "$TESTS/pp.missing"
if [ -s "$TESTS/pp.missing" ]; then
  echo "downloading $(wc -l < "$TESTS/pp.missing") pseudopotentials"
  xargs -r -P 8 -I{} curl -sfL --retry 3 -m 120 -o "$TESTS/pseudo/{}" "$PSEUDO_URL/{}" \
    < "$TESTS/pp.missing" || true
  find "$TESTS/pseudo" -type f -size 0 -delete
fi
# a test is not run if a pseudopotential it needs is still missing
nopp_dirs=$(while IFS=$'\t' read -r t d f; do [ -s "$TESTS/pseudo/$f" ] || [ -s "$d/$f" ] || echo "$t"; done \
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
# the computer, for the record of a run (nproc alone would print OMP_NUM_THREADS)
echo "processor: $(grep -m 1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ *//; s/ *$//'), $(nproc --all) logical processors"

# --- unit tests
if [ $# -eq 0 ]; then
  rm -f "$TESTS"/logs/*.log
  echo ">>> unit tests"
  ctest --test-dir "$BLD" -L unit -j "$TEST_JOBS" --timeout 600 > "$TESTS/logs/unit.log" 2>&1 || true
  grep -E 'tests passed|\*\*\*Failed|\*\*\*Timeout|Not Run' "$TESTS/logs/unit.log" || tail -n 5 "$TESTS/logs/unit.log"
fi

# --- test-suites
if [ $# -eq 0 ]; then
  # ph_multipole runs a Python script that needs numpy, scipy and spglib
  python -c 'import numpy, scipy, spglib' 2>/dev/null || skip_dirs="$skip_dirs ph_multipole"
  all=$( { cd "$TESTS/test-suite"; for p in $PREFIXES; do ls -d ${p}_*/ 2>/dev/null; done | tr -d /
           cd "$TESTS/environ-suite"; ls -d pw_*/ | tr -d / | sed 's/^/environ-/'
           echo plugins; } )
  set -f    # the patterns of TEST_SKIP are for names of tests, not of files
  for t in $all; do
    for pat in ${TEST_SKIP:-}; do
      # shellcheck disable=SC2254
      case "$t" in $pat) skip_dirs="$skip_dirs $t" ;; esac
    done
  done
  set +f
  skip_dirs=$(printf '%s\n' $skip_dirs $nopp_dirs | sort -u | tr '\n' ' ')
  # longest first, so that they do not end up running alone
  first='epw_mob epw_base epw_polar ph_base pw_lda+U pw_vdw pw_lattice-ibrav epw_metal ph_metal plugins epw_soc'
  all=$(grep -vxF "$(tr ' ' '\n' <<< "$skip_dirs")" <<< "$all")
  echo "not run:" $skip_dirs
  for d in $skip_dirs; do rm -f "$TESTS/logs/$d.log"; done
  set -- $(grep -xF "$all" <<< "$(tr ' ' '\n' <<< "$first")") $(grep -vxF "$(tr ' ' '\n' <<< "$first")" <<< "$all")
fi
one() {
  local t=$1 t0=$SECONDS rc=0 suite=$TESTS/test-suite d=$1
  if [ "$t" = plugins ]; then
    timeout -k 60 "$TEST_TIMEOUT" bash "$SCRIPTS/plugin_tests.sh" > "$TESTS/logs/$t.log" 2>&1 || rc=$?
  else
    case "$t" in environ-*) suite=$TESTS/environ-suite; d=${t#environ-} ;; esac
    rm -f "$suite/$d"/test.out.* "$suite/$d"/test.err.* "$suite/$d"/CRASH
    timeout -k 60 "$TEST_TIMEOUT" python "$(cygpath -m "$SCRIPTS/testcode_win.py")" \
      "$(cygpath -m "$suite")" -v -c "$d" > "$TESTS/logs/$t.log" 2>&1 || rc=$?
  fi
  [ $rc = 124 ] && echo "TIMEOUT after $TEST_TIMEOUT s" >> "$TESTS/logs/$t.log"
  printf '%-30s %5ds  %s\n' "$t" $((SECONDS-t0)) "$(tail -n 1 "$TESTS/logs/$t.log" | cut -c1-80)"
}
export -f one
echo ">>> tests: $# directories, $TEST_JOBS at a time${QE_USE_MPI:+, $QE_USE_MPI MPI processes each}"
printf '%s\n' "$@" | xargs -P "$TEST_JOBS" -I{} bash -c 'one "$1"' _ {}

bash "$REPO/scripts/test_summary.sh"
