#!/usr/bin/env bash
# Everything from an empty MSYS2 to a tested package:
#   bash scripts/build_all.sh                  OpenMP variant
#   QE_VARIANT=mpi bash scripts/build_all.sh   MPI variant
# A finished stage leaves a checkpoint, so a second run resumes; CLEAN=1
# forgets the checkpoints of this variant.
set -e
. "$(dirname "$0")/env.sh"
S=$WORK/.stages; mkdir -p "$S"
[ "${CLEAN:-0}" = 1 ] && rm -f "$S"/*-"$QE_VARIANT"
stage() { # name script
  if [ -f "$S/$1-$QE_VARIANT" ]; then echo ">>> $1: done before"; return; fi
  echo ">>> $1"
  bash "$REPO/scripts/$2"
  date > "$S/$1-$QE_VARIANT"
}
stage setup   1_setup_msys2.sh
stage source  2_get_source.sh
stage build   3_build.sh
[ "${SKIP_TESTS:-0}" = 1 ] || stage test 4_test.sh
stage package 5_package.sh
stage smoke   6_smoke_test.sh
