#!/usr/bin/env bash
# Make the standalone package: the programs with every MSYS2 DLL they need,
# the descriptions of the input files, and the licence texts.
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

# --- Doc: the descriptions of the input files (INPUT_PW.html, ...), which
#     QE's helpdoc makes from the .def files of the source, and the manuals
#     that come with Environ and the plugins
mkdir "$DIST/Doc"
if command -v tclsh > /dev/null && command -v xsltproc > /dev/null &&
   echo 'package require textutil; package require struct::tree; package require cmdline' | tclsh > /dev/null 2>&1; then
  DOCTMP=$WORK/doc-$QE_VARIANT
  rm -rf "$DOCTMP"; mkdir "$DOCTMP"
  one_def() { # a .def file: its .html and .txt, made in a folder of its own
    local n; n=$(basename "$1" .def)
    mkdir "$DOCTMP/$n" && cd "$DOCTMP/$n" && cp "$1" "$SRC/dev-tools/input_xx.xsl" . &&
      tclsh "$(cygpath -m "$SRC/dev-tools/helpdoc")" -version "$QE_VERSION" "$n.def" > helpdoc.log 2>&1 &&
      cp "$n.html" "$n.txt" "$DIST/Doc/" || echo "ERROR: no description made from $1"
  }
  export -f one_def; export DOCTMP SRC DIST QE_VERSION
  find "$SRC" -path "$SRC/external" -prune -o -name 'INPUT_*.def' -print |
    xargs -P "$JOBS" -I{} bash -c 'one_def "$1"' _ {}
  ndef=$(find "$SRC" -path "$SRC/external" -prune -o -name 'INPUT_*.def' -print | wc -l)
  [ "$(ls "$DIST"/Doc/INPUT_*.html | wc -l)" = "$ndef" ] || { echo "ERROR: not all $ndef descriptions were made" >&2; exit 1; }
else
  echo "note: tclsh, tcllib or xsltproc not installed: no INPUT_*.html in the package"
fi
doc() { # file, its name in the package
  if [ -f "$1" ]; then cp "$1" "$DIST/Doc/$2"; else echo "note: no $1"; fi
}
doc "$SRC/Doc/release-notes"                     release-notes.txt
doc "$ENVIRON_SRC/Doc/INPUT_Environ.html"        INPUT_Environ.html
doc "$ENVIRON_SRC/Doc/INPUT_Environ.txt"         INPUT_Environ.txt
doc "$SRC/external/qe-gipaw/doc/user-manual.pdf" gipaw-user-manual.pdf
doc "$SRC/external/d3q/Doc/d3q-manual.pdf"       d3q-manual.pdf
doc "$SRC/external/d3q/Doc/thermal2-manual.pdf"  d3q-thermal2-manual.pdf

# --- licence texts: QE's, those of the sources that are compiled into the
#     programs, and those of the MSYS2 packages that the DLLs come from
cp "$SRC/License" "$DIST/LICENSE.txt"
mkdir "$DIST/licenses"
lic() { # name file: a licence text, if the source tree has it
  if [ -f "$2" ]; then cp "$2" "$DIST/licenses/$1.txt"; else echo "note: no licence text $2"; fi
}
lic Environ    "$ENVIRON_SRC/License"
lic FoX        "$SRC/external/fox/LICENSE"
lic d3q        "$SRC/external/d3q/License"
lic qe-gipaw   "$SRC/external/qe-gipaw/LICENSE"
lic libmbd     "$SRC/external/mbd/LICENSE"
lic wannier90  "$SRC/external/wannier90/LICENSE"
if [ "$QE_VARIANT" = mpi ]; then
  lic ELPA "$ELPA_SRC/LICENSE"; lic ELPA-lgpl "$ELPA_SRC/COPYING/lgpl.txt"; lic ELPA-gpl "$ELPA_SRC/COPYING/gpl.txt"
fi
for dll in "$DIST"/bin/*.dll; do
  pkg=$(pacman -Qqo "/ucrt64/bin/$(basename "$dll")" 2>/dev/null) || continue
  pkg=${pkg#mingw-w64-ucrt-x86_64-}
  if [ -d "/ucrt64/share/licenses/$pkg" ]; then cp -r "/ucrt64/share/licenses/$pkg" "$DIST/licenses/"; fi
done
sed "s/@VERSION@/$QE_VERSION/g; s/@VARIANT@/$QE_VARIANT/g" "$REPO/docs/PACKAGE_README.txt" > "$DIST/README.txt"
echo "$(ls "$DIST"/bin/*.exe | wc -l) programs, $(ls "$DIST"/bin/*.dll | wc -l) DLLs, $(ls "$DIST"/Doc | wc -l) files in Doc, $(du -sh "$DIST" | cut -f1) in $DIST"
