#!/usr/bin/env bash
# Install the compilers and libraries (only what is missing).
set -e
. "$(dirname "$0")/env.sh"
P=mingw-w64-ucrt-x86_64
# make and perl: for the makefiles of Environ and ELPA
# m4: FoX makes some of its Fortran files with it
# tcl, tcllib and libxslt (xsltproc): for QE's helpdoc, which writes the
# descriptions of the input files that go into the package
pkgs="git patch diffutils make perl m4 tar $P-gcc $P-gcc-fortran $P-cmake $P-ninja $P-pkgconf $P-python
      $P-openblas $P-fftw $P-libxc $P-hdf5 $P-tcl $P-tcllib $P-libxslt"
[ "$QE_VARIANT" = mpi ] && pkgs="$pkgs $P-msmpi $P-scalapack"
pacman -S --needed --noconfirm $pkgs
