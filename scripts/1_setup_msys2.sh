#!/usr/bin/env bash
# Install the compilers and libraries (only what is missing).
set -e
. "$(dirname "$0")/env.sh"
P=mingw-w64-ucrt-x86_64
pkgs="git patch diffutils $P-gcc $P-gcc-fortran $P-cmake $P-ninja $P-pkgconf $P-python
      $P-openblas $P-fftw $P-libxc"
[ "$QE_VARIANT" = mpi ] && pkgs="$pkgs $P-msmpi $P-scalapack"
pacman -S --needed --noconfirm $pkgs
