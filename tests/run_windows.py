#!/usr/bin/env python3
"""Runs every test with the Windows version of Kiln:

  python tests/run_windows.py                  all tests
  python tests/run_windows.py -j 4             4 tests side by side (2 unless you change it)
  python tests/run_windows.py --vibec FILE     with another vibec.exe

These are the tests of tests/run.sh, then the start command kiln.cmd, Windows paths and line
endings, and the mug, which must come out byte for byte as on Linux. Exits 1 if any fails.
Results go in out/tests-windows.

vibec.exe comes from --vibec, else KILN_VIBEC, else ../vibe/bin/vibec.exe, else PATH. Anywhere but
on Windows the programs run through Wine, and what Wine cannot do is reported as SKIP.
"""

import argparse
import hashlib
import os
import shlex
import shutil
import signal
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

HOME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BAD = os.path.join(HOME, "tests", "bad")
WORK = os.path.join(HOME, "out", "tests-windows")
WINDOWS = os.name == "nt"
LIMIT = 300

# the files that the Linux version makes from examples/mug.vibe. They change when the example, the
# library or the pictures change: build the mug on Linux and put the new sums here.
MUG = {
    "mug.glb": "52e117eb42a97ad28dc0e1c4f50e536d61ec6019f51cff88ec373834762f70b0",
    "mug-sheet.png": "7f3709f79c4e4b2a91ad6b77ba5049acd511e2b66cb8f24007d79d7d7d2b2859",
}


def win(path):
    """path as a Windows program wants it. Wine shows the whole Linux disk as drive Z."""
    return path if WINDOWS else "Z:" + path.replace("/", "\\")


def call(argv, cwd=WORK, env=None):
    """Run a Windows program or a .cmd file: its exit code (None when it took too long) and text."""
    script = argv[0].lower().endswith(".cmd")
    if not WINDOWS:
        argv = ["wine"] + (["cmd", "/d", "/c"] if script else []) + argv
    elif script:
        # cmd takes off the outer quotes and leaves the ones around each argument
        argv = 'cmd /d /s /c "' + subprocess.list2cmdline(argv) + '"'
    p = subprocess.Popen(argv, cwd=cwd, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                         stderr=subprocess.STDOUT, start_new_session=not WINDOWS)
    try:
        text = p.communicate(timeout=LIMIT)[0]
        code = p.returncode
    except subprocess.TimeoutExpired:
        if WINDOWS:
            subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True)
        else:
            os.killpg(p.pid, signal.SIGKILL)
        text = p.communicate()[0]
        code = None
    return code, text.decode("utf-8", "replace")


def check(code, text, want_code, want_text):
    """None when a run ended with that code and printed that text, else what is wrong."""
    if code == want_code and want_text in text:
        return None
    tail = "\n".join(text.splitlines()[-8:])
    return "exit %s, wanted %d and %r\n%s" % (code, want_code, want_text, tail)


def sha(path):
    with open(path, "rb") as fh:
        return hashlib.sha256(fh.read()).hexdigest()


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as fh:
        fh.write(text)


def read(path):
    with open(path, "rb") as fh:
        return fh.read()


def join_cases():
    """The joins cases of run.sh: the model they start from, and a name, exit code, text and lines of each."""
    text = read(os.path.join(HOME, "tests", "run.sh")).decode("utf-8")
    model = text.split("<<'END'\n", 1)[1].split("\nEND\n", 1)[0]
    cases = [shlex.split(line)[1:] for line in text.splitlines() if line.startswith("joins ")]
    if not cases:
        raise ValueError("no joins cases in run.sh")
    return [(name, model + "\n" + "".join("  %s\n" % x for x in lines) + "}\n", int(code), want)
            for name, code, want, *lines in cases]


class Tests:
    def __init__(self, vibec):
        self.vibec = win(vibec)
        self.env = dict(os.environ, KILN_VIBEC=self.vibec)
        self.cmd = win(os.path.join(HOME, "kiln.cmd"))

    def kiln(self, *args, cwd=WORK):
        return call([self.cmd] + list(args), cwd, self.env)

    def bad(self, name, code, text, *more):
        """Build tests/bad/NAME.vibe, which must end with that code and print that text."""
        path = win(os.path.join(BAD, name + ".vibe"))
        return check(*self.kiln("build", path, "--out", win(WORK), *more), code, text)

    def join(self, name, source, code, text):
        path = os.path.join(WORK, "join-%s.vibe" % name.replace(" ", "-"))
        write(path, source.encode("utf-8"))
        return check(*self.kiln("build", win(path), "--out", win(WORK)), code, text)

    def program(self, name):
        """Build and run tests/NAME.vibe, a test that says itself whether all is well."""
        exe = win(os.path.join(WORK, name + ".exe"))
        code, text = call([self.vibec, win(os.path.join(HOME, "tests", name + ".vibe")),
                           "-I", win(os.path.join(HOME, "lib")), "-o", exe])
        if code == 0:
            code, text = call([exe, win(WORK)])
        return check(code, text, 0, "")

    def good(self):
        """A good model. Then the same one with Windows line endings, in a folder with a space, named
        from its drive on: the files must be the same."""
        why = self.bad("good", 0, "closed     2 of 2")
        if why:
            return why
        bare = os.path.join(WORK, "bare")
        why = self.bad("good", 0, "closed     2 of 2", "--out", win(bare), "--large", "--no-pictures")
        if why:
            return why
        if read(os.path.join(WORK, "good.glb")) != read(os.path.join(bare, "good.glb")):
            return "--no-pictures changed the GLB"
        if any(path.endswith(".png") for path in os.listdir(bare)):
            return "--no-pictures wrote a picture"
        folder = os.path.join(WORK, "my models")
        model = os.path.join(folder, "good.vibe")
        write(model, read(os.path.join(BAD, "good.vibe")).replace(b"\r\n", b"\n").replace(b"\n", b"\r\n"))
        why = check(*self.kiln("build", win(model), "--out", win(os.path.join(folder, "out")), "--cores", "2"),
                    0, "closed     2 of 2")
        if why:
            return "Windows line endings: " + why
        for name in ("good.glb", "good-sheet.png"):
            if read(os.path.join(WORK, name)) != read(os.path.join(folder, "out", name)):
                return name + " is not the same with Windows line endings"
        return None

    def mug(self):
        out = os.path.join(WORK, "mug")
        why = check(*self.kiln("build", win(os.path.join(HOME, "examples", "mug.vibe")), "--out",
                               win(out), "--time", "240"), 0, "closed     3 of 3 parts")
        if why:
            return why
        wrong = ["%s is not the same as on Linux: sha256 %s" % (name, sha(os.path.join(out, name)))
                 for name in MUG if sha(os.path.join(out, name)) != MUG[name]]
        return "\n".join(wrong) or None

    def start(self):
        """kiln.cmd in a folder with a space: it builds kiln.exe when needed, and only then."""
        home = os.path.join(WORK, "my kiln")
        shutil.copytree(os.path.join(HOME, "lib"), os.path.join(home, "lib"), dirs_exist_ok=True)
        shutil.copyfile(os.path.join(HOME, "kiln.cmd"), os.path.join(home, "kiln.cmd"))
        source = read(os.path.join(HOME, "src", "kiln.vibe"))
        exe = os.path.join(home, "bin", "kiln.exe")
        other = os.path.join(WORK, "another folder")
        os.makedirs(other, exist_ok=True)
        near = "..\\my kiln\\kiln.cmd"
        times = []
        for turn in ("first", "changed", "same"):
            if turn != "same":
                mark = "kiln: %s %d" % (turn, time.time_ns())
                write(os.path.join(home, "src", "kiln.vibe"),
                      source.replace(b"kiln: make 3D models", mark.encode(), 1))
            why = check(*call([near, "help"], other, self.env), 0, mark)
            if why:
                return turn + " start: " + why
            times.append(os.stat(exe).st_mtime_ns)
        if times[0] == times[1] or times[1] != times[2]:
            return "kiln.exe was built at the wrong times: %r" % times
        # one argument with spaces and a sign that cmd would act on, as a person types it in a window
        write(os.path.join(other, "line.cmd"), b'@"..\\my kiln\\kiln.cmd" build "--a b&c d"\r\n')
        why = check(*call([".\\line.cmd"], other, self.env), 2, "missing: --a b&c d.")
        if why:
            return "arguments: " + why
        env = dict(self.env, KILN_VIBEC="C:\\no such folder\\vibec.exe")
        why = check(*call([near, "help"], other, env), 2, "does not name a file")
        if why:
            return "wrong KILN_VIBEC: " + why
        del env["KILN_VIBEC"]
        # Wine takes the folders to add to the Windows PATH from WINEPATH
        path = "PATH" if WINDOWS else "WINEPATH"
        env[path] = os.path.join(os.environ.get("SystemRoot", "C:\\Windows"), "System32") if WINDOWS else ""
        why = check(*call([near, "help"], other, env), 2, "cannot find the Vibe compiler")
        if why:
            return "no compiler: " + why
        env[path] += ";" + self.vibec.rsplit("\\", 1)[0]
        why = check(*call([near, "help"], other, env), 0, "kiln build")
        return "compiler on PATH: " + why if why else None


def main():
    ap = argparse.ArgumentParser(description="Kiln tests on Windows")
    ap.add_argument("--vibec")
    ap.add_argument("-j", type=int, default=2)
    a = ap.parse_args()
    beside = os.path.join(HOME, "..", "vibe", "bin", "vibec.exe")
    vibec = a.vibec or os.environ.get("KILN_VIBEC") or \
        (beside if os.path.isfile(beside) else shutil.which("vibec.exe"))
    if not vibec or not os.path.isfile(vibec) or not vibec.lower().endswith(".exe"):
        sys.exit("run_windows.py: no vibec.exe. Name it with --vibec, or put the vibe folder next to kiln")
    if not WINDOWS and not shutil.which("wine"):
        sys.exit("run_windows.py: away from Windows this needs wine on PATH")
    os.makedirs(WORK, exist_ok=True)
    t = Tests(os.path.abspath(vibec))

    # this one comes first and alone: it builds bin\kiln.exe for the others
    first = ("help", lambda: check(*t.kiln("help"), 0, "kiln build"))
    programs = sorted(f[:-5] for f in os.listdir(os.path.join(HOME, "tests"))
                      if f.startswith("test_") and f.endswith(".vibe"))
    jobs = [
        ("the mug, as on Linux", t.mug),
        ("starting kiln.cmd", t.start),
        ("help in capitals", lambda: check(*t.kiln("HELP"), 0, "kiln build")),
        ("unknown command", lambda: check(*t.kiln("bake"), 2, "no command called")),
        ("missing file", lambda: check(*t.kiln("build", "nowhere.vibe"), 1, "no file called")),
        ("bad option value", lambda: check(*t.kiln("build", "x.vibe", "--time", "soon"), 2, "whole number")),
        ("a good model, and Windows line endings", t.good),
        ("does not compile", lambda: t.bad("typo", 1, "did not compile")),
        ("never ends", lambda: t.bad("forever", 1, "longer than 3 s", "--time", "3")),
        ("eats memory", lambda: t.bad("hungry", 1, "MB", "--memory", "256", "--time", "20")),
        ("no parts", lambda: t.bad("empty", 1, "no parts")),
        ("keeps all", lambda: t.bad("solid", 0, "8664 triangles", "--full")),
        ("no pictures", lambda: t.bad("floating", 0, "s for the file", "--no-pictures")),
        ("crash names line", lambda: t.bad("crash", 1, "crash.vibe:")),
        ("says what joins", lambda: t.bad("good", 0, "nothing: every piece", "--out", win(os.path.join(WORK, "joined")))),
        ("says what floats", lambda: t.bad("floating", 0, "FLOATING: knob, nearest is block, 5.0 mm away")),
        ("zero radius", lambda: t.bad("point", 1, 'part "bead" has no surface')),
        ("collapsed mesh", lambda: t.bad("line", 1, 'part "line" has no surface', "--no-pictures")),
        ("flat box", lambda: t.bad("flat_box", 1, 'part "plate" is flat. Give it a positive thickness')),
        ("flat disc", lambda: t.bad("flat_disc", 1, 'part "disc" is flat. Give it a positive thickness', "--no-pictures")),
        ("open mesh warned", lambda: t.bad("open", 0, "is not closed")),
    ] + [(case[0], lambda case=case: t.join(*case)) for case in join_cases()] + [(name, lambda name=name: t.program(name)) for name in programs]
    skip = {} if WINDOWS else {"eats memory": "Wine does not keep a program to its memory limit"}

    def one(job):
        name, run = job
        if name in skip:
            return "SKIP %s  %s" % (name, skip[name])
        try:
            why = run()
        except Exception as e:  # a broken test must not hide the others
            why = "%s: %s" % (type(e).__name__, e)
        return "PASS " + name if why is None else "FAIL %s\n    %s" % (name, why.replace("\n", "\n    "))

    lines = [one(first)]
    print(lines[0], flush=True)
    with ThreadPoolExecutor(max(1, a.j)) as pool:
        for line in pool.map(one, jobs):
            print(line, flush=True)
            lines.append(line)
    count = [sum(x.startswith(w) for x in lines) for w in ("PASS", "FAIL", "SKIP")]
    print("\n%d passed, %d failed, %d skipped" % tuple(count))
    return 1 if count[1] else 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.exit(main())
