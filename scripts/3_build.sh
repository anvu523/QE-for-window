#!/usr/bin/env bash
# Configure and compile: first Environ (and ELPA for the MPI variant), which
# QE links as external libraries, then QE with its plugins. QE's CMake fetches
# devxlib, mbd, wannier90, fox and pw2qmcpack itself, at the commits recorded
# in external/submodule_commit_hash_records.
set -e
. "$(dirname "$0")/env.sh"
OPT="-march=$QE_MARCH -mtune=generic"
quiet() { # log command...: output to the log, its end on the screen if the command fails
  local log=$1; shift
  "$@" > "$log" 2>&1 || { tail -n 40 "$log"; echo "ERROR: see $PWD/$log" >&2; exit 1; }
}

# --- Environ: its own configure and make, in one copy of the source per variant
if [ ! -f "$ENVIRON_ROOT/.built" ]; then
  echo ">>> Environ $ENVIRON_VERSION ($QE_VARIANT)"
  rm -rf "$ENVIRON_ROOT"; cp -a "$ENVIRON_SRC" "$ENVIRON_ROOT"; cd "$ENVIRON_ROOT"
  if [ "$QE_VARIANT" = mpi ]; then par="--enable-parallel MPIF90=mpifort"; else par=--disable-parallel; fi
  quiet configure.log ./configure $par --enable-openmp --with-qe="$SRC" F90=gfortran CC=gcc
  # the instruction set of QE_MARCH, and "USE mpi" as in QE (see below)
  sed -i -e "s|^FFLAGS .*|FFLAGS         = -O3 $OPT -fallow-argument-mismatch -fopenmp|" \
         -e "s|^CFLAGS .*|CFLAGS         = -O3 $OPT \$(DFLAGS) \$(IFLAGS)|" \
         -e "s|^MANUAL_DFLAGS .*|MANUAL_DFLAGS  = -D__MPI_MODULE|" make.inc
  # the three libraries only: Environ's stand-alone programs are not used
  # (and do not compile without MPI)
  for t in compile-util compile-fft compile-src; do quiet "make-$t.log" make -j "$JOBS" "$t"; done
  date > .built
fi

# --- ELPA, for the MPI variant: a static library with the generic and SSE
#     kernels, so that it runs on every CPU that QE_MARCH allows
if [ "$QE_VARIANT" = mpi ] && [ ! -f "$ELPA_ROOT/.built" ]; then
  echo ">>> ELPA $ELPA_VERSION"
  rm -rf "$WORK/elpa-build" "$ELPA_ROOT"; mkdir "$WORK/elpa-build"; cd "$WORK/elpa-build"
  # libtool converts file names with cmd.exe
  export COMSPEC=${COMSPEC:-$(cygpath -w "$SYSTEMROOT/System32/cmd.exe")}
  # -D_WIN32: gfortran does not define it for Fortran files
  quiet configure.log "$ELPA_SRC/configure" --prefix="$ELPA_ROOT" \
    FC=mpifort CC=mpicc CXX=mpicxx \
    FCFLAGS="-O3 $OPT -D_WIN32" CFLAGS="-O3 $OPT" CXXFLAGS="-O3 $OPT" \
    SCALAPACK_LDFLAGS="-lscalapack -lopenblas" SCALAPACK_FCFLAGS="" \
    --disable-shared --enable-static --disable-single-precision \
    --disable-sse-assembly-kernels --disable-avx-kernels --disable-avx2-kernels --disable-avx512-kernels \
    --disable-c-tests --disable-cpp-tests --with-test-programs=no \
    --disable-affinity-checking --disable-doxygen-doc \
    --disable-detect-mpi-launcher --enable-mpi-launcher=mpiexec
  # The library first: the helper library of ELPA's test programs uses its
  # modules, and the makefile does not know
  quiet make-lib.log make -j "$JOBS" libelpa.la
  quiet make.log make -j "$JOBS"
  quiet install.log make install
  date > "$ELPA_ROOT/.built"
fi

# --- Quantum ESPRESSO
echo ">>> Quantum ESPRESSO $QE_VERSION ($QE_VARIANT)"
# FoX makes some of its Fortran files with m4. Without m4, CMake only warns,
# and stops later because it cannot find those files
command -v m4 > /dev/null || { echo "ERROR: m4 is not installed: run scripts/1_setup_msys2.sh" >&2; exit 1; }
if [ "$QE_VARIANT" = mpi ]; then
  # "USE mpi", not mpif.h: QE includes mpif.h inside modules, and MSYS2's
  # Microsoft MPI library has MPI_IN_PLACE, MPI_STATUS_IGNORE... only for the
  # mpi module and for mpif.h included outside modules
  variant_flags="-DQE_ENABLE_MPI=ON -DQE_ENABLE_MPI_MODULE=ON -DQE_ENABLE_SCALAPACK=ON
                 -DQE_ENABLE_ELPA=ON -DELPA_ROOT=$(cygpath -m "$ELPA_ROOT")"
else
  variant_flags="-DQE_ENABLE_MPI=OFF"
fi
# HDF5: wavefunctions and charge density are written as .hdf5 files.
# FoX: the XML library that qe-gipaw needs; its CMake files are written for
# CMake 2.8, hence CMAKE_POLICY_VERSION_MINIMUM.
# -std=legacy: since version 15, a program compiled with gfortran stops at a
# FORMAT in which a comma is missing between two items. QE and its plugins
# have such FORMATs in some 25 places (gipaw.x passes one in every run);
# with this option they are accepted, as by the older compilers that QE is
# developed with. It changes nothing else in the programs.
cmake -S "$SRC" -B "$BLD" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_Fortran_COMPILER=gfortran -DCMAKE_C_COMPILER=gcc \
  -DCMAKE_Fortran_FLAGS="$OPT -std=legacy" -DCMAKE_C_FLAGS="$OPT" \
  $variant_flags -DQE_ENABLE_OPENMP=ON \
  -DQE_ENABLE_LIBXC=ON -DQE_FFTW_VENDOR=FFTW3 -DBLA_VENDOR=OpenBLAS \
  -DQE_ENABLE_HDF5=ON -DQE_ENABLE_OSCDFT=ON \
  -DQE_ENABLE_FOX=ON -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
  "-DQE_ENABLE_PLUGINS=d3q;pw2qmcpack;gipaw" \
  -DQE_ENABLE_ENVIRON=EXTERNAL -DENVIRON_ROOT="$(cygpath -m "$ENVIRON_ROOT")"
ninja -C "$BLD" -j "$JOBS" $QE_TARGETS
echo "$(ls "$BLD"/bin/*.exe | wc -l) programs in $BLD/bin"
