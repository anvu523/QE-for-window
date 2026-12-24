Quantum ESPRESSO @VERSION@ for Windows (64-bit), variant: @VARIANT@
Built from the official source with the patches and scripts of
https://github.com/anvu523/QE-for-window

Nothing to install: add the bin folder to the PATH and run the programs.

  OpenMP variant (omp), in PowerShell:
    $env:PATH = "C:\path\to\this\folder\bin;" + $env:PATH
    $env:OMP_NUM_THREADS = 4
    cmd /c "pw.x -in si.scf.in > si.scf.out"

  MPI variant (mpi): install the Microsoft MPI runtime once,
    winget install -e --id Microsoft.msmpi
  then
    $env:OMP_NUM_THREADS = 1
    cmd /c "mpiexec -n 4 pw.x -in si.scf.in > si.scf.out"

Notes
- Give the input file with -in. In Windows PowerShell, ">" writes UTF-16 text,
  which most tools that read QE output cannot handle; "cmd /c" as above writes
  plain text.
- Use at most as many MPI processes (times threads) as the PC has physical
  cores. Microsoft MPI keeps waiting processes busy, so more makes a run
  much slower.
- Without pseudo_dir in the input and without the ESPRESSO_PSEUDO variable,
  pseudopotentials are looked for in %USERPROFILE%\espresso\pseudo.
- bin\pp.py is EPW's script that collects the phonon files; it needs Python 3.

Quantum ESPRESSO is free software under the GNU General Public License; see
LICENSE.txt. If you use it in published work, cite it as described at
https://www.quantum-espresso.org/quote
