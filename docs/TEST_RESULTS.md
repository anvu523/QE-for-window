# Test results

Quantum ESPRESSO 7.6, both variants, tested on 24 December 2026 with QE's own
unit tests and test-suite: QE's inputs, QE's reference results
(`benchmark.out.*`) and QE's tolerances, unchanged.

| | OpenMP variant | MPI variant |
|---|---|---|
| Unit tests (`ctest -L unit`) | 33 of 33 | 45 of 45 |
| Test-suite, tests run | 644 in 108 directories | 646 in 109 directories |
| Passed | 614 | 642 |
| Differ from the reference, cause known | 30 | 4 |
| Failed without explanation | 0 | 0 |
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
| TDDFPT | 4 | 13 of 13 | 13 of 13 |
| EPW | 19 | 132 of 160 | 160 of 160 |
| KCW | 4 | 25 of 25 | 25 of 25 |
| QEHeat | 3 | 10 of 10 | 10 of 10 |
| PIOUD | 1 | 2 of 3 | 2 of 3 |
| `pp.x` | 1 | 2 of 2 | 2 of 2 |
| ZG | 1 | 1 of 1 | 1 of 1 |
| image parallelism | 1 | not applicable | 2 of 2 |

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

**Both variants, `pioud_diamond - diamond_pimd.in`.** The temperature of the
last step of a short path-integral molecular dynamics run is 345.967 K
against 345.9651 K, tolerance 0.0008 K. The other two tests of the directory
pass.

**MPI variant with 2 processes, three tests.** With 4 processes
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

**Two tests that pass or fail from one run to the next.** Both passed in the
complete runs counted above and both failed in the first OpenMP run on GitHub
Actions (610 of 642 there: the script also left `pp_acf` out of that run,
because of a pseudopotential named in a comment line of its input; fixed
since).

- `zg_conf - zg.in`: `ZG.x` draws random numbers without a fixed seed. Three
  runs of this input on the same machine gave three different configurations
  (after 519, 1516 and 4062 trials), so the comparison with the reference
  (tolerance 0.0005 and 25 %) passes or fails by chance.
- `tddfpt_eels-al - Al_uspp.tddfpt-eels.in`: the last value of the inverse
  dielectric function was 0.226196 in one run and 0.226244 in another on the
  same machine, and 0.226202 on the GitHub runner, against 0.226097 with a
  tolerance of 0.0001. Why it changes between runs has not been investigated.

## Directories that were not run

| Directory | Reason |
|---|---|
| `tddfpt_hyb` | its inputs give the pseudopotential folder as an absolute path of another machine |
| `ph_multipole` | needs the Python modules numpy, scipy and spglib; it runs when they are installed |
| `epw_lsda_metal`, `epw_mob_U` | their pseudopotentials (`Fe.pz.upf`, `Cd_ONCV_PBE_SR.upf`, `O_ONCV_PBE_SR.upf`) are not on QE's pseudopotential server |
| `image_para` (OpenMP variant only) | tests parallelism over images, which needs MPI |

## Bugs of QE 7.6 that the tests found

They are fixed by patches 0007 to 0010.

- EPW built without MPI: crash with `epwread = .true.` (an array allocated in
  the MPI branch only) and "error reading file .epmatwp" with the default
  `etf_mem = 1` (wrong record length).
- KCW: two format strings without a comma, which gfortran 16 rejects at run
  time ("Missing comma between descriptors").
- PIOUD: three arrays used before they are allocated; the program crashed at
  the start in both variants.
- `ph.x`: in the calculation of the effective charges with ultrasoft or PAW
  pseudopotentials, `add_dkmds` reads past the end of an array when the
  system has empty bands. The results do not depend on what is read there,
  but now and then the read hits unmapped memory: `ph_insulator_paw_magn`
  crashed in one of three runs of the MPI variant on GitHub Actions and never
  on the development machine.
- EPW: Unix shell commands (`mkdir -p`, `ls | wc -l`, and `cp`, `rm`, `mkdir`
  in `pp.py`), replaced on Windows.

## How the tests were run

- Machine: AMD Ryzen 5 7535HS (6 cores, 12 threads), 16 GB, Windows 11.
- Toolchain (MSYS2 UCRT64): gfortran 16.2.0, CMake 4.5.1, OpenBLAS 0.3.34,
  FFTW 3.3.11, libxc 7.2.0, ScaLAPACK 2.2.3, MS-MPI import libraries 10.1.1
  with the Microsoft MPI runtime 10.1.12498.
- `scripts/4_test.sh`: about 70 minutes for each variant (OpenMP: 6
  directories at a time; MPI: 3 directories at a time, 2 processes each).
- The figures above are not from one uninterrupted run. After each fix the
  program was rebuilt and the directories that test it were run again; the
  other directories keep the result of the first complete run of that
  variant.
- The packages were then made from the same build folders and
  `scripts/6_smoke_test.sh` run on each: all DLLs present for the 107
  programs, `pw.x` scf and nscf, `ph.x`, and the i-PI socket, with no MSYS2
  compiler folder on the `PATH`.

## On GitHub Actions

Every change is built and tested again by `.github/workflows/build.yml` on
GitHub's Windows runners (4 CPUs): the whole test-suite for the OpenMP
variant; for the MPI variant, 2 processes and without the long EPW
directories, to stay inside the time limit of a job. The summary and every
unexpected failure are shown on the page of the run.

A package is kept as an artifact only if the smoke test and the tests passed
in that run, and a release publishes these artifacts without building again.
A test whose result is close to its tolerance can pass in one run and fail in
the next (see above); such a run keeps no package for that variant.

To repeat:

```
QE_VARIANT=omp bash scripts/4_test.sh
QE_VARIANT=mpi bash scripts/4_test.sh
```
