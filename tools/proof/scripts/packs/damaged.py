import os, shutil, subprocess, sys, tempfile

B = os.path.abspath(sys.argv[1])
T = tempfile.mkdtemp(prefix="damaged-", dir=os.environ.get("PROOF_DIR", "/tmp"))
E = dict(os.environ, GIT_CEILING_DIRECTORIES=T, GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_NOSYSTEM="1", HOME=T,
         GIT_AUTHOR_NAME="a", GIT_AUTHOR_EMAIL="a@b", GIT_COMMITTER_NAME="a", GIT_COMMITTER_EMAIL="a@b")


def run(args, cwd, data=None):
    return subprocess.run(args, cwd=cwd, env=E, input=data, capture_output=True, timeout=120)


def git(cwd, *a, data=None):
    r = run(["git", *a], cwd, data)
    if r.returncode:
        raise SystemExit("git %s: %s" % (a, r.stderr.decode()))
    return r.stdout


base = os.path.join(T, "base")
os.mkdir(base)
git(base, "init", "-q", "-b", "main")
assert git(base, "rev-parse", "--show-toplevel").decode().strip() == os.path.realpath(base)
git(base, "config", "gc.auto", "0")
git(base, "config", "maintenance.auto", "false")
lines = ["line %d of a file that is long enough to be worth a delta\n" % i for i in range(400)]
for v in range(6):
    lines[v * 7] = "changed in version %d\n" % v
    open(os.path.join(base, "f"), "w").write("".join(lines[: 400 - v * 3]))
    git(base, "add", "f")
    git(base, "commit", "-qm", "v%d" % v)
git(base, "repack", "-adfq")
pack = [n for n in os.listdir(base + "/.git/objects/pack") if n.endswith(".pack")][0]
rows = []
for line in git(base, "verify-pack", "-v", ".git/objects/pack/" + pack).decode().splitlines():
    w = line.split()
    if len(w) >= 5 and len(w[0]) == 40 and w[1] == "blob":
        rows.append((w[0], int(w[4]), w[6] if len(w) > 6 else None))
whole = [r for r in rows if r[2] is None and any(o[2] == r[0] for o in rows)][0]
delta = [r for r in rows if r[2] is not None][0]
under = [r for r in rows if r[2] == whole[0]][0]
spots = {r[0]: r[1] for r in rows}

cases = [
    ("whole piece, loose copy", whole, 12, "loose"),
    ("whole piece, copy in a pack", whole, 12, "pack"),
    ("header of a whole piece, loose copy", whole, 0, "loose"),
    ("delta, loose copy", delta, 8, "loose"),
    ("delta, copy in a pack", delta, 8, "pack"),
    ("base of a delta, loose copy of the base", whole, 12, "loose"),
    ("base of a delta, copy of the base in a pack", whole, 12, "pack"),
    ("whole piece, no other copy", whole, 12, None),
]
wrong = 0
for name, row, off, copy in cases:
    want = {r[0]: git(base, "cat-file", "blob", r[0]) for r in rows}
    d = os.path.join(T, "d")
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(base, d)
    pdir = d + "/.git/objects/pack/"
    if copy == "pack":
        git(d, "pack-objects", "-q", ".git/objects/pack/pack", data=(row[0] + "\n").encode())
    if copy == "loose":
        aside = T + "/aside"
        os.rename(pdir, aside)
        os.mkdir(pdir)
        assert git(d, "hash-object", "-w", "--stdin", data=want[row[0]]).decode().strip() == row[0]
        os.rmdir(pdir)
        os.rename(aside, pdir)
    p = pdir + pack
    os.chmod(p, 0o644)
    raw = bytearray(open(p, "rb").read())
    raw[spots[row[0]] + off] ^= 0x05 if off == 0 else 0x55
    open(p, "wb").write(raw)
    ask = under[0] if name.startswith("base") else row[0]
    seen = []
    for who, cmd in (("git", "git"), ("bgit", B)):
        r = run([cmd, "cat-file", "blob", ask] if who == "git" else [cmd, "show", ask], d)
        seen.append("%s show %s" % (who, "right" if r.returncode == 0 and r.stdout == want[ask] else "rc %d" % r.returncode))
    before = sorted(os.listdir(pdir))
    r = run([B, "gc"] + ([] if copy else ["--all"]), d)
    said = (r.stdout + r.stderr).decode().replace(T + "/", "").strip().splitlines()
    after = run(["git", "fsck", "--full"], d)
    good = all(run(["git", "cat-file", "blob", i], d).stdout == want[i] for i in want)
    kept = r.returncode != 0 and b"bgit: " in r.stderr and sorted(os.listdir(pdir)) == before and open(p, "rb").read() == raw
    mended = r.returncode == 0 and after.returncode == 0
    ok = (kept or mended) and good if copy else kept
    wrong += 0 if ok else 1
    print("%s %s: %s, %s; bgit gc rc %d%s; then git fsck rc %d, every version %s" % (
        "ok  " if ok else "FAIL", name, seen[0], seen[1], r.returncode, "" if r.returncode == 0 else " (" + said[0][:90] + ")", after.returncode, "reads" if good else "does NOT read"))
print("wrong:", wrong)
shutil.rmtree(T)
sys.exit(1 if wrong else 0)
