# Quantum ESPRESSO for Windows

Patches and scripts that build [Quantum ESPRESSO](https://www.quantum-espresso.org) 7.6
as **native 64-bit Windows programs**, from the official source, with its
plugins, Environ and ELPA. The packages run on Windows 10/11 without WSL,
Cygwin or MSYS2.

Tiếng Việt: [HUONG_DAN.md](HUONG_DAN.md)

Quantum ESPRESSO officially supports Linux/Unix and macOS only. Its source has
some `_WIN32` branches, but with gfortran they are not active and part of them
no longer compiles. The patches here fix that, make QE's OpenMP threads useful
on Windows, and fix bugs of QE 7.6, of its plugins and of Environ that the
tests showed; everything else is the unmodified source, built with the MSYS2
UCRT64 toolchain (gfortran, OpenBLAS, FFTW3, libxc, HDF5, and Microsoft MPI +
ScaLAPACK for the MPI variant).

This is not an official Quantum ESPRESSO distribution. Please do not report
problems with these builds to the QE developers before reproducing them on a
supported system; report them [here](https://github.com/anvu523/QE-for-window/issues).

## What you get

| | |
|---|---|
| Programs | 126: all of QE's own (`pw.x`, `ph.x`, `pp.x`, `cp.x`, `neb.x`, `hp.x`, `epw.x`, `turbo_*.x`, `kcw.x`, `xspectra.x`, `pwcond.x`, `ld1.x`, `wannier90.x`, ...), with OS-CDFT (`pw.x -oscdft`, `oscdft_*.x`) |
| Plugins | GIPAW (`gipaw.x`: NMR and EPR parameters), D3Q (`d3q.x`, `d3_*.x`: third-order force constants, phonon linewidths, thermal conductivity), `pw2qmcpack.x` |
| Environ 3.1.1 | implicit solvation and other embedding environments: `pw.x --environ` |
| `QE-7.6-win64` | OpenMP threads. Needs nothing else. |
| `QE-7.6-win64-mpi` | MPI + OpenMP, ScaLAPACK and ELPA. Needs the [Microsoft MPI](https://learn.microsoft.com/message-passing-interface/microsoft-mpi) runtime. |
| Libraries | OpenBLAS, FFTW3, libxc 7, HDF5, FoX; ELPA 2026.02.002 in the MPI variant |
| Saved data | wavefunctions and charge density are HDF5 files (`.hdf5`) |
| i-PI socket interface | yes (`pw.x --ipi host:port`) |
| Documentation | `Doc`: the input description of every program (`INPUT_PW.html`, ...), the manuals of GIPAW and D3Q |
| Not included | a GPU version (QE's GPU code needs NVIDIA's Fortran compiler, which exists for Linux only); PWgui (a Tcl program that needs the Itk and Iwidgets packages); the user guides in PDF |

GitHub Actions builds and tests both variants for every change and keeps the
packages as artifacts of the run. A tag `v...` publishes the packages of the
newest such run on the
[Releases](https://github.com/anvu523/QE-for-window/releases) page; nothing is
built again for a release.

## Using a package

Unzip it anywhere and put its `bin` folder on the `PATH`. In PowerShell:

```powershell
$env:PATH = "C:\path\to\QE-7.6-win64\bin;" + $env:PATH
cmd /c "pw.x -in si.scf.in > si.scf.out"
```

MPI variant (install the runtime once with `winget install -e --id Microsoft.msmpi`):

```powershell
cmd /c "mpiexec -n 4 pw.x -in si.scf.in > si.scf.out"
```

- Give the input file with `-in`. In Windows PowerShell, `>` writes UTF-16 text
  that most tools reading QE output cannot handle; `cmd /c` as above writes
  plain text.
- Threads: if `OMP_NUM_THREADS` is not set, the OpenMP variant uses one thread
  for each physical core and the MPI variant one thread for each process. Set
  the variable to choose another number (`$env:OMP_NUM_THREADS = 4`). Threads
  speed up large systems; small ones run as fast with one. See
  [OpenMP threads](#openmp-threads).
- Use at most as many MPI processes (times threads) as the PC has physical
  cores. Microsoft MPI keeps waiting processes busy, so more makes a run much
  slower.
- The parent folder of `outdir` must exist, as on Linux.
- Wavefunctions and charge density are HDF5 files. The `.dat` files of a QE
  built without HDF5 (the packages v7.6 and v7.6.1 were) are not read: run the
  scf calculation again.
- Without `pseudo_dir` in the input and without the `ESPRESSO_PSEUDO`
  variable, pseudopotentials are looked for in `%USERPROFILE%\espresso\pseudo`.
- Environ reads its input from a file `environ.in` in the folder where
  `pw.x --environ` runs; `Doc\INPUT_Environ.html` describes it.
- `bin\pp.py` (EPW's script that collects the phonon files) needs Python 3.

## Test results

The tests that come with the sources, with their own reference results and
tolerances, are run for both variants: see [docs/TEST_RESULTS.md](docs/TEST_RESULTS.md).

| QE 7.6 | OpenMP | MPI (2 processes) |
|---|---|---|
| Unit tests of QE | 33 of 33 | 45 of 45 |
| Test-suite of QE | 618 of 652 | 646 of 654 |
| Test-suite of Environ | 71 of 71 | 68 of 71 |
| Checks of the plugins | 6 of 6 | 6 of 6 |

The tests that differ from the reference are listed with the reason in
[tests/known_deviations.txt](tests/known_deviations.txt); none fails without
a known cause. Of the 34 of the OpenMP variant, 28 are EPW's iterative
Boltzmann solver, which needs MPI.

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
| source | `2_get_source.sh` | downloads QE's official tarball from GitLab and ELPA's from its site (SHA-256 checked), the plugins d3q and qe-gipaw and Environ from their git repositories (fixed commits); applies `patches/` |
| build | `3_build.sh` | Environ and ELPA with their own `configure` and `make`, then QE with CMake + Ninja; QE's CMake fetches devxlib, mbd, wannier90, fox and pw2qmcpack at the commits QE records |
| test | `4_test.sh` | QE's unit tests and test-suite, Environ's test-suite, checks of the plugins (pseudopotentials come from QE's server) |
| package | `5_package.sh` | programs and the DLLs they need, `Doc`, licences, in one folder |
| smoke | `6_smoke_test.sh` | runs the package with no MSYS2 compiler folder on the `PATH` |

Useful variables: `JOBS`, `TEST_JOBS`, `MPI_TEST_PROCS`, `TEST_SKIP`, `SKIP_TESTS=1`,
`QE_MARCH` (`native` tunes the build for your own CPU; the default
`x86-64-v2` runs on any 64-bit CPU since about 2009), `QE_TARGETS` (for
example `pw ph` to build only some programs).

## OpenMP threads

In the packages up to v7.6.1 a run with more than one thread was many times
*slower* than with one: 20 s instead of 0.7 s for a two-atom silicon cell on
12 threads. Two things came together. QE transforms a wavefunction stick by
stick, and FFTW, when it is given threads, starts them for every single stick;
and starting the threads of a parallel region takes gfortran's OpenMP library
some 20 to 50 microseconds on Windows, far longer than the transform of a
stick. (On Linux the waiting threads spin for a while between two regions,
which hides most of this cost.)

Patch `0016` moves the sharing one level up: the OpenMP threads of QE share
the sticks and the planes of a transform among themselves, each executing
FFTW plans made for one thread, and grids of fewer than 64000 points stay with
one thread. Patch `0017` makes one thread for each physical core the default
(the default of OpenMP, one thread for each logical processor, is slower than
one thread alone on a PC with hyper-threading).

Times of `pw.x` in seconds on a 6-core PC (Ryzen 5 7535HS), silicon supercells:

| Threads | 2 atoms | 64 atoms | 216 atoms (2 scf steps) |
|---|---|---|---|
| 1 | 0.59 | 6.4 | 49.6 |
| 2 | 0.63 | 5.1 | |
| 4 | | 4.4 | 27.7 |
| 6 | 0.70 | 5.2 | 27.1 |
| 12 | 0.73 | 8.8 | 31.0 |
| 2, before the patch | 8 | 52.7 | |

The energies are the same for every number of threads.

## The patches

For Windows:

| Patch | Problem on Windows | Fix |
|---|---|---|
| `0001-cmake-windows-build` | gfortran does not define `_WIN32`, so the Windows branches of the Fortran code (`\` separator, `NUL:` device) are not compiled | define `_WIN32` for Fortran |
| | default stack of 1 MB (8 MB on Linux) | reserve 256 MB at link time |
| | devxlib includes `<sys/times.h>`, which Windows lacks (and which is not needed) | empty header in `cmake/win32` |
| | link errors with a static ELPA: CMake puts ScaLAPACK before it | name ScaLAPACK after ELPA |
| `0002-wall-clock` | the Windows branch of `cptimer.c` does not compile with a current gcc | rewritten with `GetSystemTimePreciseAsFileTime` |
| `0003-files-and-directories` | `copy.c` opens files in text mode: line ends converted, copy stops at a Ctrl-Z byte | binary mode |
| | `stat()` says "does not exist" for a path ending in `\` | drop the trailing separator first |
| `0004-memory-report` | memory report always 0 | `GlobalMemoryStatusEx`, `GetProcessMemoryInfo` |
| `0005-sockets-winsock` | the i-PI interface is a set of empty stubs | Winsock2 |
| `0006-default-pseudo-dir` | `HOME` is usually not set | fall back to `USERPROFILE` |
| `0007-epw-shell-commands` | EPW and its `pp.py` run Unix commands (`mkdir -p`, `ls \| grep \| wc`, `cp`, `rm`) | `cmd.exe` equivalents in Fortran, Python's own file functions in `pp.py` |
| `0013-d3q-command-line` | the D3Q tools (`d3_q2r.x`, `d3_asr3.x`, ...) look for their options in the whole command line, and a Windows shell passes the program with its folder: `-o` was found in `C:\qe-omp\bin\d3_q2r.x.exe` | parse the arguments only; an option begins after a blank |
| `0014-d3q-mpi-module` | D3Q includes `mpif.h` inside a module; with the Microsoft MPI library of MSYS2 that leaves `MPI_IN_PLACE` undefined at link time | `USE mpi`, as QE does |
| `0016-fft-openmp-threads` | more than one OpenMP thread made every run many times slower (see above) | the OpenMP threads share sticks and planes |
| `0017-default-threads` | default of one thread for each logical processor | one for each physical core; one for each MPI process |
| `environ/0001-wall-clock` | as `0002`, in Environ's copy of the file | |
| `elpa/0001-fortran-dependencies` | ELPA's makefile for the Fortran module dependencies writes to `/dev/stdout` and does not know program names that end in `.exe` | write to the pipe; strip `$(EXEEXT)` |
| `elpa/0002-windows-c-runtime` | ELPA uses what the Windows C runtime lacks or declares differently: `/proc`, `alloca.h`, `posix_memalign`, the count type of `lfind` | the Windows equivalents |

These are active on Windows only, except binary mode in `copy.c`, the parsing
of `0013` and the thread sharing of `0016`, which would work the same on
Linux.

Bugs that have nothing to do with Windows; the tests found them:

| Patch | Bug | Fix |
|---|---|---|
| `0008-epw-without-mpi` | EPW built without MPI: `epwread = .true.` crashes because `epmatwp` is allocated in the MPI branch only | allocate it |
| | EPW built without MPI: `etf_mem = 1` stops with "error reading file .epmatwp", the file being opened with the wrong record length | the record length that is read |
| `0009-kcw-pioud-fixes` | KCW: two format strings lack a comma, a run-time error with gfortran 15 and later | add the commas |
| | PIOUD: three arrays are used before they are allocated (crash) | only if allocated |
| `0010-phonon-effective-charges` | `ph.x`, effective charges with ultrasoft or PAW pseudopotentials: `add_dkmds` reads an array of `nbnd_occ` columns as if it had `nbnd` (occasional crash when there are empty bands) | the number of columns it has |
| `0011-test-suite-benchmark-links` | CMake stops in `test-suite` when OS-CDFT is enabled: the search for the reference file of a test ends at 50, "not found" is tested as 10 | test for 50 |
| `0012-d3q-for-qe-7.6` | the D3Q commit that QE 7.6 records does not compile with QE 7.6 (`sgam_ph` became `sgam_lr`; `matches` and `imatches` moved into a module) | adapt the five files that use them (one of them in `0013`) |
| `0015-xml-pseudo-projectors` | QE built with FoX: every program that reads `data-file-schema.xml` crashes, because the list of `l` values of a pseudopotential is read into an array that was never allocated; with MPI it is then broadcast to processes that have no array either | allocate it in both places |
| `0018-d3q-zgemm-arguments` | D3Q gives real numbers to BLAS's `ZGEMM` where it takes complex ones, so the imaginary part is whatever follows in memory: the phonon linewidths of `d3_lw.x` and `d3_tk.x` came out a few hundred times too large | complex constants, as D3Q itself has them since |
| `0019-cp-cg-line-search` | `cp.x` with `electron_dynamics = 'cg'`: the line search fits a parabola to three energies. When the electrons are already at the minimum (the last minimization of a run), these differ by rounding errors only, and if the quadratic coefficient comes out as exactly 0, the step `-b/(2a)` is infinite. Wavefunctions, forces and energies are then NaN, and the run ends with a segmentation fault while it writes the restart file (1 of 82 runs of one test) | such a parabola has no minimum: take the trial step or half of it, as the routine already does for a negative coefficient |
| `environ/0002-fft-without-mpi` | Environ 3.1.1 built without MPI does not work: its Fourier transforms always go through the parallel driver, which without MPI returns garbage, and `pw.x --environ` stops when the polarization does not converge | a serial FFT descriptor without MPI |

Two more things are set by the build script instead of a patch:

- `-std=legacy` for QE's Fortran files. Since version 15 a program compiled
  with gfortran stops at a FORMAT in which a comma is missing between two
  items; QE and its plugins have such FORMATs in some 25 places besides
  the two of `0009` (`gipaw.x` passes one in every run). With this option
  they are accepted, as by older compilers.
- qe-gipaw at its tag `7.6`: the commit that QE 7.6 records for this plugin is
  older and does not compile with QE 7.6.

One limitation of QE itself remains in the OpenMP variant: EPW's iterative
Boltzmann transport solver (`iterative_bte`) needs MPI. Use the MPI variant
for it. `scripts/dev_make_patches.sh` regenerates the
patches from modified source trees.

`scripts/testcode_win.py` runs QE's `testcode.py` under the Windows Python: it
hands the shell commands to bash and adds one check. A test also fails when
the program stops with an error message that the reference run does not have,
or does not reach "JOB DONE" where the reference run did; QE's own scripts
compare whatever such a run has printed. Reference data and tolerances are
those of QE and of Environ. `scripts/plugin_tests.sh` compares runs of the
plugins with the reference results that come with them.

## License

Quantum ESPRESSO is distributed under the GNU General Public License, version
2 or later ([LICENSE](LICENSE)); the patches and scripts here are under the
same license. The packages contain the licence texts of the plugins and
libraries they include. If you use Quantum ESPRESSO in published work, cite it
as described at <https://www.quantum-espresso.org/quote>.
