import sys, os, shlex
from lib import *
from concurrent.futures import ThreadPoolExecutor
r = messy("m", extras=False)
git(r, "repack", "-adq")
o = W + "/other"; subprocess.run(["cp", "-a", r, o], check=True)
for i in range(40): commit(o, "news%d" % i)
with open(W + "/ssh", "w") as f: f.write('#!/bin/sh\nfor a; do l=$a; done\nunset LD_PRELOAD\nexec sh -c "$l"\n')
os.chmod(W + "/ssh", 0o755); ENV["GIT_SSH_COMMAND"] = W + "/ssh"; ENV["GIT_SSH_VARIANT"] = "ssh"
git(r, "remote", "add", "origin", "ssh://nowhere" + o); git(r, "fetch", "-q", "origin"); git(r, "branch", "-q", "-u", "origin/main")
for i in range(40): commit(o, "later%d" % i)
os.mkdir(r + "/many")
for i in range(150): put(r, "many/f%d" % i, "many %d\n" % i * 5)
os.mkdir(r + "/sub")
git(r, "repack", "-adq")
OPS = {"add 150 files": ["add", "many"], "commit -a 150": ["commit", "-qam", "x"], "fetch": ["fetch", "origin"], "pull": ["pull", "--ff-only", "origin", "main"]}
CMDS = {"repack-ad": "git repack -adq", "gc-cruft": "git gc -q --force", "prune-now": "git gc -q --force --prune=now"}
only = os.environ.get("ONLY")
for op, args in OPS.items():
    if only and only not in op: continue
    base = copy(r, W + "/base")
    if op.startswith("commit"):
        git(base, "rm", "-rqf", "--ignore-unmatch", "many")
        for i in range(150): put(base, "wide/d%d/f" % i, "first %d\n" % i)
        git(base, "add", "wide"); git(base, "commit", "-qm", "wide")
        for i in range(150): put(base, "wide/d%d/f" % i, "second %d\n" % i)
    if op == "pull": git(base, "reset", "-q", "--hard", "origin/main")
    git(base, "-c", "gc.auto=0", "repack", "-adq")
    for tool in ("bgit", "git"):
        prog = BGIT if tool == "bgit" else "git"
        c = copy(base, W + "/count")
        log = W + "/steps-w"
        if os.path.exists(log): os.unlink(log)
        run(c, prog, *args, env=fault(0, log=log, prog=tool, arg=args[0]), ok=False)
        if not os.path.exists(log) or not open(log).read(): print("FAIL" if tool == "bgit" else "    ", op, tool, "makes no steps of its own"); continue
        n = max([int(l.split()[0]) for l in open(log)] or [0]); names = {l.split()[0]: l for l in open(log)}
        if tool == "bgit": print("   the end of", op, "|", " ; ".join(l.strip().replace(W + "/count", "")[:110] for l in open(log).read().splitlines()[-26:]))
        for name, cmd in CMDS.items():
            def one(k):
                c = copy(base, W + "/w-%s-%s-%d" % (tool, name, k))
                p = run(c, prog, *args, env=fault(k, "run", cmd="cd %s && %s >/dev/null 2>&1" % (shlex.quote(c), cmd), prog=tool, arg=args[0]), ok=False)
                q = git(c, "rev-list", "--objects", "--all", "--indexed-objects", ok=False)
                f = git(c, "fsck", "--full", "--no-reflogs", ok=False)
                said = (q.stderr + f.stderr + f.stdout).decode().splitlines()
                said = [x for x in said if not x.startswith(("dangling", "notice"))]
                shutil.rmtree(c)
                return k, p.returncode, q.returncode or f.returncode, said
            with ThreadPoolExecutor(8) as ex: got = list(ex.map(one, sorted(set(range(1, n + 1, max(1, n // 40))) | set(range(max(1, n - 60), n + 1)))))
            broken = [(k, rc, said[:2]) for k, rc, b, said in got if b]
            silent = [x for x in broken if x[1] == 0]
            if tool == "bgit" and silent and name != "prune-now": print("FAIL", op, "with", name, "said it worked and the repository is broken after", len(silent), "steps")
            if os.environ.get("ALL"): print("      steps broken:", [x[0] for x in broken], "refused:", [(k, rc) for k, rc, b, s in got if rc])
            print("%-16s %-4s with %-12s %3d steps: broken after %d, and it had said it worked in %d %s" % (op, tool, name, len(got), len(broken), len(silent), "" if not broken else "at " + names[str(broken[0][0])].strip().replace(W, "")[-70:] + " " + str(broken[0])[:170]), flush=True)
done()
