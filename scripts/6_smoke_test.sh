#!/usr/bin/env bash
# Try the finished package without the MSYS2 compiler folder on the PATH.
# usage: 6_smoke_test.sh [folder with pw.x.exe]
. "$(dirname "$0")/env.sh"
BIN=$(cd "${1:-$DIST/bin}" && pwd) || exit 1
PY=/ucrt64/bin/python
SYS32=$(cygpath -u "$SYSTEMROOT")/System32
export PATH="/usr/bin:$SYS32${MSMPI_DIR:+:$MSMPI_DIR}"
export OMP_NUM_THREADS=${OMP_NUM_THREADS:-2}
unset ESPRESSO_TMPDIR ESPRESSO_PSEUDO
if [ "$QE_VARIANT" = mpi ]; then RUN_PW="mpiexec -n 2 $BIN/pw.x.exe"; export OMP_NUM_THREADS=1
else RUN_PW="$BIN/pw.x.exe"; fi
RUN="$WORK/smoke run $QE_VARIANT"      # with a space, on purpose
rm -rf "$RUN"; mkdir -p "$RUN"; cd "$RUN" || exit 1
PP=$TESTS/pseudo/Si.pz-vbc.UPF
[ -s "$PP" ] || { PP=Si.pz-vbc.UPF; curl -sSfLO "$PSEUDO_URL/$PP" || exit 1; }
[ -f Si.pz-vbc.UPF ] || cp "$PP" .
cp "$REPO/tests/smoke/si2.in" .
fail=0
check() { # text value reference tolerance
  if awk -v a="$2" -v b="$3" -v t="$4" 'BEGIN{d=a-b; if(d<0)d=-d; exit !(a!="" && d<=t)}'
  then echo "ok    $1: $2"; else echo "FAIL  $1: '$2', expected $3"; fail=1; fi
}
energy() { awk '/^!/{print $5}' "$1"; }

# 0. every DLL that a program or DLL of the package asks for is in the
#    package or part of Windows (msmpi.dll: the Microsoft MPI runtime)
missing=$(/ucrt64/bin/objdump -p "$BIN"/*.exe "$BIN"/*.dll | awk '/DLL Name:/{print $3}' | sort -u |
  while read -r dll; do
    case "${dll,,}" in api-ms-win-*|ext-ms-*) continue ;; esac
    [ -f "$BIN/$dll" ] || [ -f "$SYS32/$dll" ] || echo "$dll"
  done)
[ -z "$missing" ] && echo "ok    no DLL missing for $(ls "$BIN"/*.exe | wc -l) programs" ||
  { echo "FAIL  DLLs not in the package: $missing"; fail=1; }
#    and the descriptions of the input files are there
[ -s "$BIN/../Doc/INPUT_PW.html" ] && [ -s "$BIN/../Doc/INPUT_PH.txt" ] &&
  echo "ok    Doc: $(ls "$BIN"/../Doc/INPUT_*.html | wc -l) input descriptions" ||
  { echo "FAIL  no input descriptions in $BIN/../Doc"; fail=1; }

# 1. scf: Linux reference value of QE's test-suite (pw_scf/scf.in, same k-points)
$RUN_PW -in si2.in > scf.out 2> scf.err; echo "      exit code $?"
grep -q 'JOB DONE' scf.out || { echo "FAIL  scf did not finish"; tail -n 8 scf.out; cat scf.err; fail=1; }
check "scf energy (Ry)" "$(energy scf.out)" -15.79449593 5e-6

# 2. files in the scratch folder; the pseudopotential must be an exact copy
S=tmp/si2.save
for f in data-file-schema.xml charge-density.hdf5 wfc1.hdf5; do
  [ -s "$S/$f" ] && echo "ok    $S/$f" || { echo "FAIL  missing $S/$f"; fail=1; }
done
cmp -s Si.pz-vbc.UPF "$S/Si.pz-vbc.UPF" && echo "ok    pseudopotential copied byte for byte" ||
  { echo "FAIL  copied pseudopotential differs"; fail=1; }

# 3. non-scf run that reads these files back, then a phonon at Gamma
sed -e "s/calculation = 'scf'/calculation = 'nscf'/" si2.in > nscf.in
$RUN_PW -in nscf.in > nscf.out 2> nscf.err
grep -q 'JOB DONE' nscf.out && echo "ok    nscf from saved density" ||
  { echo "FAIL  nscf"; tail -n 8 nscf.out; cat nscf.err; fail=1; }
grep 'available memory' scf.out | sed 's/^ */      /'
$RUN_PW -in si2.in > scf2.out 2> scf2.err
printf "phonon at Gamma\n &inputph\n  prefix = 'si2', outdir = './tmp/', fildyn = 'si2.dyn', tr2_ph = 1.0d-14\n /\n0.0 0.0 0.0\n" > ph.in
${RUN_PW/pw.x.exe/ph.x.exe} -in ph.in > ph.out 2> ph.err
grep -q 'JOB DONE' ph.out || { echo "FAIL  ph.x did not finish"; tail -n 8 ph.out; cat ph.err; fail=1; }
# optical phonon of silicon, 15.5 THz in experiment; 15.76 with this small basis
check "ph.x optical mode (THz)" "$(awk '/freq .*\[THz\]/{f=$5} END{print f}' ph.out)" 15.76 0.2

# 4. a plugin on the same data: the wavefunctions in QMCPACK's HDF5 format
printf " &inputpp\n  prefix = 'si2', outdir = './tmp/', write_psir = .false.\n /\n" > p2q.in
${RUN_PW/pw.x.exe/pw2qmcpack.x.exe} -in p2q.in > p2q.out 2> p2q.err
[ -s tmp/si2.pwscf.h5 ] && echo "ok    pw2qmcpack.x wrote tmp/si2.pwscf.h5" ||
  { echo "FAIL  pw2qmcpack.x"; tail -n 8 p2q.out; cat p2q.err; fail=1; }

#    MPI variant: the scf again with the subspace diagonalization shared by
#    2 x 2 processes, which is where ELPA does the work
if [ "$QE_VARIANT" = mpi ]; then
  sed -e "s/'si2'/'si2e'/" si2.in > si2e.in
  mpiexec -n 4 "$BIN/pw.x.exe" -ndiag 4 -in si2e.in > elpa.out 2> elpa.err
  grep -q 'ELPA distributed-memory algorithm' elpa.out && echo "ok    pw.x -ndiag 4 uses ELPA" ||
    { echo "FAIL  pw.x -ndiag 4 does not use ELPA"; grep -A 3 'Subspace diagonalization' elpa.out; cat elpa.err; fail=1; }
  check "scf energy with ELPA (Ry)" "$(energy elpa.out)" "$(energy scf.out)" 1e-7
fi

# 5. Environ: a molecule (acetamide) in implicit water, against the reference
#    of Environ's test pw_water (needs the Environ source tree for the input)
E=$ENVIRON_SRC/tests/pw_water
if [ -f "$E/neutral.in" ]; then
  mkdir environ; cd environ || exit 1
  cp "$E/neutral.in" .; cp "$E/water-neutral-sccs-default.in" environ.in
  for f in $(awk 'tolower($3) ~ /\.upf$/ {print $3}' neutral.in); do
    if [ -s "$TESTS/pseudo/$f" ]; then cp "$TESTS/pseudo/$f" .; else curl -sSfLO "$PSEUDO_URL/$f"; fi
  done
  ESPRESSO_PSEUDO=$(cygpath -m "$PWD") $RUN_PW --environ -in neutral.in > environ.out 2> environ.err
  grep -q 'JOB DONE' environ.out || { echo "FAIL  pw.x --environ did not finish"; tail -n 8 environ.out; cat environ.err; fail=1; }
  check "Environ, molecule in water (Ry)" "$(energy environ.out)" \
    "$(energy "$E/benchmark.out.GIT.inp=neutral.in.args=water-neutral-sccs-default.in")" 5e-5
  cd ..
else
  echo "      Environ run skipped: no $E"
fi

# 6. i-PI socket interface, against a normal run. No symmetry in both, because
#    the second geometry sent through the socket has none
sed -e "s/ecutwfc = 12.0/ecutwfc = 12.0, nosym = .true./; s/'si2'/'si2n'/" si2.in > si2n.in
"$BIN/pw.x.exe" -in si2n.in > si2n.out 2> si2n.err
"$PY" "$(cygpath -m "$REPO/tests/smoke/ipi_server.py")" "$(cygpath -m "$BIN/pw.x.exe")" si2n.in > ipi.txt 2>&1
sed 's/^/      /' ipi.txt | tail -n 4
check "i-PI energy (Ry)" "$(awk '/^dx=0.0/{print $4}' ipi.txt)" "$(energy si2n.out)" 1e-6
[ $fail = 0 ] && echo "SMOKE TEST PASSED ($QE_VARIANT)" || echo "SMOKE TEST FAILED ($QE_VARIANT)"
exit $fail
