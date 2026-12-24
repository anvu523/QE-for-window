#!/usr/bin/env bash
# Copy the programs and every MSYS2 DLL they need into one folder.
set -e
. "$(dirname "$0")/env.sh"
rm -rf "$DIST"; mkdir -p "$DIST/bin"
cp "$BLD"/bin/*.exe "$DIST/bin/"
cp "$SRC/EPW/bin/pp.py" "$DIST/bin/"
# DLLs of DLLs too: repeat until nothing new turns up
while :; do
  new=0
  for dll in $(objdump -p "$DIST"/bin/*.exe "$DIST"/bin/*.dll 2>/dev/null |
               awk '/DLL Name:/{print $3}' | sort -u); do
    if [ -f "/ucrt64/bin/$dll" ] && [ ! -f "$DIST/bin/$dll" ]; then
      cp "/ucrt64/bin/$dll" "$DIST/bin/"; new=1
    fi
  done
  [ $new = 1 ] || break
done
strip --strip-unneeded "$DIST"/bin/*.exe
cp "$SRC/License" "$DIST/LICENSE.txt"
sed "s/@VERSION@/$QE_VERSION/g; s/@VARIANT@/$QE_VARIANT/g" "$REPO/docs/PACKAGE_README.txt" > "$DIST/README.txt"
echo "$(ls "$DIST"/bin/*.exe | wc -l) programs, $(ls "$DIST"/bin/*.dll | wc -l) DLLs, $(du -sh "$DIST" | cut -f1) in $DIST"
