#!/usr/bin/env bash
# For developers: write patches/ from the working tree.
# Needs a git database of the unpatched source in $WORK/pristine.git.
set -e
. "$(dirname "$0")/env.sh"
G=(git --git-dir="$WORK/pristine.git" --work-tree="$SRC" -c core.autocrlf=false -c core.safecrlf=false)
cd "$SRC"
rm -f "$REPO"/patches/*.patch
mk() { # name file...
  local name=$1; shift
  "${G[@]}" add -N -- "$@"
  "${G[@]}" diff --no-color --no-ext-diff -- "$@" > "$REPO/patches/$name.patch"
  [ -s "$REPO/patches/$name.patch" ] || { echo "empty patch: $name" >&2; exit 1; }
}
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
echo "changed files not covered by a patch:"
"${G[@]}" diff --name-only | while read -r f; do
  grep -qF " b/$f" "$REPO"/patches/*.patch || echo "  $f"
done
wc -l "$REPO"/patches/*.patch
