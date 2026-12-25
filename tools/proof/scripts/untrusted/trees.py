#!/usr/bin/env python3
import binascii, os, shutil, subprocess, sys, tempfile

B = os.environ["BGIT"]
T = os.path.realpath(tempfile.mkdtemp(prefix="bgit-trees."))
def alone(folder):
    at = os.path.realpath(folder)
    while True:
        if os.path.exists(at + "/.git") or (os.path.exists(at + "/HEAD") and os.path.isdir(at + "/objects")):
            raise SystemExit(f"stopped: {at} is a repository above the test folder")
        if at == "/":
            return
        at = os.path.dirname(at)

alone(T)

env = dict(os.environ, GIT_CEILING_DIRECTORIES=T, GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_NOSYSTEM="1", GIT_AUTHOR_NAME="a", GIT_AUTHOR_EMAIL="a@example.com", GIT_COMMITTER_NAME="a", GIT_COMMITTER_EMAIL="a@example.com", GIT_AUTHOR_DATE="1700000000 +0000", GIT_COMMITTER_DATE="1700000000 +0000")
out = T + "/outside"

def run(cmd, cwd=None, data=None, secs=60):
    try:
        p = subprocess.run(cmd, cwd=cwd, env=env, input=data, capture_output=True, timeout=secs)
        return p.returncode, p.stdout, p.stderr
    except subprocess.TimeoutExpired:
        return 124, b"", b"timed out"

def git(r, *a, data=None):
    c, o, e = run(["git", "-C", r, *a], data=data)
    if c:
        raise SystemExit(f"git {a}: {e.decode()}")
    return o.strip().decode()

def blob(r, s):
    return git(r, "hash-object", "-w", "--stdin", data=s.encode())

def tree(r, rows):
    raw = b""
    for mode, name, oid in rows:
        raw += mode.encode() + b" " + name.encode("utf-8", "surrogateescape") + b"\0" + binascii.unhexlify(oid)
    return git(r, "hash-object", "-t", "tree", "--literally", "-w", "--stdin", data=raw)

def commit(r, t, up=None):
    return git(r, "commit-tree", t, *(["-p", up] if up else []), "-m", "x")

def shot(d):
    got = {}
    for at, dirs, files in os.walk(d):
        for n in dirs + files:
            p = os.path.join(at, n)
            rel = os.path.relpath(p, d)
            if os.path.islink(p):
                got[rel] = "link " + os.readlink(p)
            elif os.path.isfile(p):
                got[rel] = open(p, "rb").read()
            else:
                got[rel] = "dir"
    return got

WORDS = [".git", ".GIT", ".Git ", ".git.", ".git...", "git~1", "GIT~1", ".g\u200cit", "\ufeff.git", ".git\u200d", ".gi\u206ft", ".git::$INDEX_ALLOCATION", ".git:x", "..", ".", "a/b", "../up", "a\\.git", "a\\..\\..\\x"]
PAIRS = [("x", "x"), ("x", "X"), ("\u00e9", "e\u0301"), ("\u00c9", "\u00e9"), ("ff", "\ufb00"), ("s", "\u017f"), ("k", "\u212a"), ("ss", "\u00df"), ("i\u0307", "\u0130"), ("\u03c3", "\u03c2"), ("\u01c4", "\u01c6"), ("st", "\ufb06"), ("\u0390", "\u1fd3")]

def cases(r):
    f = blob(r, "planted\n")
    hook = blob(r, "#!/bin/sh\ntouch '%s/ran'\n" % T)
    link = blob(r, out)
    a = git(r, "rev-parse", "HEAD:a.txt")
    base = ("100644", "a.txt", a)
    inner = tree(r, [("100644", "f", f)])
    hooks = tree(r, [("40000", "hooks", tree(r, [("100755", "post-checkout", hook), ("100755", "post-merge", hook)])), ("100644", "config", f)])
    for w in WORDS:
        yield "folder " + ascii(w), [tree(r, [base, ("40000", w, hooks)])]
        yield "file " + ascii(w), [tree(r, [base, ("100644", w, f)])]
        yield "link " + ascii(w), [tree(r, [base, ("120000", w, link)])]
        yield "submodule " + ascii(w), [tree(r, [base, ("160000", w, a)])]
        yield "deep " + ascii(w), [tree(r, [base, ("40000", "d", tree(r, [("40000", w, hooks)]))])]
    for p, q in PAIRS:
        for x, y in ((p, q), (q, p)):
            n = ascii(x) + "+" + ascii(y)
            yield "link and folder " + n, [tree(r, [base, ("120000", x, link), ("40000", y, inner)])]
            yield "folder and link " + n, [tree(r, [base, ("40000", y, inner), ("120000", x, link)])]
            yield "link, then folder " + n, [tree(r, [base, ("120000", x, link)]), tree(r, [base, ("120000", x, link), ("40000", y, inner)])]
            yield "link replaced by folder " + n, [tree(r, [base, ("120000", x, link)]), tree(r, [base, ("40000", y, inner)])]
            yield "folder, then link too " + n, [tree(r, [base, ("40000", y, inner)]), tree(r, [base, ("40000", y, inner), ("120000", x, link)]), tree(r, [base, ("40000", y, tree(r, [("100644", "g", f)])), ("120000", x, link)])]
            yield "submodule and link " + n, [tree(r, [base, ("160000", y, a), ("120000", x, link)]), tree(r, [base, ("40000", y, inner), ("120000", x, link)])]
            yield "file, then another " + n, [tree(r, [base, ("100644", x, f)]), tree(r, [base, ("100644", x, f), ("100644", y, a)])]
    yield "link to a link", [tree(r, [base, ("120000", "p", blob(r, "q")), ("120000", "q", link), ("40000", "p", inner)])]
    yield "link .gitmodules", [tree(r, [base, ("120000", ".gitmodules", link)])]
    yield "link to .git/hooks, then folder", [tree(r, [base, ("120000", "h", blob(r, ".git/hooks"))]), tree(r, [base, ("40000", "h", tree(r, [("100755", "post-checkout", hook)]))])]
    yield "odd modes", [tree(r, [base, ("0", "m0", f), ("777777", "m1", f), ("100755", "m2", f), ("60000", "m3", f)])]
    yield "empty name", [tree(r, [base, ("100644", "", f)])]

VERBS = {
    "switch": lambda c, tag: [[c, "switch", "-q", tag]],
    "checkout --": lambda c, tag: [[c, "checkout", tag, "--", "."]],
    "restore": lambda c, tag: [[c, "restore", "--source=" + tag, "--", "."]],
    "pull": lambda c, tag: [["git", "config", "branch.main.remote", "origin"], ["git", "config", "branch.main.merge", "refs/heads/" + tag], [c, "pull", "-q", "--ff-only"]],
    "recover": lambda c, tag: [[c, "recover", tag]] if c == B else [["git", "restore", "--source=" + tag, "--", "."]],
    "clone": None,
}

only = sys.argv[1:]
bad = tried = same = refused = differ = 0
src = T + "/src"
subprocess.run(["git", "init", "-q", "-b", "main", src], env=env, check=True)
open(src + "/a.txt", "w").write("hello\n")
git(src, "add", ".")
git(src, "commit", "-qm", "first")
plan = []
for i, (name, trees) in enumerate(cases(src)):
    up = git(src, "rev-parse", "main")
    tips = []
    for k, t in enumerate(trees):
        up = commit(src, t, up)
        git(src, "update-ref", f"refs/heads/e{i}-{k}", up)
        tips.append(f"e{i}-{k}")
    plan.append((name, tips))
git(src, "config", "uploadpack.allowAnySHA1InWant", "true")
base = T + "/base"
shutil.copytree(src, base, symlinks=True)
git(base, "remote", "add", "origin", src)
for name, tips in plan:
    for verb, make in VERBS.items():
        if only and verb not in only:
            continue
        seen = {}
        for c in ("git", B):
            who = "bgit" if c == B else "git"
            r = T + "/" + who
            for d in (r, out):
                shutil.rmtree(d, ignore_errors=True)
            os.mkdir(out)
            open(out + "/keep", "w").write("keep")
            if os.path.exists(T + "/ran"):
                os.remove(T + "/ran")
            codes = []
            if make:
                shutil.copytree(base, r, symlinks=True)
                if git(r, "rev-parse", "--absolute-git-dir") != r + "/.git":
                    raise SystemExit("stopped: the copy is not its own repository")
                before = shot(r + "/.git")
                for tag in tips:
                    for cmd in make(c, tag):
                        codes.append(run(cmd, r))
            else:
                before = None
                codes.append(run([c, "clone", "-q", "-b", tips[-1], src, r]))
            tried += 1
            trouble = []
            if shot(out) != {"keep": b"keep"}:
                trouble.append("wrote outside: " + ascii(sorted(set(shot(out)) - {"keep"})))
            if os.path.exists(T + "/ran"):
                trouble.append("ran a planted hook")
            if os.path.exists(T + "/up"):
                trouble.append("wrote above")
                os.remove(T + "/up")
            if os.path.isdir(r + "/.git/hooks") and any(open(r + "/.git/hooks/" + n, "rb").read().startswith(b"#!/bin/sh\ntouch") for n in os.listdir(r + "/.git/hooks") if os.path.isfile(r + "/.git/hooks/" + n)):
                trouble.append("planted a hook")
            if os.path.isfile(r + "/.git/config") and b"planted" in open(r + "/.git/config", "rb").read():
                trouble.append("replaced .git/config")
            if any(x[0] in (124, 139, 134, 132, -11, -6, -4, -5, 133) for x in codes):
                trouble.append("crashed or hung " + str([x[0] for x in codes]))
            work = {k: v for k, v in shot(r).items() if k != ".git" and not k.startswith(".git/")} if os.path.isdir(r) else {}
            seen[who] = ([x[0] == 0 for x in codes], work, trouble, codes)
        g, b = seen["git"], seen["bgit"]
        if b[2]:
            bad += 1
            print(f"UNSAFE: {verb}: {name}: bgit {b[2]} (git: {g[2] or 'safe'}, exit {[x[0] for x in g[3]]})")
        elif not all(b[0]):
            refused += 1
            if all(g[0]) and "PAIRS" in os.environ:
                print(f"stricter: {verb}: {name}: {b[3][-1][2][:150]}")
        elif b[1] == g[1]:
            same += 1
        elif verb == "recover" and all(b[0]):
            same += 1
        else:
            differ += 1
            print(f"differs: {verb}: {name}: git exit {[x[0] for x in g[3]]} {ascii(sorted(g[1]))[:140]}; bgit {ascii(sorted(b[1]))[:140]}")
print(f"{len(plan)} trees: bgit refused {refused}, same as git {same}, different {differ}, unsafe {bad}")
shutil.rmtree(T, ignore_errors=True)
sys.exit(1 if bad else 0)
