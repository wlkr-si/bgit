import os, shutil, subprocess, sys, tempfile
BGIT = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.environ["BGIT"]
HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.environ.get("PROOF_DIR", "/dev/shm")
up = os.path.realpath(BASE)
while True:
    if os.path.exists(up + "/.git") or (os.path.exists(up + "/HEAD") and os.path.exists(up + "/objects")):
        sys.exit("a repository is above " + BASE)
    if up == "/": break
    up = os.path.dirname(up)
W = tempfile.mkdtemp(prefix="proof-", dir=BASE)
SO = W + "/fault.so"
subprocess.run(["gcc", "-O1", "-w", "-shared", "-fPIC", "-o", SO, HERE + "/fault.c", "-ldl"], check=True)
ENV = {k: v for k, v in os.environ.items() if not k.startswith("GIT_") and not k.startswith("FAULT_")}
ENV.update(GIT_CEILING_DIRECTORIES=W, GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_NOSYSTEM="1", HOME=W, LC_ALL="C",
    GIT_AUTHOR_NAME="T", GIT_AUTHOR_EMAIL="t@example.invalid", GIT_COMMITTER_NAME="T", GIT_COMMITTER_EMAIL="t@example.invalid",
    GIT_AUTHOR_DATE="1700000000 +0000", GIT_COMMITTER_DATE="1700000000 +0000")

def run(repo, *cmd, inp=None, env=None, ok=True, limit=120):
    e = dict(ENV); e.update(env or {})
    p = subprocess.run(cmd, cwd=repo, input=inp, env=e, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=limit)
    if ok and p.returncode: raise SystemExit("%s: %s\n%s" % (repo, " ".join(cmd), p.stderr.decode("utf8", "replace")))
    return p

def git(repo, *a, **k): return run(repo, "git", *a, **k)
def out(repo, *a): return git(repo, *a).stdout.decode("utf8", "replace").strip()

def fault(at, how="kill", prog="bgit", cmd=None, log=None, arg=None, reads=False):
    e = {"LD_PRELOAD": SO, "FAULT_PROG": prog, "FAULT_AT": str(at), "FAULT_HOW": how}
    if cmd: e["FAULT_CMD"] = cmd
    if log: e["FAULT_LOG"] = log
    if arg: e["FAULT_ARG"] = arg
    if reads: e["FAULT_READS"] = "1"
    return e

def steps(repo, cmd, **k):
    log = W + "/steps"
    if os.path.exists(log): os.unlink(log)
    p = run(repo, *cmd, env=fault(0, log=log, **k), ok=False)
    lines = open(log).read().splitlines() if os.path.exists(log) else []
    return lines, p

def every(repo):
    return set(out(repo, "cat-file", "--batch-all-objects", "--batch-check=%(objectname)").split())

def reach(repo):
    ids = set(x.split()[0] for x in out(repo, "rev-list", "--objects", "--all", "--reflog", "--indexed-objects").splitlines())
    return ids

def missing(repo, ids):
    p = git(repo, "cat-file", "--batch-check=%(objectname)", inp=("\n".join(sorted(ids)) + "\n").encode())
    return [x.split()[0] for x in p.stdout.decode().splitlines() if x.endswith(" missing")]

def sound(repo, ids):
    gone = missing(repo, ids)
    f = git(repo, "fsck", "--full", ok=False)
    bad = [x for x in (f.stderr + f.stdout).decode("utf8", "replace").splitlines() if not x.startswith(("dangling", "Checking", "notice", "unreachable"))]
    return gone, bad

def copy(a, b):
    if os.path.exists(b): shutil.rmtree(b)
    subprocess.run(["cp", "-a", a, b], check=True)
    return b

def put(repo, name, text):
    os.makedirs(os.path.dirname(repo + "/" + name), exist_ok=True)
    with open(repo + "/" + name, "w") as f: f.write(text)

def commit(repo, text, n=3):
    for i in range(n): put(repo, "d%d/f%d" % (i % 2, i), "".join("line %d of %s %d\n" % (j, text if j % 7 == 0 else "same", i) for j in range(40)))
    git(repo, "add", "-A"); git(repo, "commit", "-qm", text)

def messy(name, extras=True):
    r = W + "/" + name
    os.mkdir(r); git(r, "init", "-q", "-b", "main")
    for k, v in (("gc.auto", "0"), ("gc.reflogExpire", "never"), ("gc.reflogExpireUnreachable", "never"), ("maintenance.auto", "false"), ("core.fsyncMethod", "fsync")): git(r, "config", k, v)
    for i in range(4): commit(r, "one%d" % i)
    git(r, "tag", "-am", "t", "v1")
    git(r, "repack", "-dq")
    for i in range(3): commit(r, "two%d" % i)
    git(r, "repack", "-dq")
    git(r, "checkout", "-qb", "side", "HEAD~2")
    for i in range(3): commit(r, "side%d" % i)
    git(r, "repack", "-dq")
    commit(r, "lost"); git(r, "repack", "-dq"); git(r, "reset", "-q", "--hard", "HEAD~1")
    commit(r, "loose-lost"); git(r, "reset", "-q", "--hard", "HEAD~1")
    git(r, "checkout", "-q", "main")
    if extras:
        put(r, "d0/f0", "stashed\n" * 30); git(r, "stash", "-q")
        git(r, "worktree", "add", "-q", r + "-wt", "side")
        put(r + "-wt", "only-index", "only in the index of a linked worktree\n" * 9); git(r + "-wt", "add", "-A")
        put(r + "-wt", "only-index", "changed since\n")
    put(r, "staged", "staged only\n" * 20); git(r, "add", "staged")
    git(r, "hash-object", "-w", "--stdin", inp=b"nothing points here\n" * 10)
    commit(r, "loose")
    return r

def done():
    if not os.environ.get("KEEP"): shutil.rmtree(W, ignore_errors=True)
