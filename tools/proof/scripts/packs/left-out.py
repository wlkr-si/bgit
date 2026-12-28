import os, shutil, subprocess, sys, tempfile

bins = [os.path.abspath(a) for a in sys.argv[1:]]
T = tempfile.mkdtemp(prefix="left-out-", dir=os.environ.get("PROOF_DIR", "/tmp"))
E = dict(os.environ, GIT_CEILING_DIRECTORIES=T, GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_NOSYSTEM="1", HOME=T,
         GIT_AUTHOR_NAME="a", GIT_AUTHOR_EMAIL="a@b", GIT_COMMITTER_NAME="a", GIT_COMMITTER_EMAIL="a@b")


def run(args, cwd):
    return subprocess.run(args, cwd=cwd, env=E, capture_output=True, timeout=120)


def git(cwd, *a):
    r = run(["git", *a], cwd)
    if r.returncode:
        raise SystemExit("git %s: %s" % (a, r.stderr.decode()))
    return r.stdout.decode()


src = os.path.join(T, "src")
os.mkdir(src)
git(src, "init", "-q", "-b", "main")
assert git(src, "rev-parse", "--show-toplevel").strip() == os.path.realpath(src)
git(src, "config", "gc.auto", "0")
git(src, "config", "maintenance.auto", "false")


def put(path, text):
    p = os.path.join(src, path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, "w").write(text)


def save(name):
    git(src, "add", "-A")
    git(src, "commit", "-qm", name)


for n in ("foo.c", "foo0", "a/b/c/d", "a/b/e", "a.b/x", "a-b", "z/z", "same1", "d/same2"):
    put(n, n + "\n")
put("same1", "shared\n")
put("d/same2", "shared\n")
save("one")
put("foo/inner", "foo became a folder\n")
os.remove(src + "/a-b")
put("a-b/now", "a folder\n")
save("two")
git(src, "checkout", "-qb", "side")
put("a/b/c/d", "side\n")
put("z/y/w", "deep\n")
save("side")
git(src, "checkout", "-q", "main")
shutil.rmtree(src + "/foo")
put("foo", "a file again\n")
put("a/b/e", "main\n")
save("three")
git(src, "merge", "-q", "--no-ff", "-m", "merge", "side")
shutil.rmtree(src + "/a")
put("a", "the folder is a file\n")
save("four")
git(src, "tag", "-a", "-m", "t", "v1", "HEAD~2")
git(src, "branch", "old", "HEAD~3")
ids = [l.split()[0] for l in git(src, "cat-file", "--batch-all-objects", "--batch-check").splitlines()]

wrong = False
refused = {b: set() for b in bins}
for i in ids:
    path = "%s/.git/objects/%s/%s" % (src, i[:2], i[2:])
    os.rename(path, T + "/aside")
    for b in bins:
        shutil.rmtree(T + "/c", ignore_errors=True)
        if run([b, "clone", "-q", "--bare", "file://" + src, T + "/c"], T).returncode:
            refused[b].add(i)
    os.rename(T + "/aside", path)
for b in bins:
    print("%s refused %d of %d clones, each of a repository with one piece gone" % (b.replace(os.path.dirname(os.path.dirname(b)) + "/", ""), len(refused[b]), len(ids)))
print("refused by one and not another:", len(set().union(*refused.values()) - set.intersection(*refused.values())))
for b in bins:
    shutil.rmtree(T + "/c", ignore_errors=True)
    whole = run([b, "clone", "-q", "--bare", "file://" + src, T + "/c"], T).returncode
    print("whole repository cloned: rc", whole)
    if whole or len(refused[b]) != len(ids):
        print("FAIL: a clone of a broken repository went through, or a clone of the whole one did not")
        wrong = True
shutil.rmtree(T)
sys.exit(1 if wrong else 0)
