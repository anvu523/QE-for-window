#!/bin/bash
# Runs pw.x with Environ for Environ's test-suite: what its tests/run-pw.sh
# does, with the programs and the mpirun that 4_test.sh sets up.
if [ -n "$QE_USE_MPI" ]; then PARA_PREFIX="mpirun -np $QE_USE_MPI"; else PARA_PREFIX=; fi
$PARA_PREFIX "$ESPRESSO_BUILD/bin/pw.x" --environ "$@"
if [ -f environ.debug ]; then
  cat environ.debug
  rm environ.debug
fi
rm -f input_tmp.in environ.in
