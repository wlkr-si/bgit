import sys, os, shlex
from lib import *
from concurrent.futures import ThreadPoolExecutor
r = messy("m", extras=False)
INNER = {"bgit gc": BGIT + " gc --all", "git repack": "git repack -Adq"}
OPS = [["log", "--stat"], ["log", "--oneline", "--all"], ["log", "--", "d0/f0"], ["show", "HEAD~3"], ["diff", "HEAD~5"], ["status"], ["blame", "HEAD", "--", "d0/f0"], ["branch", "-v"], ["diff", "--cached"], ["log", "-S", "two1"], ["show", "HEAD~6:d1/f1"]]
put(r, "d0/f0", "changed\n"); put(r, "d1/f1", "changed\n"); git(r, "add", "d1/f1")
for name, cmd in INNER.items():
    for tool in ("bgit", "git"):
        prog = BGIT if tool == "bgit" else "git"
        for op in OPS:
            c = copy(r, W + "/count"); log = W + "/steps-r"
            if os.path.exists(log): os.unlink(log)
            git(c, "status")
            want = run(c, prog, *op, env=fault(0, log=log, prog=tool, reads=True), ok=False)
            n = len(open(log).read().splitlines()) if os.path.exists(log) else 0
            def one(k):
                c = copy(r, W + "/r-%s-%s-%d" % (tool, "gc" if "gc" in name else "rp", k))
                git(c, "status")
                p = run(c, prog, *op, env=fault(k, "run", cmd="cd %s && %s >/dev/null 2>&1" % (shlex.quote(c), cmd), prog=tool, reads=True), ok=False)
                shutil.rmtree(c)
                return k, p.returncode, p.stdout == want.stdout, p.stderr.decode()[:120].replace(c, "")
            with ThreadPoolExecutor(8) as ex: got = list(ex.map(one, range(1, n + 1)))
            if not got: print("FAIL %s %s makes no steps" % (tool, " ".join(op)))
            lie = [g for g in got if g[1] == want.returncode and not g[2]]
            no = [g for g in got if g[1] != want.returncode]
            if tool == "bgit" and (lie or no): print("FAIL", name, " ".join(op))
            if lie or no: print("%-10s inside %-4s %-22s of %3d: wrong and rc %d %d %s; refused %d %s" % (name, tool, " ".join(op), len(got), want.returncode, len(lie), lie[:2], len(no), no[:1]), flush=True)
            else: print("%-10s inside %-4s %-22s of %3d: same" % (name, tool, " ".join(op), len(got)), flush=True)
done()
