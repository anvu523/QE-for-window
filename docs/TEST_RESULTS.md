# Test results

Quantum ESPRESSO 7.6 with its plugins and Environ 3.1.1, both variants, tested
on 27 December 2026 with the tests that come with the sources: their inputs,
their reference results and their tolerances. Two inputs are not as they came;
both are described under [Environ and the plugins](#environ-and-the-plugins).

| | OpenMP variant | MPI variant |
|---|---|---|
| Unit tests of QE (`ctest -L unit`) | 33 of 33 | 45 of 45 |
| Test-suite of QE, tests run | 652 in 110 directories | 654 in 111 directories |
| Passed | 618 | 646 |
| Differ from the reference, cause known | 34 | 8 |
| Failed without explanation | 0 | 0 |
| Test-suite of Environ, 16 directories | 71 of 71 | 68 of 71, cause of the 3 known |
| Checks of the plugins | 6 of 6 | 6 of 6 |
| Smoke test of the package (`6_smoke_test.sh`) | passed | passed |

The MPI variant ran every test with 2 MPI processes (`MPI_TEST_PROCS=2`);
both variants with `OMP_NUM_THREADS=1`, as QE's test-suite does.

## By program

| Tests of | Directories | OpenMP | MPI |
|---|---|---|---|
| `pw.x` | 36 | 260 of 261 | 260 of 261 |
| `ph.x` and its tools | 19 | 93 of 93 | 92 of 93 |
| `cp.x` | 9 | 35 of 35 | 35 of 35 |
| `hp.x` | 11 | 41 of 41 | 40 of 41 |
| TDDFPT | 4 | 12 of 13 | 13 of 13 |
| EPW | 19 | 131 of 160 | 160 of 160 |
| KCW | 4 | 25 of 25 | 25 of 25 |
| QEHeat | 3 | 10 of 10 | 10 of 10 |
| PIOUD | 1 | 2 of 3 | 2 of 3 |
| `pp.x` | 1 | 2 of 2 | 2 of 2 |
| ZG | 1 | 1 of 1 | 1 of 1 |
| OS-CDFT | 2 | 6 of 8 | 4 of 8 |
| image parallelism | 1 | not applicable | 2 of 2 |
| Environ (`pw.x --environ`) | 16 | 71 of 71 | 68 of 71 |
| GIPAW, D3Q, pw2qmcpack | | 6 of 6 | 6 of 6 |

## Environ and the plugins

**Environ.** The test-suite in `tests/` of Environ 3.1.1 (the 16 directories
of its default set: solvents, electrolytes, slabs, external charges, ...) is
run by QE's copy of testcode, with Environ's reference results and tolerances
(energy 0.00005 Ry, force 0.001 Ry/bohr). One input is changed: in
`pw_spin/radical.in`, `starting_magnetization(1) = 1` is written as
`0.9999999`. The reference was made by QE 7.0, where 1 meant full
polarization. QE 7.6 reads a value of 1 or more as Bohr magnetons, for carbon
a quarter of that polarization, and the calculation then ends in the doublet
state of the CH radical (-12.0858 Ry) instead of the quartet of the reference
(-12.0611 Ry). With 0.9999999 both runs of the directory give the reference
energy to 3e-8 Ry in the OpenMP variant.

**Plugins.** QE's test-suite has no tests for them. `scripts/plugin_tests.sh`
runs examples that come with the plugins and compares with the results that
come with them:

| Check | What is compared | With |
|---|---|---|
| GIPAW: NMR shieldings of quartz | total energy (2e-5 Ry) and the 9 shieldings (0.05 ppm) | `tests/NMR/NC/7.6/RESULTS.txt` of qe-gipaw |
| D3Q: third-order matrices of silicon | `d3q.x` writes the 26 files of the reference | `Examples/Silicon/reference` of d3q |
| D3Q: force constants | the 65454 lines of `mat3R.asr` (2e-6 Ry/bohr^3), made by `d3_q2r.x`, `d3_qq2rr.x`, `d3_asr3.x` | same |
| D3Q: phonon linewidths | frequencies (0.05 cm-1) and linewidths (0.01 cm-1) of the 6 modes at 151 points, from `d3_lw.x` | same |
| D3Q: thermal conductivity | `d3_tk.x`, single-mode approximation: 97.995 W/(m K) against 97.996 (1 %) | same |
| pw2qmcpack: silicon wavefunctions | the HDF5 file read back with `h5dump`: 8 electrons, 2 atoms, coefficients for every k-point and band | the `pw.x` run |

The inputs of `d3_lw.x` and `d3_tk.x` get one more line,
`delta_approx = 'gauss'`: the reference results were made with a Gaussian for
the conservation of energy, and D3Q now uses tetrahedra unless it is told
otherwise (which changes the linewidths of this unconverged example by up to
0.4 cm-1).

## Tests that differ from the reference

They are listed one by one in
[tests/known_deviations.txt](../tests/known_deviations.txt);
`scripts/4_test.sh` fails for any other difference.

**OpenMP variant, 28 EPW tests** (in `epw_2D`, `epw_hall`, `epw_metal`,
`epw_mob_ibte`, `epw_mob_ibte_sym`, `epw_mob_polar`). The iterative Boltzmann
transport solver of EPW works only in an MPI build; without MPI it stops with
`transport_ibte: error in reading sparse_q`, and the tests that follow it in
the same directory have nothing to read. The same 28 tests pass in the MPI
variant. For these calculations use the MPI package.

**OpenMP variant, `pw_metaGGA - metaGGA-spin.in`.** The SCF cycle converges in
25 iterations where the reference needed 35 (tolerance 8). The energy agrees:
-38.54270236 Ry against -38.54270125 Ry.

**`epw_base - epw4.in`.** One of 804 self-energy values is 0.0755 meV in the
OpenMP variant against 0.0555 meV. It is a value at a change of sign, between
neighbours of about 100 meV, and the test has only a relative tolerance for
it (35 %). The difference of 0.02 meV is that of the neighbouring values,
which pass. With 2 MPI processes the value is 0.0711 meV and passes.

**Both variants, `pioud_diamond - diamond_pimd.in`.** The temperature of the
last step of a short path-integral molecular dynamics run is 345.967 K
against 345.9651 K, tolerance 0.0008 K. The other two tests of the directory
pass.

**MPI variant with 2 processes, three tests of QE.** With 4 processes
(`MPI_TEST_PROCS=4`) the three directories pass completely: `ph_metal` 8 of
8, `pw_relax` 7 of 7, `hp_metal_paw_magn` 2 of 2. QE's reference results of
the first two tests below were made with 4 MPI processes, that of the third
with a serial build. With 2 processes:

- `hp_metal_paw_magn - Fe.scf.in`: only the number of SCF iterations differs
  (34 against 21); the `hp.x` test that uses its result passes.
- `ph_metal - al.elph.notrans.in`: one electron-phonon linewidth at one q
  point is 36.33 GHz against 34.78 GHz (tolerance 1.5 GHz).
- `pw_relax - relax2-bfgs_ndim3.in`: the BFGS optimizer with `bfgs_ndim = 3`
  takes an uphill step at the fourth step and then repeats it until the limit
  of 50 steps. Run by hand, the same input converges in 8 steps with 1 and
  with 3 processes and in 9 steps with 4, to the reference energy. Why 2
  processes behave differently has not been investigated; the other six
  relaxation tests of the directory pass with 2 processes.

**MPI variant with 2 processes, three tests of Environ.** The OpenMP variant
passes them; their reference results were made with 1 process. `pw.x` adds
random numbers to the starting wavefunctions, and every MPI process draws
them for its own plane waves, so a run with another number of processes
starts from other wavefunctions. In these three tests, what the test
compares still depends on that when the SCF cycle ends:

- `pw_regions - pw.in (outslab-default.in)`: the energy is -34.26985574 Ry
  against -34.26979066 Ry, tolerance 0.00005 Ry. In the last iterations the
  energy still changes by 0.00006 to 0.00012 Ry from one to the next, in the
  reference run as well. Run by hand, 1 process gives the reference energy,
  3 processes -34.26989058 Ry and 4 processes -34.26980589 Ry. With
  `startingwfc = 'atomic'`, which leaves no random numbers in this system, 1
  and 2 processes give the same energy to the last digit (-34.26978862 Ry
  after 29 iterations).
- `pw_externals - slab.in (externals_2d_dielectric_default.in)`: 17 SCF
  iterations against 20, tolerance 2.5. At iteration 17 the estimated
  accuracy is 4.2e-6 Ry, under the `conv_thr` of 5e-6 Ry; the reference run
  had 6.0e-6 Ry there and went on. The energy is within tolerance:
  -623.70651873 Ry against -623.70648747 Ry.
- `pw_spin - radical.in (vacuum-pcc.in)`: the total force is 0.049748 Ry/bohr
  against 0.048507, tolerance 0.001; the energy is within tolerance. The
  input sets `conv_thr = 5e-3`, the cycle ends after 3 iterations at an
  estimated accuracy of 0.0016 Ry, and one of the six starting wavefunctions
  is random numbers only. The OpenMP variant gives 0.048505.

**Tests that pass or fail from one run to the next.** Two runs of the same
program with the same input do not give the same numbers to the last digit.
The total energy of the 12-atom cell of the OS-CDFT tests, without
constraint, was -361.3583188608609, -361.3583188608616, -361.3583188608518
and -361.3583188608518 Ha in four runs of the OpenMP variant with one thread:
13 digits agree. (Two atoms of silicon gave the same 16 digits in five runs
of the OpenMP variant; with 2 MPI processes the last digit changed.)

The reason is in QE, not in Windows. QE makes its FFTW plans with
`FFTW_MEASURE` (`FFTXlib/src/fft_scalar.FFTW3.f90`): at the start of a run,
FFTW times several ways to do each transform and keeps the fastest. Which one
wins changes from run to run, and each of them rounds differently. `cp.x` and
`pw.x` built for this check from the same source, but with `FFTW_ESTIMATE` in
that file (FFTW then chooses without timing), repeat themselves digit for
digit:

| Different results in repeated runs | Programs of the packages | Built with `FFTW_ESTIMATE` |
|---|---|---|
| `cp.x`, `cp_sio2 - sio2-us-lda-cg.in`, OpenMP variant, one thread | 8 in 8 runs | 1 in 8 runs |
| the same, 2 MPI processes | 128 in 128 runs | 1 in 8 runs |
| `pw.x`, the 12-atom cell, OpenMP variant, one thread | 2 in 4 runs | 1 in 4 runs |
| the same, 2 MPI processes | 4 in 4 runs | 1 in 4 runs |

For `cp.x` a result is every number that the run prints with 10 or more
decimals (1036 numbers), for `pw.x` the total energy in the XML file (16
digits). Windows also loads a program at other addresses in every run; the
programs built with `FFTW_ESTIMATE` are loaded like that too, so this does
not change the numbers.

The packages keep `FFTW_MEASURE`, as QE has it. The differences do not
matter for a result, but a calculation that amplifies them takes another path
in every run.

- OS-CDFT, the four tests of `oscdft_pw` that apply a constraint. In `scf.in`
  three runs of the OpenMP variant print the same energy, digit for digit, in
  each of the first 37 iterations; then they drift apart, by 0.000002 Ry at
  iteration 60 and by 0.0006 Ry at iteration 89, and reach convergence at
  different iterations or not at all within the 100 that the input allows.
  The reference results were made with 8 MPI processes. Each number below is
  one run. The first of a cell was run by `4_test.sh` (for the OpenMP variant
  and for 2 processes it is the run counted in the tables above), the others
  by hand:

  | | Reference | OpenMP variant | MPI, 2 processes | MPI, 8 processes |
  |---|---|---|---|---|
  | `scf.in`: SCF iterations | 84 | 96, 89, not converged | 98, not converged, 94 | 83, 90 |
  | `k.in`: SCF iterations | 56 | 57, 57, 57 | 86, 78, 84 | 56 |
  | `relax.in`: steps of the relaxation | 9 | 9, 10, 11 | 10, 10, 11 | 10 |
  | `normcons.in`: steps of the relaxation | 9 | 7, 9, 9 | 10, 10, 9 | 10, 9 |

  The test allows 8 iterations more or fewer; a relaxation with another
  number of steps prints more or fewer band energies than the reference,
  which the test counts as a difference. The final energies of the converged
  runs agree with the reference to 0.0003 Ry (tolerance 0.0008 Ry). Of the 6
  tests of the directory, 4 passed in the run of the OpenMP variant that is
  counted above, 2 in that with 2 MPI processes, and 4 in a run with 8
  processes (`MPI_TEST_PROCS=8`).
- `tddfpt_eels-al - Al_uspp.tddfpt-eels.in`: the last value of the inverse
  dielectric function was 0.226196 in one run and 0.226244 in another on the
  same machine, and 0.226202 on the GitHub runner, against 0.226097 with a
  tolerance of 0.0001. Whether this is the same amplification has not been
  checked.
- `zg_conf - zg.in`, for another reason: `ZG.x` draws random numbers without
  a fixed seed. Three runs of this input on the same machine gave three
  different configurations (after 519, 1516 and 4062 trials), so the
  comparison with the reference (tolerance 0.0005 and 25 %) passes or fails
  by chance.

In the runs counted above `zg_conf` passed in both variants, and
`tddfpt_eels-al` in the MPI variant only.

## Directories that were not run

| Directory | Reason |
|---|---|
| `tddfpt_hyb` | its inputs give the pseudopotential folder as an absolute path of another machine |
| `ph_multipole` | needs the Python modules numpy, scipy and spglib; it runs when they are installed |
| `epw_lsda_metal`, `epw_mob_U` | their pseudopotentials (`Fe.pz.upf`, `Cd_ONCV_PBE_SR.upf`, `O_ONCV_PBE_SR.upf`) are not on QE's pseudopotential server |
| `image_para` (OpenMP variant only) | tests parallelism over images, which needs MPI |
| `doublecell` of Environ | not in the default set of Environ's suite |

## Bugs that the tests found

They are fixed by the patches named in the [README](../README.md#the-patches).

In QE 7.6:

- EPW built without MPI: crash with `epwread = .true.` (an array allocated in
  the MPI branch only) and "error reading file .epmatwp" with the default
  `etf_mem = 1` (wrong record length).
- PIOUD: three arrays used before they are allocated; the program crashed at
  the start in both variants.
- `ph.x`: in the calculation of the effective charges with ultrasoft or PAW
  pseudopotentials, `add_dkmds` reads past the end of an array when the
  system has empty bands. The results do not depend on what is read there,
  but now and then the read hits unmapped memory: `ph_insulator_paw_magn`
  crashed in one of three runs of the MPI variant on GitHub Actions and never
  on the development machine.
- `cp.x` with `electron_dynamics = 'cg'`: at the end of a run the electrons
  are minimized once more, although they are at the minimum already. The line
  search fits a parabola to three energies, which then differ by rounding
  errors only, and when the coefficient of its quadratic term comes out as
  exactly 0, the step is infinite. The energies become NaN, and `cp.x` ends
  with a segmentation fault while it writes the restart file: FoX, the XML
  library, cannot write a NaN. This happened to
  `cp_sio2 - sio2-us-lda-cg.in` with 2 MPI processes in the first run of this
  build on GitHub Actions and in 1 of 82 runs on the development machine. In
  both, the three energies that the run printed give the coefficient 0, and
  the output ends with "Infinity" for the step, NaN and the segmentation
  fault. A run in which the coefficient is set to 0 on purpose stops in the
  same way without the patch and ends normally with it, and with the patch
  none of 120 more runs printed a NaN. The routine is the same in the
  development version of QE (27 December 2026).
- QE built with FoX: the reader of `data-file-schema.xml` stores the `l`
  values of the projectors of a pseudopotential in an array that was never
  allocated, so `ph.x`, `pw.x` in an nscf run and every other program that
  reads the file crashed. With MPI the values were then broadcast to
  processes whose array was not allocated either.
- FORMATs without a comma between two items, in KCW, HP, PIOUD, `pw.x`, GIPAW
  and D3Q: since gfortran 15 the program stops there ("Missing comma between
  descriptors"). Tests of KCW did, and `gipaw.x` in every run.
- With OS-CDFT enabled, CMake stopped in `test-suite`.
- EPW: Unix shell commands (`mkdir -p`, `ls | wc -l`, and `cp`, `rm`, `mkdir`
  in `pp.py`), replaced on Windows.

In the plugins and in Environ:

- D3Q: BLAS's `ZGEMM` is given real numbers where it takes complex ones. The
  phonon linewidths were a few hundred times too large (19 cm-1 instead of
  0.06 cm-1 for the lowest mode of silicon at L) and the thermal conductivity
  180 times too small (0.54 instead of 98 W/(m K)).
- D3Q: the tools look for their options in the whole command line. With the
  program started from a folder like `C:\qe-omp\bin`, `-o` was found in the
  name of the folder: "unknown argument".
- D3Q at the commit that QE 7.6 records, and qe-gipaw at the one it records,
  do not compile with QE 7.6.
- Environ 3.1.1 built without MPI: its Fourier transforms always go through
  the parallel driver, which returns garbage without MPI. The polarization
  does not converge ("Polarization accuracy = 1.5E+06" after 201 iterations)
  and `pw.x --environ` stops.

In the test scripts of this repository:

- The test area had no copy of the folder `EPW/irobjs`, which two tests of
  `epw_super` read (`epw7.in` and `epw8.in`, the Eliashberg equations in the
  IR basis). Both stopped with "Error while opening the ir object file" in
  every run so far, those of v7.6 and v7.6.1 included, and were counted as
  passed: QE's scripts compare what a run has printed, and what the test
  compares (the coupling strength and the estimates of Tc and of the gap made
  from it) is printed before the place where the two runs stopped.
  `4_test.sh` now copies the folder, and a run that stops like this is a
  failed test (see the next section). A scan of every output of both variants
  found no other such test.

  With the file both tests run to the end in both variants. What they print
  about the Eliashberg equations is not compared by QE's test; it was read by
  hand. `epw8.in` (linear mixing) gives the free energies and the gaps on the
  imaginary axis of the reference to 0.002 meV in the OpenMP variant and to
  0.03 meV with 2 MPI processes (gaps of 2 to 27 meV); the largest gap on the
  real axis at 30 K is 29.58 and 29.59 meV against 29.79 meV. In
  `epw7.in` (Broyden mixing, threshold 0.01) the error of the iteration does
  not go down steadily: in the reference run it moves between 0.02 and 5 for
  52 steps and falls under the threshold at step 53. Our first step agrees
  with the reference to three digits, but the step at which the error first
  falls under the threshold differs (24 in the OpenMP variant, 16 with 2 MPI
  processes), and with it the gaps at 17 K (largest gap 27.0 meV in the
  reference, 9.5 and 7.7 meV here).

## How the tests were run

- Machine: AMD Ryzen 5 7535HS (6 cores, 12 threads), 16 GB, Windows 11.
- Toolchain (MSYS2 UCRT64): gfortran 16.2.0, CMake 4.5.1, OpenBLAS 0.3.34,
  FFTW 3.3.11, libxc 7.2.0, HDF5 2.3.0, ScaLAPACK 2.2.3, ELPA 2026.02.002,
  MS-MPI import libraries 10.1.1 with the Microsoft MPI runtime 10.1.12498.
- Sources, builds and test folders were made from nothing by the scripts of
  this repository (`2_get_source.sh`, `3_build.sh`, `4_test.sh`).
- `scripts/4_test.sh`: the OpenMP variant ran its 127 directories 5 at a
  time, in 94 minutes. The MPI variant ran its 128 directories 3 at a time
  with 2 processes each, in two parts of 80 and 63 minutes: the run was
  stopped after 94 directories and the other 34 were run later.
- Run again on their own afterwards: `environ-pw_spin` of the OpenMP variant
  after the change of its input, and its plugin checks after patch `0018`
  (which rebuilt the D3Q tools); `epw_super` of both variants with the folder
  `EPW/irobjs` in the test area; `epw_tdbe`, `epw_trev` and `epw_trev_paw` of
  the MPI variant, which were running when its first part was stopped, from a
  fresh copy of their directories; the nine `cp_*` directories of both
  variants after patch `0019`, which rebuilt `cp.x`. The numbers above are
  those of the last run of each directory.
- The tests are run and compared by QE's own test code (`testcode`). One
  check is added by `scripts/testcode_win.py`: a test fails when its output
  has an error message of QE ("Error in routine") that the reference output
  does not have, or no "JOB DONE" where the reference output has one. QE's
  run scripts return success for such a run, and the test code then compares
  whatever was printed.
- The packages were made from the same build folders and
  `scripts/6_smoke_test.sh` run on each: all DLLs present for the 126
  programs, the input descriptions in `Doc`, `pw.x` scf and nscf, `ph.x`,
  `pw2qmcpack.x`, `pw.x --environ`, the i-PI socket, and for the MPI variant
  a run with ELPA, with no MSYS2 compiler folder on the `PATH`.

## On GitHub Actions

Every change is built and tested again by `.github/workflows/build.yml` on
GitHub's Windows runners (4 CPUs): everything above for the OpenMP variant;
for the MPI variant, 2 processes and without the long EPW directories, to
stay inside the time limit of a job. The summary and every unexpected failure
are shown on the page of the run, and the log of the job has the last lines
that the program of each such test printed.

A package is kept as an artifact only if the smoke test and the tests passed
in that run, and a release publishes these artifacts without building again.
A test whose result is close to its tolerance can pass in one run and fail in
the next (see above); such a run keeps no package for that variant.

To repeat:

```
QE_VARIANT=omp bash scripts/4_test.sh
QE_VARIANT=mpi bash scripts/4_test.sh
```
