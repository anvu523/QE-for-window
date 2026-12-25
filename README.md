# Quantum ESPRESSO for Windows

Patches and scripts that build [Quantum ESPRESSO](https://www.quantum-espresso.org) 7.6
as **native 64-bit Windows programs**, from the official source. The packages
run on Windows 10/11 without WSL, Cygwin or MSYS2.

Tiếng Việt: [HUONG_DAN.md](HUONG_DAN.md)

Quantum ESPRESSO officially supports Linux/Unix and macOS only. Its source has
some `_WIN32` branches, but with gfortran they are not active and part of them
no longer compiles. Seven small patches here fix that, and two more fix bugs of
QE 7.6 that its test-suite showed; everything else is the unmodified QE 7.6
source, built with the MSYS2 UCRT64 toolchain
(gfortran, OpenBLAS, FFTW3, libxc, and Microsoft MPI + ScaLAPACK for the MPI
variant).

This is not an official Quantum ESPRESSO distribution. Please do not report
problems with these builds to the QE developers before reproducing them on a
supported system; report them [here](https://github.com/anvu523/QE-for-window/issues).

## What you get

| | |
|---|---|
| Programs | all 107 of QE's default build: `pw.x`, `ph.x`, `pp.x`, `cp.x`, `neb.x`, `hp.x`, `epw.x`, `turbo_*.x`, `kcw.x`, `xspectra.x`, `pwcond.x`, `ld1.x`, `wannier90.x`, `pw2wannier90.x`, ... |
| `QE-7.6-win64` | OpenMP threads. Needs nothing else. |
| `QE-7.6-win64-mpi` | MPI + OpenMP, ScaLAPACK. Needs the [Microsoft MPI](https://learn.microsoft.com/message-passing-interface/microsoft-mpi) runtime. |
| Libraries | OpenBLAS, FFTW3, libxc 7 |
| i-PI socket interface | yes (`pw.x --ipi host:port`) |
| Not included | HDF5 output, ELPA, GPU, the optional plugins (Environ, GIPAW, D3Q, ...) |

GitHub Actions builds and tests both variants for every change and keeps the
packages as artifacts of the run. A tag `v...` publishes the packages of the
newest such run on the
[Releases](https://github.com/anvu523/QE-for-window/releases) page; nothing is
built again for a release.

## Using a package

Unzip it anywhere and put its `bin` folder on the `PATH`. In PowerShell:

```powershell
$env:PATH = "C:\path\to\QE-7.6-win64\bin;" + $env:PATH
$env:OMP_NUM_THREADS = 4
cmd /c "pw.x -in si.scf.in > si.scf.out"
```

MPI variant (install the runtime once with `winget install -e --id Microsoft.msmpi`):

```powershell
$env:OMP_NUM_THREADS = 1
cmd /c "mpiexec -n 4 pw.x -in si.scf.in > si.scf.out"
```

- Give the input file with `-in`. In Windows PowerShell, `>` writes UTF-16 text
  that most tools reading QE output cannot handle; `cmd /c` as above writes
  plain text.
- Use at most as many MPI processes (times threads) as the PC has physical
  cores. Microsoft MPI keeps waiting processes busy, so more makes a run much
  slower.
- The parent folder of `outdir` must exist, as on Linux.
- Without `pseudo_dir` in the input and without the `ESPRESSO_PSEUDO`
  variable, pseudopotentials are looked for in `%USERPROFILE%\espresso\pseudo`.
- `bin\pp.py` (EPW's script that collects the phonon files) needs Python 3.

## Test results

QE's own unit tests and test-suite, with QE's reference results and
tolerances, are run for both variants: see [docs/TEST_RESULTS.md](docs/TEST_RESULTS.md).

| QE 7.6 | OpenMP | MPI (2 processes) |
|---|---|---|
| Unit tests | 33 of 33 | 45 of 45 |
| Test-suite | 614 of 644 | 642 of 646 |

The few tests that differ from the reference are listed with the reason in
[tests/known_deviations.txt](tests/known_deviations.txt).

## Building it yourself

Install [MSYS2](https://www.msys2.org), open the **UCRT64** window, and:

```bash
git clone https://github.com/anvu523/QE-for-window
cd QE-for-window
bash scripts/build_all.sh                  # OpenMP variant
QE_VARIANT=mpi bash scripts/build_all.sh   # MPI variant (install Microsoft MPI first)
```

A finished stage leaves a checkpoint, so running it again resumes; `CLEAN=1`
forgets the checkpoints. Everything is built in `~/qe-build` (`QE_WORK`
changes that); the package goes to `dist/`.

| Stage | Script | What it does |
|---|---|---|
| setup | `1_setup_msys2.sh` | installs compilers and libraries with `pacman` |
| source | `2_get_source.sh` | downloads the official tarball from GitLab, checks its SHA-256, applies `patches/` |
| build | `3_build.sh` | CMake + Ninja; QE's CMake fetches devxlib, mbd and wannier90 at the commits QE records |
| test | `4_test.sh` | unit tests and test-suite (pseudopotentials come from QE's server) |
| package | `5_package.sh` | programs and the DLLs they need, in one folder |
| smoke | `6_smoke_test.sh` | runs the package with no MSYS2 compiler folder on the `PATH` |

Useful variables: `JOBS`, `TEST_JOBS`, `MPI_TEST_PROCS`, `TEST_SKIP`, `SKIP_TESTS=1`,
`QE_MARCH` (`native` tunes the build for your own CPU; the default
`x86-64-v2` runs on any 64-bit CPU since about 2009), `QE_TARGETS` (for
example `pw ph` to build only some programs).

## The patches

| Patch | Problem on Windows | Fix |
|---|---|---|
| `0001-cmake-windows-build` | gfortran does not define `_WIN32`, so the Windows branches of the Fortran code (`\` separator, `NUL:` device) are not compiled | define `_WIN32` for Fortran |
| | default stack of 1 MB (8 MB on Linux) | reserve 256 MB at link time |
| | devxlib includes `<sys/times.h>`, which Windows lacks (and which is not needed) | empty header in `cmake/win32` |
| `0002-wall-clock` | the Windows branch of `cptimer.c` does not compile with a current gcc | rewritten with `GetSystemTimePreciseAsFileTime` |
| `0003-files-and-directories` | `copy.c` opens files in text mode: line ends converted, copy stops at a Ctrl-Z byte | binary mode |
| | `stat()` says "does not exist" for a path ending in `\` | drop the trailing separator first |
| `0004-memory-report` | memory report always 0 | `GlobalMemoryStatusEx`, `GetProcessMemoryInfo` |
| `0005-sockets-winsock` | the i-PI interface is a set of empty stubs | Winsock2 |
| `0006-default-pseudo-dir` | `HOME` is usually not set | fall back to `USERPROFILE` |
| `0007-epw-shell-commands` | EPW and its `pp.py` run Unix commands (`mkdir -p`, `ls \| grep \| wc`, `cp`, `rm`) | `cmd.exe` equivalents in Fortran, Python's own file functions in `pp.py` |

Patches 0001 to 0007 are active on Windows only, except binary mode in
`copy.c`, which makes no difference on Linux.

Three more patches fix bugs of QE 7.6 that have nothing to do with Windows; the
test-suite found them (the first only shows in a build without MPI, the second
with a current gfortran, the third now and then, depending on what lies in
memory after an array):

| Patch | Bug in QE 7.6 | Fix |
|---|---|---|
| `0008-epw-without-mpi` | EPW built without MPI: `epwread = .true.` crashes because `epmatwp` is allocated in the MPI branch only | allocate it |
| | EPW built without MPI: `etf_mem = 1` stops with "error reading file .epmatwp", the file being opened with the wrong record length | the record length that is read |
| `0009-kcw-pioud-fixes` | KCW: two format strings lack a comma, a run-time error with gfortran 16 | add the commas |
| | PIOUD: three arrays are used before they are allocated (crash) | only if allocated |
| `0010-phonon-effective-charges` | `ph.x`, effective charges with ultrasoft or PAW pseudopotentials: `add_dkmds` reads an array of `nbnd_occ` columns as if it had `nbnd` (occasional crash when there are empty bands) | the number of columns it has |

One limitation of QE itself remains in the OpenMP variant: EPW's iterative
Boltzmann transport solver (`iterative_bte`) needs MPI. Use the MPI variant
for it. `scripts/dev_make_patches.sh` regenerates the
patches from a modified source tree.

`scripts/testcode_win.py` runs QE's `testcode.py` under the Windows Python: it
only hands the shell commands to bash; reference data and tolerances are QE's.

## License

Quantum ESPRESSO is distributed under the GNU General Public License, version
2 or later ([LICENSE](LICENSE)); the patches and scripts here are under the
same license. If you use Quantum ESPRESSO in published work, cite it as
described at <https://www.quantum-espresso.org/quote>.
