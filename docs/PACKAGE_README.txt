Quantum ESPRESSO @VERSION@ for Windows (64-bit), variant: @VARIANT@
Built from the official source with the patches and scripts of
https://github.com/anvu523/QE-for-window

Nothing to install: add the bin folder to the PATH and run the programs.

  OpenMP variant (omp), in PowerShell:
    $env:PATH = "C:\path\to\this\folder\bin;" + $env:PATH
    cmd /c "pw.x -in si.scf.in > si.scf.out"

  MPI variant (mpi): install the Microsoft MPI runtime once,
    winget install -e --id Microsoft.msmpi
  then
    cmd /c "mpiexec -n 4 pw.x -in si.scf.in > si.scf.out"

In the package
  bin       126 programs: Quantum ESPRESSO with OS-CDFT; the plugins GIPAW
            (gipaw.x), D3Q (d3q.x, d3_*.x) and pw2qmcpack.x; Environ
            ("pw.x --environ", with its input in the file environ.in).
            The MPI variant has ScaLAPACK and ELPA.
  Doc       the description of the input of every program (INPUT_PW.html,
            INPUT_PH.html, ..., INPUT_Environ.html), QE's release notes, and
            the manuals of GIPAW and D3Q
  licenses  the licences of the libraries and plugins inside the programs

Notes
- Give the input file with -in. In Windows PowerShell, ">" writes UTF-16 text,
  which most tools that read QE output cannot handle; "cmd /c" as above writes
  plain text.
- Threads. If the variable OMP_NUM_THREADS is not set, the OpenMP variant
  uses one thread for each physical core of the PC, and the MPI variant one
  thread for each process. Set OMP_NUM_THREADS to choose another number, for
  example  $env:OMP_NUM_THREADS = 4. Threads speed up large systems (some tens
  of atoms and more); small ones run as fast with one thread.
- Use at most as many MPI processes (times threads) as the PC has physical
  cores. Microsoft MPI keeps waiting processes busy, so more makes a run
  much slower.
- Wavefunctions and charge density are stored as HDF5 files (.hdf5). The
  files of a QE built without HDF5 (.dat; the packages v7.6 and v7.6.1 of
  this repository were) are not read: run the scf calculation again.
- Without pseudo_dir in the input and without the ESPRESSO_PSEUDO variable,
  pseudopotentials are looked for in %USERPROFILE%\espresso\pseudo.
- bin\pp.py is EPW's script that collects the phonon files; it needs Python 3.
- There is no GPU version: QE's GPU code needs NVIDIA's Fortran compiler,
  which exists for Linux only.

Quantum ESPRESSO is free software under the GNU General Public License; see
LICENSE.txt. If you use it in published work, cite it as described at
https://www.quantum-espresso.org/quote, and cite Environ, GIPAW, D3Q, ELPA or
QMCPACK as their manuals ask when you use them.
