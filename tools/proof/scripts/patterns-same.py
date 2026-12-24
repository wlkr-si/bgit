#!/usr/bin/env python3
import os, random, shutil, subprocess, sys, tempfile
bgit = os.path.abspath(os.environ["BGIT"])
top = os.path.realpath(tempfile.mkdtemp(prefix="bgit-patterns."))
env = dict(os.environ, GIT_CEILING_DIRECTORIES=top, GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_NOSYSTEM="1",
           GIT_AUTHOR_NAME="a", GIT_AUTHOR_EMAIL="a@example.com", GIT_COMMITTER_NAME="a", GIT_COMMITTER_EMAIL="a@example.com")
def run(*a, cwd):
    return subprocess.run(a, cwd=cwd, env=env, capture_output=True, timeout=120)
bad = 0
for seed in range(int(sys.argv[1]) if len(sys.argv) > 1 else 40):
    r = random.Random(seed)
    repo = os.path.join(top, "r%d" % seed)
    os.mkdir(repo)
    run("git", "init", "-q", cwd=repo)
    names = set()
    while len(names) < 60:
        parts = ["".join(r.choice("ab.c") for _ in range(r.randint(1, 4))).strip(".") or "a" for _ in range(r.randint(1, 4))]
        p = "/".join(parts)
        if not any(p == n or p.startswith(n + "/") or n.startswith(p + "/") for n in names):
            names.add(p)
    for n in names:
        os.makedirs(os.path.dirname(os.path.join(repo, n)), exist_ok=True)
        open(os.path.join(repo, n), "w").write("1\n")
    def pattern():
        return "".join(r.choice(["a", "b", "c", ".", "*", "*", "**", "?", "/", "/", "[ab]", "[!a]", "**/", "/**"]) for _ in range(r.randint(1, 7)))
    open(os.path.join(repo, ".gitattributes"), "w").write("".join("%s -diff\n" % pattern() for _ in range(r.randint(1, 4))))
    run("git", "add", "-A", cwd=repo)
    run("git", "commit", "-qm", "x", cwd=repo)
    for n in names:
        open(os.path.join(repo, n), "w").write("2\n")
    a = run("git", "diff", cwd=repo).stdout
    b = run(bgit, "diff", cwd=repo).stdout
    if a != b:
        bad += 1
        print("FAIL seed %d differs from git: %r" % (seed, open(os.path.join(repo, ".gitattributes")).read()))
    shutil.rmtree(repo)
shutil.rmtree(top)
print("%s %d of the random attribute patterns differ from git" % ("FAIL" if bad else "ok", bad))
sys.exit(1 if bad else 0)
