Quantum ESPRESSO 7.6 built as native 64-bit Windows programs from the official
source plus the patches in this repository.

- `QE-7.6-win64.zip`: OpenMP. Needs nothing else.
- `QE-7.6-win64-mpi.zip`: MPI + OpenMP with ScaLAPACK. Needs the Microsoft MPI
  runtime (`winget install -e --id Microsoft.msmpi`).

Unzip, put the `bin` folder on the `PATH`, and run for example
`pw.x -in si.scf.in`. See `README.txt` in the package.

Both packages passed QE's unit tests and test-suite; the known differences
from QE's reference results are listed in `tests/known_deviations.txt`.
