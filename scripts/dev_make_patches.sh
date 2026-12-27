#!/usr/bin/env bash
# For developers: write patches/ from the working trees made by
# 2_get_source.sh. QE is compared with a git database of its unpatched source,
# $WORK/pristine.git, made here from the tarball if it is not there; the
# plugins and Environ are git clones, and ELPA is compared with its tarball.
set -e
. "$(dirname "$0")/env.sh"
GIT=(git -c core.autocrlf=false -c core.safecrlf=false)
G=("${GIT[@]}" --git-dir="$WORK/pristine.git" --work-tree="$SRC")
DIFF=(diff --no-color --no-ext-diff)
P=$REPO/patches
if [ ! -d "$WORK/pristine.git" ]; then
  echo "making $WORK/pristine.git from the tarball"
  rm -rf "${WORK:?}/.pristine"; mkdir "$WORK/.pristine"
  tar xzf "$WORK/q-e-qe-$QE_VERSION.tar.gz" -C "$WORK/.pristine"
  "${GIT[@]}" init -q --bare "$WORK/pristine.git"
  ( cd "$WORK/.pristine/q-e-qe-$QE_VERSION"
    PG=("${GIT[@]}" -c user.name=qe -c user.email=qe@localhost --git-dir="$WORK/pristine.git" --work-tree=.)
    "${PG[@]}" add -A -f . && "${PG[@]}" commit -q -m "Quantum ESPRESSO $QE_VERSION, unpatched" )
  rm -rf "${WORK:?}/.pristine"
fi
mkdir -p "$P/environ" "$P/elpa"
rm -f "$P"/*.patch "$P"/environ/*.patch "$P"/elpa/*.patch
check() { [ -s "$1" ] || { echo "empty patch: $1" >&2; exit 1; }; }
mk() { # name file...: Quantum ESPRESSO
  local name=$1; shift
  "${G[@]}" add -N -- "$@"
  "${G[@]}" "${DIFF[@]}" -- "$@" > "$P/$name.patch"
  check "$P/$name.patch"
}
mkplugin() { # name plugin file...: a plugin, with file names as seen from the QE tree
  local name=$1 plugin=$2; shift 2
  "${GIT[@]}" -C "$SRC/external/$plugin" "${DIFF[@]}" \
    --src-prefix="a/external/$plugin/" --dst-prefix="b/external/$plugin/" -- "$@" > "$P/$name.patch"
  check "$P/$name.patch"
}
mkenviron() { # name file...
  local name=$1; shift
  "${GIT[@]}" -C "$ENVIRON_SRC" "${DIFF[@]}" -- "$@" > "$P/environ/$name.patch"
  check "$P/environ/$name.patch"
}
mkelpa() { # name file...
  local name=$1 f; shift
  rm -rf "$WORK/.orig-elpa"; mkdir "$WORK/.orig-elpa"
  tar xzf "$WORK/elpa-$ELPA_VERSION.tar.gz" -C "$WORK/.orig-elpa" "${@/#/elpa-$ELPA_VERSION/}"
  for f in "$@"; do
    diff -u --label "a/$f" --label "b/$f" "$WORK/.orig-elpa/elpa-$ELPA_VERSION/$f" "$ELPA_SRC/$f" || [ $? = 1 ]
  done > "$P/elpa/$name.patch"
  rm -rf "$WORK/.orig-elpa"
  check "$P/elpa/$name.patch"
}

cd "$SRC"
mk 0001-cmake-windows-build      CMakeLists.txt external/devxlib.cmake cmake/win32/sys/times.h
mk 0002-wall-clock               UtilXlib/cptimer.c
mk 0003-files-and-directories    UtilXlib/copy.c UtilXlib/c_mkdir.c
mk 0004-memory-report            UtilXlib/memusage.c
mk 0005-sockets-winsock          Modules/sockets.c Modules/CMakeLists.txt
mk 0006-default-pseudo-dir       Modules/read_namelists.f90
mk 0007-epw-shell-commands      EPW/src/exphonon.f90 EPW/src/tdbe_mod.f90 EPW/bin/pp.py
mk 0008-epw-without-mpi         EPW/src/io/io.f90 EPW/src/use_wannier.f90
mk 0009-kcw-pioud-fixes         KCW/src/kcw_read_sym.f90 KCW/src/find_IBZ_q.f90 PIOUD/src/trpmd_base.f90 PIOUD/src/compute_scf_pioud.f90 PIOUD/src/pimd_utils.f90
mk 0010-phonon-effective-charges PHonon/PH/add_dkmds.f90
mk 0011-test-suite-benchmark-links test-suite/CMakeLists.txt
mkplugin 0012-d3q-for-qe-7.6 d3q src/d3_readin.f90 src/d3_setup.f90 \
  thermal2/PROGRAM_qha.f90 thermal2/read_md.f90
mkplugin 0013-d3q-command-line d3q src/cmdline_param.f90
mkplugin 0014-d3q-mpi-module d3q thermal2/mpi_thermal.f90
mk 0015-xml-pseudo-projectors    Modules/qes_read_module.f90 Modules/qes_bcast_module.f90
mk 0016-fft-openmp-threads       FFTXlib/src/fft_scalar.FFTW3.f90
mk 0017-default-threads          Modules/environment.f90 UtilXlib/c_ncores.c UtilXlib/CMakeLists.txt
mkplugin 0018-d3q-zgemm-arguments d3q thermal2/fc3_interp.f90
mk 0019-cp-cg-line-search        CPV/src/cg_sub.f90
mkenviron 0001-wall-clock        UtilXlib/cptimer.c
mkenviron 0002-fft-without-mpi   src/cell.f90
mkelpa 0001-fortran-dependencies fdep/fortran_dependencies.mk
mkelpa 0002-windows-c-runtime    src/elpa_index.c src/ftimings/resident_set_size.c src/ftimings/virtual_memory.c \
  src/elpa_generalized/gpu_vendor_agnostic_layer.c test/shared/GPU/test_gpu_vendor_agnostic_layerFunctions.c \
  src/helpers/aligned_mem.F90

echo "changed files not covered by a patch:"
"${G[@]}" diff --name-only | while read -r f; do
  grep -qF " b/$f" "$P"/*.patch || echo "  $f"
done
for d in d3q; do
  # (a clone on Windows shows two files whose names differ only in case, such
  # as d3q's License and LICENSE, as one changed file)
  twins=$("${GIT[@]}" -C "$SRC/external/$d" ls-files | sort -f | uniq -di)
  "${GIT[@]}" -C "$SRC/external/$d" diff --name-only | while read -r f; do
    grep -qixF -- "$f" <<< "$twins" && continue
    grep -qF " b/external/$d/$f" "$P"/*.patch || echo "  external/$d/$f"
  done
done
"${GIT[@]}" -C "$ENVIRON_SRC" diff --name-only | while read -r f; do
  grep -qF " b/$f" "$P"/environ/*.patch || echo "  Environ: $f"
done
# the trees now match the patches
patch_stamp "$P" > "$SRC/.patched"
patch_stamp "$P/environ" > "$ENVIRON_SRC/.patched"
patch_stamp "$P/elpa" > "$ELPA_SRC/.patched"
wc -l "$P"/*.patch "$P"/environ/*.patch "$P"/elpa/*.patch
