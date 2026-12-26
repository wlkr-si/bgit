#!/usr/bin/env python3
import glob, os, random, resource, shutil, signal, subprocess, sys, tempfile, zlib

bgit = os.path.abspath(os.environ["BGIT"])
seeds = int(sys.argv[1]) if len(sys.argv) > 1 else 1500
top = os.path.realpath(tempfile.mkdtemp(prefix="bgit-files."))
env = dict(os.environ, GIT_CEILING_DIRECTORIES=top, GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_NOSYSTEM="1",
           GIT_AUTHOR_NAME="a", GIT_AUTHOR_EMAIL="a@example.com", GIT_COMMITTER_NAME="a", GIT_COMMITTER_EMAIL="a@example.com")
base = os.path.join(top, "base")

def git(*a, cwd=base):
    subprocess.run(("git",) + a, cwd=cwd, env=env, check=True, capture_output=True)

def put(rel, text):
    p = os.path.join(base, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, "w").write(text)

os.mkdir(base)
git("init", "-q", "-b", "main")
for i in range(30):
    put("d%d/f%d.c" % (i % 3, i % 7), "int f%d() {\n  return %d;\n}\n" % (i, i) * 5)
    put(".gitattributes", "*.c diff=cpp\n")
    put(".gitignore", "*.o\nbuild/\n")
    put(".mailmap", "A <a@example.com> <b@example.com>\n")
    git("add", "-A")
    git("commit", "-qm", "c%d" % i, "--allow-empty")
    if i % 9 == 0:
        git("tag", "-a", "-m", "t", "v%d" % i)
    if i == 12:
        git("branch", "side", "HEAD~3")
git("gc", "-q")
git("commit-graph", "write", "--reachable", "--changed-paths")
git("pack-refs", "--all")
git("config", "core.abbrev", "10")
for i in range(5):
    put("d0/f0.c", "changed %d\n" % i)
    git("commit", "-qam", "loose%d" % i)
put("d1/f1.c", "dirty\n")
put("new.txt", "new\n")

targets = [".git/index", ".git/objects/pack/*.idx", ".git/objects/pack/*.rev", ".git/objects/pack/*.pack",
           ".git/objects/info/commit-graph", ".git/packed-refs", ".git/config", ".git/HEAD", ".git/refs/heads/main",
           ".git/objects/??/*", ".gitattributes", ".gitignore", ".mailmap", ".git/logs/HEAD"]
commands = [["status"], ["log", "-20"], ["log", "--oneline", "--all"], ["log", "-p", "-5"], ["log", "--stat", "--", "d0"],
            ["show", "HEAD"], ["show", "v9"], ["diff"], ["diff", "HEAD~8", "HEAD"], ["blame", "d0/f0.c"],
            ["rev-list", "--count", "HEAD"], ["branch", "-a"], ["log", "main..side"], ["show", "HEAD@{1}"], ["status", "-uall"]]

def capped():
    resource.setrlimit(resource.RLIMIT_AS, (8 << 30, 8 << 30))

def damage(r, data, inner):
    data = bytearray(data)
    for _ in range(r.randint(1, 6)):
        if not data:
            data = bytearray(os.urandom(r.randint(1, 100)))
        k = r.randrange(len(data))
        how = r.randrange(7)
        if how == 0:
            data[k] = r.randrange(256)
        elif how == 1:
            del data[k:]
        elif how == 2:
            data[k:k] = os.urandom(r.randint(1, 60))
        elif how == 3:
            data[k:k + 4] = r.choice([b"\xff\xff\xff\xff", b"\x00\x00\x00\x00", b"\x7f\xff\xff\xff", b"\x80\x00\x00\x00", b"\x00\x00\x10\x00"])
        elif how == 4:
            data[k:k + 8] = r.choice([b"\xff" * 8, b"\x00" * 8, b"\x00\x00\x00\x00\xff\xff\xff\xf0"])
        elif how == 5:
            j = r.randrange(len(data))
            data[k:k] = data[j:j + r.randint(1, 80)]
        else:
            data[k] ^= 1 << r.randrange(8)
    return bytes(data)

bad = []
counts = {}
for seed in range(seeds):
    r = random.Random(seed)
    repo = os.path.join(top, "r")
    shutil.copytree(base, repo, symlinks=True)
    pattern = r.choice(targets)
    found = sorted(glob.glob(os.path.join(repo, pattern), include_hidden=True))
    if not found:
        shutil.rmtree(repo)
        continue
    path = r.choice(found)
    raw = open(path, "rb").read()
    inner = "/objects/" in path and "/pack" not in path and "/info" not in path
    if inner and r.random() < 0.6:
        new = zlib.compress(damage(r, zlib.decompress(raw), True))
    else:
        new = damage(r, raw, False)
    if path.endswith("index") and r.random() < 0.5:
        import hashlib
        new = new[:-20] + hashlib.sha1(new[:-20]).digest()
    os.chmod(path, 0o644)
    open(path, "wb").write(new)
    words = r.choice(commands)
    p = subprocess.Popen([bgit] + words, cwd=repo, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, start_new_session=True, preexec_fn=capped)
    try:
        _, err = p.communicate(timeout=20)
        code = p.returncode
    except subprocess.TimeoutExpired:
        os.killpg(p.pid, signal.SIGKILL)
        _, err = p.communicate()
        code = "timeout"
    counts[pattern] = counts.get(pattern, 0) + 1
    if code == "timeout" or code < 0 or (code > 8 and code != 128) or b"out of memory" in err or b"trap" in err or b"panic" in err:
        lines = err.decode("utf-8", "replace").strip().split("\n")
        bad.append((seed, os.path.relpath(path, repo), " ".join(words), code, lines[0][:200]))
    shutil.rmtree(repo)
shutil.rmtree(top)
kinds = {}
for b in bad:
    key = (b[1].split("/")[-1][:4] if "objects/" not in b[1] else b[1].split(".")[-1][:12], b[3], b[4].split(" at ")[0][:90])
    kinds.setdefault(key, []).append(b)
for key, group in sorted(kinds.items(), key=lambda kv: -len(kv[1])):
    b = group[0]
    print("UNSAFE: %d times, first seed %d: %s damaged, bgit %s: exit %s: %s" % (len(group), b[0], b[1], b[2], b[3], b[4]))
print("%s %d of %d damaged repositories made bgit crash, hang or run out" % ("UNSAFE:" if bad else "ok", len(bad), seeds))
sys.exit(1 if bad else 0)
