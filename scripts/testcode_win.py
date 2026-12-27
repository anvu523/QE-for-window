"""Run QE's own testcode.py with a native Windows Python.

testcode.py starts bash scripts with subprocess(..., shell=True), which is
cmd.exe on Windows. Here such calls go to bash. What is extracted from an
output, the reference data and the tolerances are those of QE's test code.

One check is added. QE's run scripts do not report a program that stops with
an error, and testcode then compares what was printed before the stop; for
some tests that is all it compares. Here a test also fails if its output has
an error message of QE ("Error in routine") and the reference output has
none, or if the reference output ends with "JOB DONE" and the test's does not.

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

import testcode2  # noqa: E402  (QE's, found through the path set above)
from testcode2 import exceptions, util  # noqa: E402

_extract_data = testcode2.Test.extract_data


def how_it_ended(path):
    """The first error message of an output file, and whether it has JOB DONE."""
    with open(path, encoding="utf-8", errors="replace") as f:
        lines = [line.strip() for line in f]
    error = ""
    for i, line in enumerate(lines):
        if "Error in routine" in line:
            error = " ".join(lines[i:i + 2])
            break
    return error, any("JOB DONE" in line for line in lines)


def extract_data(self, input_file, args, verbose=1):
    outputs = _extract_data(self, input_file, args, verbose)
    program = self.test_program
    try:
        reference = program.select_benchmark_file(self.path, input_file, args)
        output = util.testcode_filename(testcode2.FILESTEM["test"], program.test_id, input_file, args)
        ref_error, ref_done = how_it_ended(os.path.join(self.path, reference))
        error, done = how_it_ended(os.path.join(self.path, output))
    except (OSError, exceptions.TestCodeError):
        return outputs  # no file to look at: testcode reports that itself
    if error and not ref_error:
        raise exceptions.AnalysisError("The program stopped with an error, the reference run did not: " + error)
    if ref_done and not done:
        raise exceptions.AnalysisError('The run did not reach "JOB DONE", the reference run did.')
    return outputs


testcode2.Test.extract_data = extract_data
sys.argv = [tc] + sys.argv[2:]
runpy.run_path(tc, run_name="__main__")
