"""Run QE's own testcode.py with a native Windows Python.

testcode.py starts bash scripts with subprocess(..., shell=True), which is
cmd.exe on Windows. Here such calls go to bash; everything else (what is
extracted, reference data, tolerances) is QE's unmodified test code.

usage: testcode_win.py TESTSUITE_DIR [testcode.py arguments]
"""
import os
import runpy
import shutil
import subprocess
import sys

suite = os.path.abspath(sys.argv[1])
bash = shutil.which("bash")
_Popen = subprocess.Popen


class BashPopen(_Popen):
    def __init__(self, args, *a, **kw):
        if kw.pop("shell", False):
            if not isinstance(args, str):
                args = " ".join(args)
            args = [bash, "-c", args.replace("\\", "/")]
        super().__init__(args, *a, **kw)


subprocess.Popen = BashPopen
os.chdir(suite)
tc = os.path.join(suite, "testcode", "bin", "testcode.py")
sys.path.insert(0, os.path.join(suite, "testcode", "lib"))
sys.argv = [tc] + sys.argv[2:]
runpy.run_path(tc, run_name="__main__")
