#!/usr/bin/env bash
# Configure and compile. QE's CMake fetches devxlib, mbd and wannier90 itself,
# at the commits recorded in external/submodule_commit_hash_records.
set -e
. "$(dirname "$0")/env.sh"
if [ "$QE_VARIANT" = mpi ]; then
  # "USE mpi", not mpif.h: QE includes mpif.h inside modules, and MSYS2's
  # Microsoft MPI library has MPI_IN_PLACE, MPI_STATUS_IGNORE... only for the
  # mpi module and for mpif.h included outside modules
  variant_flags="-DQE_ENABLE_MPI=ON -DQE_ENABLE_MPI_MODULE=ON -DQE_ENABLE_SCALAPACK=ON"
else
  variant_flags="-DQE_ENABLE_MPI=OFF"
fi
cmake -S "$SRC" -B "$BLD" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_Fortran_COMPILER=gfortran -DCMAKE_C_COMPILER=gcc \
  -DCMAKE_Fortran_FLAGS="-march=$QE_MARCH -mtune=generic" \
  -DCMAKE_C_FLAGS="-march=$QE_MARCH -mtune=generic" \
  $variant_flags -DQE_ENABLE_OPENMP=ON \
  -DQE_ENABLE_LIBXC=ON -DQE_FFTW_VENDOR=FFTW3 -DBLA_VENDOR=OpenBLAS
ninja -C "$BLD" -j "$JOBS" $QE_TARGETS
echo "$(ls "$BLD"/bin/*.exe | wc -l) programs in $BLD/bin"
