#!/usr/bin/env bash
# Download the official QE tarball, check it, unpack it and apply patches/.
# Both variants use the same source tree.
set -e
. "$(dirname "$0")/env.sh"
mkdir -p "$WORK"; cd "$WORK"
if [ -f "$SRC/.patched" ]; then echo "source ready: $SRC"; exit 0; fi
if [ -d "$SRC" ]; then
  echo "ERROR: $SRC exists but is not a tree made by this script; move it away." >&2
  exit 1
fi
TAR=q-e-qe-$QE_VERSION.tar.gz
[ -f "$TAR" ] || { curl -fL --retry 3 -o "$TAR.part" "$QE_URL" && mv "$TAR.part" "$TAR"; }
echo "$QE_SHA256 *$TAR" | sha256sum -c -
rm -rf "$WORK/.unpack"; mkdir "$WORK/.unpack"
tar xzf "$TAR" -C "$WORK/.unpack"
cd "$WORK/.unpack/q-e-qe-$QE_VERSION"
for p in "$REPO"/patches/*.patch; do
  echo "applying $(basename "$p")"
  patch -p1 --binary --forward --no-backup-if-mismatch < "$p"
done
date > .patched
cd "$WORK"; mv ".unpack/q-e-qe-$QE_VERSION" "$SRC"; rmdir .unpack
echo "source ready: $SRC"
