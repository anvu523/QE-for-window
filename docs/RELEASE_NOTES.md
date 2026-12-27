Quantum ESPRESSO 7.6 built as native 64-bit Windows programs from the official
source plus the patches in this repository.

- `QE-7.6-win64.zip`: OpenMP. Needs nothing else.
- `QE-7.6-win64-mpi.zip`: MPI + OpenMP with ScaLAPACK and ELPA. Needs the
  Microsoft MPI runtime (`winget install -e --id Microsoft.msmpi`).

Unzip, put the `bin` folder on the `PATH`, and run for example
`pw.x -in si.scf.in`. See `README.txt` in the package.

In both packages: the 126 programs of QE with OS-CDFT, the plugins GIPAW, D3Q
and pw2qmcpack, Environ 3.1.1 (`pw.x --environ`), HDF5 output, and a `Doc`
folder with the description of the input of every program.

New since v7.6.1:

- Runs with more than one OpenMP thread are no longer slower than with one
  thread (they were, many times, in the packages up to v7.6.1). Without
  `OMP_NUM_THREADS` the OpenMP package now uses one thread for each physical
  core.
- The plugins, Environ, ELPA, HDF5, OS-CDFT and the `Doc` folder.
- `cp.x` with `electron_dynamics = 'cg'`: a bug of QE 7.6 in the line search
  is fixed. In rare runs the last minimization of a run took an infinite step
  and ended in NaN.
- Wavefunctions and charge density are now HDF5 files (`.hdf5`). The `.dat`
  files written by the packages v7.6 and v7.6.1 are not read: run the scf
  calculation again.

Both packages passed the unit tests and the test-suite of QE, the test-suite
of Environ and checks of the plugins; the known differences from the reference
results are listed in `tests/known_deviations.txt`.
