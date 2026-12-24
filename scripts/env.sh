# Common settings, sourced by the other scripts.
# Override any of these from the environment before running a script.
QE_VERSION=${QE_VERSION:-7.6}
QE_URL=${QE_URL:-https://gitlab.com/QEF/q-e/-/archive/qe-$QE_VERSION/q-e-qe-$QE_VERSION.tar.gz}
QE_SHA256=${QE_SHA256:-945c8f16ab330c8f0b30f4de1a9a088b85038476fcd819394e641f4d2d8b7d51}
PSEUDO_URL=${PSEUDO_URL:-https://pseudopotentials.quantum-espresso.org/upf_files}

# Which build to make:
#   omp  (default) OpenMP threads only; the package runs on any Windows PC
#   mpi  MPI + OpenMP, with ScaLAPACK; needs the Microsoft MPI runtime
QE_VARIANT=${QE_VARIANT:-omp}
case "$QE_VARIANT" in
  omp) VSUFFIX="" ;;
  mpi) VSUFFIX="-mpi" ;;
  *) echo "ERROR: QE_VARIANT must be omp or mpi (got '$QE_VARIANT')." >&2; exit 1 ;;
esac

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${QE_WORK:-$HOME/qe-build}                 # everything is built here
SRC=$WORK/q-e-qe-$QE_VERSION                    # patched source tree (shared by both variants)
BLD=$WORK/build-$QE_VARIANT                     # CMake build directory
TESTS=$WORK/tests-$QE_VARIANT                   # copy of the test-suite and its results
DIST=${QE_DIST:-$REPO/dist/QE-$QE_VERSION-win64$VSUFFIX}  # standalone package
JOBS=${JOBS:-$(( $(nproc) > 2 ? $(nproc) - 2 : 1 ))}
QE_TARGETS=${QE_TARGETS:-}                      # ninja targets; empty = everything
QE_MARCH=${QE_MARCH:-x86-64-v2}                 # any 64-bit CPU since about 2009

if [ "${MSYSTEM:-}" != "UCRT64" ]; then
  echo "ERROR: run this from the MSYS2 UCRT64 shell (MSYSTEM=UCRT64)." >&2
  exit 1
fi

# Microsoft MPI runtime (mpiexec.exe). Its installer sets MSMPI_BIN.
if [ "$QE_VARIANT" = mpi ]; then
  MSMPI_DIR=$(cygpath -u "${MSMPI_BIN:-C:\\Program Files\\Microsoft MPI\\Bin}")
  MSMPI_DIR=${MSMPI_DIR%/}
  if [ ! -x "$MSMPI_DIR/mpiexec.exe" ]; then
    echo "ERROR: Microsoft MPI not found; install it with: winget install -e --id Microsoft.msmpi" >&2
    exit 1
  fi
  export PATH="$MSMPI_DIR:$PATH"
fi
