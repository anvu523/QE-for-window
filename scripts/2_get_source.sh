#!/usr/bin/env bash
# Download the sources, check them, unpack them and apply patches/:
#   Quantum ESPRESSO  official tarball, plus the plugins d3q and qe-gipaw
#   Environ           its git tag
#   ELPA              official tarball (MPI variant only)
# Both variants use the same QE and Environ trees.
set -e
. "$(dirname "$0")/env.sh"
mkdir -p "$WORK"; cd "$WORK"
G=(git -c core.autocrlf=false -c core.eol=lf -c advice.detachedHead=false)

download() { # file url sha256
  [ -f "$1" ] || { curl -fL --retry 3 -o "$1.part" "$2" && mv "$1.part" "$1"; }
  echo "$3 *$1" | sha256sum -c -
}
clone_at() { # directory url commit: like QE's CMake does for its submodules
  "${G[@]}" init -q "$1"
  "${G[@]}" -C "$1" fetch -q --depth 1 "$2" "$3"
  "${G[@]}" -C "$1" checkout -q -b recorded_HEAD FETCH_HEAD
  [ "$("${G[@]}" -C "$1" rev-parse HEAD)" = "$3" ] || { echo "ERROR: $1 is not at $3" >&2; exit 1; }
}
apply_patches() { # directory with the patches; run inside the tree
  local p
  for p in "$1"/*.patch; do
    echo "applying ${p#"$REPO"/}"
    patch -p1 --binary --forward --no-backup-if-mismatch < "$p"
  done
}
# A finished tree holds the checksum of the patches it was made with.
ready() { # tree, directory with its patches
  [ -d "$1" ] || return 1
  if [ "$(cat "$1/.patched" 2>/dev/null)" != "$(patch_stamp "$2")" ]; then
    echo "ERROR: $1 was not made with the patches in ${2#"$REPO"/} of this repository;" >&2
    echo "       move it away (and the build folders made from it), then run this again." >&2
    exit 1
  fi
  echo "source ready: $1"
}
rm -rf "$WORK/.unpack"

# --- Quantum ESPRESSO
if ! ready "$SRC" "$REPO/patches"; then
  TAR=q-e-qe-$QE_VERSION.tar.gz
  download "$TAR" "$QE_URL" "$QE_SHA256"
  mkdir "$WORK/.unpack"
  tar xzf "$TAR" -C "$WORK/.unpack"
  cd "$WORK/.unpack/q-e-qe-$QE_VERSION"
  while read -r name commit url; do
    [ -n "$name" ] || continue
    echo "fetching external/$name at $commit"
    clone_at "external/$name" "$url" "$commit"
  done <<< "$QE_PLUGIN_SOURCES"
  apply_patches "$REPO/patches"
  patch_stamp "$REPO/patches" > .patched
  cd "$WORK"; mv ".unpack/q-e-qe-$QE_VERSION" "$SRC"; rmdir .unpack
  echo "source ready: $SRC"
fi

# --- Environ
if ! ready "$ENVIRON_SRC" "$REPO/patches/environ"; then
  echo "fetching Environ $ENVIRON_VERSION at $ENVIRON_COMMIT"
  mkdir "$WORK/.unpack"
  clone_at "$WORK/.unpack/environ" "$ENVIRON_URL" "$ENVIRON_COMMIT"
  cd "$WORK/.unpack/environ"
  apply_patches "$REPO/patches/environ"
  patch_stamp "$REPO/patches/environ" > .patched
  cd "$WORK"; mv .unpack/environ "$ENVIRON_SRC"; rmdir .unpack
  echo "source ready: $ENVIRON_SRC"
fi

# --- ELPA
if [ "$QE_VARIANT" = mpi ] && ! ready "$ELPA_SRC" "$REPO/patches/elpa"; then
  TAR=elpa-$ELPA_VERSION.tar.gz
  download "$TAR" "$ELPA_URL" "$ELPA_SHA256"
  mkdir "$WORK/.unpack"
  tar xzf "$TAR" -C "$WORK/.unpack"     # tar keeps the time stamps, which the
  cd "$WORK/.unpack/elpa-$ELPA_VERSION" # generated autotools files depend on
  apply_patches "$REPO/patches/elpa"
  patch_stamp "$REPO/patches/elpa" > .patched
  cd "$WORK"; mv ".unpack/elpa-$ELPA_VERSION" "$ELPA_SRC"; rmdir .unpack
  echo "source ready: $ELPA_SRC"
fi
