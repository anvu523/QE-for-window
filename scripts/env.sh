# Common settings, sourced by the other scripts.
# Override any of these from the environment before running a script.
QE_VERSION=${QE_VERSION:-7.6}
QE_URL=${QE_URL:-https://gitlab.com/QEF/q-e/-/archive/qe-$QE_VERSION/q-e-qe-$QE_VERSION.tar.gz}
QE_SHA256=${QE_SHA256:-945c8f16ab330c8f0b30f4de1a9a088b85038476fcd819394e641f4d2d8b7d51}
PSEUDO_URL=${PSEUDO_URL:-https://pseudopotentials.quantum-espresso.org/upf_files}

# Plugins that QE takes from other repositories and that need another commit
# than the one QE records, or a patch (name, commit, URL). The others (fox,
# pw2qmcpack, devxlib, mbd, wannier90) are fetched by QE's CMake itself.
#   qe-gipaw  its tag 7.6: the commit that QE 7.6 records is older and does
#             not compile with QE 7.6
#   d3q       the commit that QE 7.6 records, with patches/0012 to 0014 and 0018
QE_PLUGIN_SOURCES=${QE_PLUGIN_SOURCES:-"
qe-gipaw 4ae3c458560c6d3f7eebf2aec748d36248d3a3dd https://github.com/dceresoli/qe-gipaw.git
d3q      6e5f97816af439702196c248ec2ad0092c561b89 https://github.com/anharmonic/d3q.git
"}
# Environ (solvation and other embedding environments), its tag v3.1.1
ENVIRON_VERSION=${ENVIRON_VERSION:-3.1.1}
ENVIRON_URL=${ENVIRON_URL:-https://github.com/environ-developers/Environ.git}
ENVIRON_COMMIT=${ENVIRON_COMMIT:-541cd7cb42dc1d8d9af96aa2f80e340c566af5b7}
# ELPA (eigensolvers for the MPI variant)
ELPA_VERSION=${ELPA_VERSION:-2026.02.002}
ELPA_URL=${ELPA_URL:-https://elpa.mpcdf.mpg.de/software/tarball-archive/Releases/$ELPA_VERSION/elpa-$ELPA_VERSION.tar.gz}
ELPA_SHA256=${ELPA_SHA256:-02e3c59fec53cd8eb66a4cc15fa4fbf190cf9654227223fb8ad55713e9427932}

# Which build to make:
#   omp  (default) OpenMP threads only; the package runs on any Windows PC
#   mpi  MPI + OpenMP, with ScaLAPACK and ELPA; needs the Microsoft MPI runtime
QE_VARIANT=${QE_VARIANT:-omp}
case "$QE_VARIANT" in
  omp) VSUFFIX="" ;;
  mpi) VSUFFIX="-mpi" ;;
  *) echo "ERROR: QE_VARIANT must be omp or mpi (got '$QE_VARIANT')." >&2; exit 1 ;;
esac

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${QE_WORK:-$HOME/qe-build}                 # everything is built here
SRC=$WORK/q-e-qe-$QE_VERSION                    # patched source tree (shared by both variants)
ENVIRON_SRC=$WORK/Environ-$ENVIRON_VERSION      # patched Environ source (shared by both variants)
ENVIRON_ROOT=$WORK/environ-$QE_VARIANT          # Environ built for this variant
ELPA_SRC=$WORK/elpa-$ELPA_VERSION               # patched ELPA source
ELPA_ROOT=$WORK/elpa-root                       # ELPA installed here (MPI variant)
BLD=${QE_BUILD_DIR:-$WORK/build-$QE_VARIANT}    # CMake build directory
TESTS=${QE_TESTS_DIR:-$WORK/tests-$QE_VARIANT}  # copy of the test-suite and its results
DIST=${QE_DIST:-$REPO/dist/QE-$QE_VERSION-win64$VSUFFIX}  # standalone package
JOBS=${JOBS:-$(( $(nproc) > 2 ? $(nproc) - 2 : 1 ))}
QE_TARGETS=${QE_TARGETS:-}                      # ninja targets; empty = everything
QE_MARCH=${QE_MARCH:-x86-64-v2}                 # any 64-bit CPU since about 2009

# Checksum of a set of patches: a patched tree records the one it was made with.
patch_stamp() { cat "$1"/*.patch | sha256sum | cut -d' ' -f1; }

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
