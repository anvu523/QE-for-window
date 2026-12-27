#!/usr/bin/env bash
# Checks of the plugins, which QE's test-suite does not cover, against the
# reference results that come with them:
#   gipaw       NMR shieldings of quartz (qe-gipaw/tests/NMR/NC, results for QE 7.6)
#   d3q         three-phonon force constants of silicon, then phonon linewidths
#               and thermal conductivity from them (d3q/Examples/Silicon/reference)
#   pw2qmcpack  wavefunctions of silicon written for QMCPACK, read back with h5dump
# The output has the form of testcode's, so that test_summary.sh counts it.
# usage: plugin_tests.sh [gipaw|d3q|pw2qmcpack ...]     default: all three
. "$(dirname "$0")/env.sh"
BIN=$BLD/bin
EXT=$SRC/external
RUN=$TESTS/plugins
mkdir -p "$RUN"
if [ -n "${QE_USE_MPI:-}" ]; then PARA="mpiexec -n $QE_USE_MPI"; else PARA=; fi
export OMP_NUM_THREADS=${OMP_NUM_THREADS:-1}
npass=0; ntot=0
run() { # program input output: fails unless the program says JOB DONE
  $PARA "$BIN/$1.x.exe" -in "$2" > "$3" 2> "${3%.out}.err" || return 1
  grep -q 'JOB DONE' "$3"
}
report() { # name, lines that say what differs (none: passed)
  ntot=$((ntot + 1))
  if [ -z "$2" ]; then echo "plugins - $1: Passed."; npass=$((npass + 1))
  else echo "plugins - $1: **FAILED**."; echo "$2"; echo; fi
}
# compare columns of numbers: "label value reference tolerance" lines on stdin;
# prints the lines that are outside the tolerance (relative if it ends in %)
outside() {
  awk '{ v = $(NF-2); r = $(NF-1); t = $NF; d = v - r; if (d < 0) d = -d
         if (t ~ /%$/) { sub(/%$/, "", t); a = (r < 0 ? -r : r); t = t / 100 * a }
         if (v == "" || v != v + 0 || d > t) {
           $NF = ""; $(NF-1) = ""; $(NF-2) = ""
           printf "    %s: %s, reference %s\n", $0, v, r } }'
}

# --- gipaw
test_gipaw() {
  local d=$RUN/gipaw ref=$EXT/qe-gipaw/tests/NMR/NC out
  rm -rf "$d"; mkdir -p "$d"; cd "$d" || return
  local pp; pp=$(cygpath -m "$EXT/qe-gipaw/pseudo")
  sed -e "s|pseudo_dir = .*|pseudo_dir = '$pp/'|; s|outdir = .*|outdir = './tmp/'|" "$ref/quartz-scf.in" > scf.in
  sed -e "s|tmp_dir = .*|tmp_dir = './tmp/'|" "$ref/quartz-nmr.in" > nmr.in
  if ! run pw scf.in scf.out; then report "gipaw: scf of quartz" "    pw.x did not finish: $(tail -n 3 scf.err)"; return; fi
  if ! run gipaw nmr.in nmr.out; then report "gipaw: NMR shieldings of quartz" "    gipaw.x did not finish: $(tail -n 3 nmr.err)"; return; fi
  out=$( { echo "total energy (Ry) $(awk '/^!/{print $5}' scf.out) $(awk '/^quartz-scf.out_1cpu:!/{print $5}' "$ref/7.6/RESULTS.txt") 2e-5"
           paste <(awk '/Total sigma:/{print "sigma (ppm) of atom", $2, $3, $NF}' nmr.out) \
                 <(awk '/^quartz-nmr.out_1cpu:.*Total sigma:/{print $NF, 0.05}' "$ref/7.6/RESULTS.txt")
         } | outside )
  [ "$(grep -c 'Total sigma:' nmr.out)" = 9 ] || out="$out
    $(grep -c 'Total sigma:' nmr.out) shieldings in the output, 9 expected"
  report "gipaw: NMR shieldings of quartz" "$out"
}

# --- d3q
test_d3q() {
  local d=$RUN/d3q ex=$EXT/d3q/Examples/Silicon out
  rm -rf "$d"; mkdir -p "$d"; cd "$d" || return
  cp -r "$ex/UPF" "$ex"/pw.in "$ex"/ph.in "$ex"/d3.in .
  # The reference results were made with a Gaussian in place of the delta
  # function of energy conservation; d3q now uses tetrahedra unless told otherwise.
  for f in input.LW input.TK-sma; do
    sed "s|^&[a-z]*input|&\n  delta_approx = 'gauss'|" "$ex/$f" > "$f"
  done
  if ! run pw pw.in pw.out || ! run ph ph.in ph.out; then
    report "d3q: third-order matrices of silicon" "    pw.x or ph.x did not finish: $(tail -n 3 pw.err ph.err 2>/dev/null)"; return; fi
  # the third-order dynamical matrices on a 2x2x2 grid of q-point triplets
  # (d3q.x does not end with the "JOB DONE" of the other programs)
  $PARA "$BIN/d3q.x.exe" -in d3.in > d3.out 2> d3.err
  out=
  [ "$(ls FILD3DYN 2>/dev/null | wc -l)" = "$(ls "$ex/reference/FILD3DYN" | wc -l)" ] ||
    out="    $(ls FILD3DYN 2>/dev/null | wc -l) files in FILD3DYN, reference $(ls "$ex/reference/FILD3DYN" | wc -l): $(tail -n 3 d3.err)"
  report "d3q: third-order matrices of silicon" "$out"
  [ -z "$out" ] || return
  # force constants in real space, with the acoustic sum rule, in sparse form
  # (the commands of the example's run script)
  { "$BIN/d3_q2r.x.exe" -d dyn -o mat2R > d3_q2r.out 2>&1 &&
    ls FILD3DYN/anh* | "$BIN/d3_qq2rr.x.exe" 2 2 2 -o mat3R > d3_qq2rr.out 2>&1 &&
    "$BIN/d3_asr3.x.exe" -i mat3R -o mat3R.asr -t 1.e-12 -n 10000 -p 2 > d3_asr3.out 2>&1 &&
    "$BIN/d3_sparse.x.exe" -i mat3R.asr -o mat3R.asr.sparse -t 0. -n 100 > d3_sparse.out 2>&1
  } || { report "d3q: force constants of silicon" "    $(tail -qn 2 d3_q2r.out d3_qq2rr.out d3_asr3.out d3_sparse.out 2>/dev/null)"; return; }
  # mat3R.asr: "R2 R3 value" lines (7 numbers), values in Ry/bohr^3 up to 0.03
  out=$(paste <(awk 'NF == 7 && $7 ~ /[0-9]E[-+][0-9]/ {print "force constant, line", NR, $7}' mat3R.asr) \
              <(awk 'NF == 7 && $7 ~ /[0-9]E[-+][0-9]/ {print $7, 2e-6}' "$ex/reference/mat3R.asr") | outside | head -n 5)
  [ "$(wc -l < mat3R.asr)" = "$(wc -l < "$ex/reference/mat3R.asr")" ] ||
    out="    $(wc -l < mat3R.asr) lines in mat3R.asr, reference $(wc -l < "$ex/reference/mat3R.asr")
$out"
  report "d3q: force constants of silicon" "$out"
  # phonon frequencies (cm-1) and linewidths along L-Gamma-X-W-Gamma, at 300 K
  mkdir -p LW
  $PARA "$BIN/d3_lw.x.exe" -in input.LW > output.LW 2> output.LW.err
  out=$(paste <(awk '$1 !~ /^#/ && NF >= 17 {for (i = 6; i <= 17; i++) print "point", $1, (i < 12 ? "frequency" : "linewidth"), (i - 6) % 6 + 1, $i}' LW/lw_NK_T300_s10.out 2>/dev/null) \
              <(awk '$1 !~ /^#/ && NF >= 17 {for (i = 6; i <= 17; i++) print $i, (i < 12 ? 0.05 : 0.01)}' "$ex/reference/LW/lw_NK_T300_s10.out") | outside | head -n 5)
  [ -s LW/lw_NK_T300_s10.out ] || out="    d3_lw.x wrote no linewidths: $(tail -n 3 output.LW.err)"
  report "d3q: phonon linewidths of silicon" "$out"
  # lattice thermal conductivity in the single-mode approximation
  mkdir -p TK-sma
  $PARA "$BIN/d3_tk.x.exe" -in input.TK-sma > output.TK-sma 2> output.TK-sma.err
  # "K_TOT = conf sigma T Kx Ky Kz", in W/(m K)
  out=$(paste <(awk '$1 == "K_TOT" {print "K_TOT x", $6; print "K_TOT y", $7; print "K_TOT z", $8}' output.TK-sma) \
              <(awk '$1 == "K_TOT" {print $6, "1%"; print $7, "1%"; print $8, "1%"}' "$ex/reference/output.TK-sma") | outside)
  grep -q '^K_TOT' output.TK-sma || out="    d3_tk.x wrote no conductivity: $(tail -n 3 output.TK-sma.err)"
  report "d3q: thermal conductivity of silicon" "$out"
}

# --- pw2qmcpack
test_pw2qmcpack() {
  local d=$RUN/pw2qmcpack out= h5
  rm -rf "$d"; mkdir -p "$d"; cd "$d" || return
  cp "$REPO/tests/smoke/si2.in" .
  cp "$EXT/d3q/Examples/Silicon/UPF/Si.pz-vbc.UPF" .
  printf " &inputpp\n  prefix = 'si2', outdir = './tmp/', write_psir = .false.\n /\n" > p2q.in
  if ! run pw si2.in scf.out; then report "pw2qmcpack: silicon wavefunctions" "    pw.x did not finish: $(tail -n 3 scf.err)"; return; fi
  $PARA "$BIN/pw2qmcpack.x.exe" -in p2q.in > p2q.out 2> p2q.err
  h5=tmp/si2.pwscf.h5
  if [ ! -s "$h5" ]; then report "pw2qmcpack: silicon wavefunctions" "    no $h5: $(tail -n 3 p2q.err; tail -n 3 p2q.out)"; return; fi
  # 8 valence electrons, two atoms, and one set of coefficients for each
  # k-point and band of the scf run
  # (MSYS2 would turn the name of a dataset, "/atoms/...", into a Windows path)
  h5get() { MSYS2_ARG_CONV_EXCL='*' h5dump -d "$1" "$h5" 2>/dev/null | awk '/\(0\):/{sub(/.*\(0\): */, ""); gsub(/,/, ""); print}'; }
  [ "$(h5get /electrons/number_of_electrons)" = "4 4" ] || out="    number_of_electrons: '$(h5get /electrons/number_of_electrons)', expected '4 4'"
  [ "$(h5get /atoms/number_of_atoms)" = 2 ] || out="$out
    number_of_atoms: '$(h5get /atoms/number_of_atoms)', expected 2"
  nk=$(awk '/number of k points=/{print $5}' scf.out); nb=$(awk '/number of Kohn-Sham states=/{print $5}' scf.out)
  n=$(h5ls -r "$h5" 2>/dev/null | grep -c '/electrons/kpoint_[0-9]*/spin_0/state_[0-9]*/psi_g ')
  [ -n "$nk" ] && [ "$n" = $((nk * nb)) ] || out="$out
    $n sets of wavefunction coefficients in $h5, expected $nk k-points x $nb bands"
  report "pw2qmcpack: silicon wavefunctions" "$out"
}

[ $# -gt 0 ] || set -- gipaw d3q pw2qmcpack
for t in "$@"; do "test_$t"; done
if [ $npass = $ntot ]; then echo "All done.  $npass out of $ntot tests passed."
else echo "All done.  ERROR: only $npass out of $ntot tests passed."; fi
