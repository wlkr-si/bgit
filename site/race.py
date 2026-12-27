#!/usr/bin/env python3
import argparse, ctypes, hashlib, json, os, re, resource, select, shutil, struct, subprocess, sys, time

TICK = os.sysconf("SC_CLK_TCK")
EVERY = 0.025
ALONE_TOTAL = 0.25
ALONE_ONE = 0.08
APART = 60

ap = argparse.ArgumentParser(description="Records git and bgit on one repository into race.json, taking turns, only while the machine is quiet.")
ap.add_argument("repository")
ap.add_argument("--bgit", required=True)
ap.add_argument("--commit", required=True, help="the commit bgit was built from")
ap.add_argument("--out", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "race.json"))
ap.add_argument("--work", required=True, help="a folder on a real disk for the copy that add -A runs on")
ap.add_argument("--runs", type=int, default=5)
ap.add_argument("--old", default="v6.0")
ap.add_argument("--new", default="v6.1")
ap.add_argument("--file", default="MAINTAINERS")
ap.add_argument("--only", default="")
ap.add_argument("--plain", action="store_true", help="time without sampling and write no file")
ap.add_argument("--beside", default="", help="names of processes that are always running and are measured but not waited for")
ap.add_argument("--under", default="", help="wait for quiet, run this command line and say what else was using the machine meanwhile")
ap.add_argument("--any-load", action="store_true", help="do not wait for a quiet machine; only for trying the recorder")
args = ap.parse_args()

repo = os.path.abspath(args.repository)
bgit = os.path.abspath(args.bgit)
work = os.path.abspath(args.work)
beside = set(filter(None, args.beside.split(",")))
shm = "/dev/shm/race-%d" % os.getpid()
env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
env.update(GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_NOSYSTEM="1", GIT_ATTR_NOSYSTEM="1", GIT_PAGER="cat", LC_ALL="C.UTF-8", GIT_CEILING_DIRECTORIES=work)


def say(*a):
    print(time.strftime("%H:%M:%S"), *a, file=sys.stderr, flush=True)


def git(cwd, *a):
    return subprocess.run(["git", *a], cwd=cwd, env=env, check=True, stdout=subprocess.PIPE).stdout.decode(errors="replace").strip()


def mine(folder):
    at = os.path.dirname(folder)
    while True:
        if os.path.exists(os.path.join(at, ".git")) or os.path.exists(os.path.join(at, "HEAD")):
            raise SystemExit("%s is inside another repository: %s" % (folder, at))
        if at == os.path.dirname(at):
            break
        at = os.path.dirname(at)
    found = git(folder, "rev-parse", "--absolute-git-dir")
    if os.path.realpath(found) != os.path.realpath(os.path.join(folder, ".git")):
        raise SystemExit("in %s the repository found is %s, not the one meant" % (folder, found))


def processes():
    out = {}
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        try:
            with open("/proc/%s/stat" % d, "rb") as f:
                s = f.read()
        except OSError:
            continue
        name = s[s.index(b"(") + 1:s.rindex(b")")].decode(errors="replace")
        v = s[s.rindex(b")") + 2:].split()
        kernel = int(d) == 2 or int(v[1]) == 2
        out[(int(d), int(v[19]))] = (int(v[11]) + int(v[12]), name, kernel)
    return out


def busy():
    with open("/proc/stat") as f:
        v = [int(x) for x in f.readline().split()[1:]]
    return (sum(v[:8]) - v[3] - v[4]) / TICK


def own():
    r = resource.getrusage(resource.RUSAGE_SELF)
    return r.ru_utime + r.ru_stime


def available():
    with open("/proc/meminfo") as f:
        return next(int(l.split()[1]) for l in f if l.startswith("MemAvailable")) / 1048576


class Window:
    def __init__(self):
        self.t = time.monotonic()
        self.p = processes()
        self.b = busy()
        self.s = own()

    def close(self, child=0.0, at_least=1.0):
        left = at_least - (time.monotonic() - self.t)
        if left > 0:
            time.sleep(left)
        wall = time.monotonic() - self.t
        others, kept, worst = 0.0, 0.0, (0.0, "")
        for key, (ticks, name, kernel) in processes().items():
            if key[0] == os.getpid() or kernel:
                continue
            used = (ticks - self.p.get(key, (0,))[0]) / TICK / wall
            if name in beside:
                kept += used
                continue
            others += used
            if used > worst[0]:
                worst = (used, name)
        rest = max(0.0, (busy() - self.b - child - (own() - self.s)) / wall - kept)
        return others, kept, rest, worst


def wait_quiet():
    told, began = 0, time.monotonic()
    while True:
        others, kept, rest, worst = Window().close(at_least=2.0)
        if args.any_load or (others <= ALONE_TOTAL and worst[0] <= ALONE_ONE and rest <= ALONE_TOTAL + 0.1 and available() > 3):
            return time.monotonic() - began
        if time.monotonic() - told > 120:
            say("waiting: others use %.2f cores, most %s %.2f, all told %.2f, %.1f GB available" % (others, worst[1], worst[0], rest, available()))
            told = time.monotonic()
        time.sleep(10)


class Watch:
    def __init__(self, root):
        self.libc = ctypes.CDLL(None, use_errno=True)
        self.fd = self.libc.inotify_init1(os.O_NONBLOCK)
        self.folders = {}
        for at, folders, _ in os.walk(root):
            folders[:] = [f for f in folders if f != ".git"]
            wd = self.libc.inotify_add_watch(self.fd, os.fsencode(at), 0x10)
            if wd < 0:
                raise OSError(ctypes.get_errno(), "cannot watch " + at)
            self.folders[wd] = os.fsencode(os.path.relpath(at, root))
        self.seen = []

    def take(self, at):
        while True:
            try:
                got = os.read(self.fd, 1 << 20)
            except BlockingIOError:
                return
            self.seen.append((at, got))

    def steps(self, tracked):
        had, order, steps = set(), [], []
        for at, got in self.seen:
            i = 0
            while i < len(got):
                wd, mask, _, size = struct.unpack_from("iIII", got, i)
                name = got[i + 16:i + 16 + size].rstrip(b"\0")
                i += 16 + size
                if mask & 0x4000:
                    raise SystemExit("the watch lost events")
                if mask & 0x40000000 or not name:
                    continue
                folder = self.folders.get(wd, b".")
                path = name if folder == b"." else folder + b"/" + name
                if path in tracked and path not in had:
                    had.add(path)
                    order.append(path)
            steps.append((at, len(order)))
        return steps, order

    def close(self):
        os.close(self.fd)


def run(argv, cwd, out, watch):
    fd = os.open(out, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    sizes = []
    window = Window()
    start = time.monotonic()
    child = subprocess.Popen(argv, cwd=cwd, env=env, stdin=subprocess.DEVNULL, stdout=fd, stderr=subprocess.DEVNULL)
    done = os.pidfd_open(child.pid)
    while not select.select([done], [], [], None if args.plain else EVERY)[0]:
        at = (time.monotonic() - start) * 1000
        sizes.append((at, os.fstat(fd).st_size))
        if watch:
            watch.take(at)
    end = (time.monotonic() - start) * 1000
    _, status, used = os.wait4(child.pid, 0)
    child.returncode = os.waitstatus_to_exitcode(status)
    os.close(done)
    size = os.fstat(fd).st_size
    os.close(fd)
    sizes.append((end, size))
    if watch:
        watch.take(end)
    others, kept, rest, worst = window.close(child=used.ru_utime + used.ru_stime)
    return {"ms": end, "sizes": sizes, "code": child.returncode, "disk": used.ru_inblock, "others": others, "beside": kept, "rest": rest, "worst": worst}


def digest(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            b = f.read(1 << 22)
            if not b:
                return h.hexdigest()
            h.update(b)


def counted(path, unit, sizes):
    mark = b"\ncommit " if unit == "commits" else b"\n"
    n, last, tail, out = 0, 0, b"\n" if unit == "commits" else b"", []
    with open(path, "rb") as f:
        for at, size in sizes:
            while last < size:
                got = f.read(min(1 << 22, size - last))
                last += len(got)
                got = tail + got
                n += got.count(mark)
                tail = got[len(got) - len(mark) + 1:]
            out.append((at, n))
    return out


def thinned(steps, ms, total):
    steps = [(0.0, 0)] + steps[:-1] + [(ms, total)]
    kept = [steps[0]]
    for i in range(1, len(steps) - 1):
        if steps[i][1] != kept[-1][1] or steps[i + 1][1] != steps[i][1]:
            kept.append(steps[i])
    kept.append(steps[-1])
    while len(kept) > 500:
        kept = kept[:-1:2] + [kept[-1]]
    return [[round(at, 1), n] for at, n in kept]


def fit(lines, most=40):
    good = []
    for l in lines:
        l = l.rstrip()
        if l and "@" not in l and l.isprintable() and len(l) <= 90 and l not in good[-1:]:
            good.append(l)
    if len(good) <= most:
        return good
    return [good[i * len(good) // most] for i in range(most)]


def samples(name, out):
    with open(out, "rb") as f:
        text = f.read(64 << 20).decode(errors="replace")
    if name.startswith("log"):
        return fit(m.group(1) for m in re.finditer(r"^commit [0-9a-f]{40}.*\n(?:\w.*\n)*\n    (.*)$", text, re.M))
    if name.startswith("diff"):
        return fit(re.findall(r"^\+\+\+ b/(.*)$", text, re.M))
    if name.startswith("blame"):
        ids = list(dict.fromkeys(re.findall(r"^\^?([0-9a-f]{8,})", text, re.M)))
        ids = ids[::max(1, len(ids) // 80)]
        return fit(git(repo, "log", "--no-walk=unsorted", "--format=%s", *ids).split("\n"))
    return fit(text.split("\n"))


def median(runs):
    return sorted(runs, key=lambda r: r["ms"])[len(runs) // 2]


def fresh(tree):
    shutil.rmtree(os.path.join(tree, ".git"), ignore_errors=True)
    git(tree, "init", "-q")
    mine(tree)
    os.sync()
    time.sleep(5)


def clean(r, adding):
    if args.any_load:
        return True
    if r["others"] > ALONE_TOTAL or r["worst"][0] > ALONE_ONE:
        return False
    if adding:
        return True
    return r["rest"] <= ALONE_TOTAL + 0.1 and r["disk"] < 4096


class Broken(Exception):
    pass


def together(name, argv, cwd, unit, tracked):
    while True:
        try:
            return measure(name, argv, cwd, unit, tracked)
        except Broken:
            say("%s: the quiet did not last, starting this command again" % name)


def measure(name, argv, cwd, unit, tracked):
    adding = name == "add -A"
    out = {"git": os.path.join(shm, "git"), "bgit": os.path.join(shm, "bgit")}
    who = {"git": "git", "bgit": bgit}
    if adding:
        fresh(cwd)
    for p in who:
        run([who[p], *argv], cwd, "/dev/null", None)
        if adding:
            fresh(cwd)
    got = {"git": [], "bgit": []}
    prints = set()
    sample = None
    thrown = 0
    for i in range(args.runs):
        for p in ("git", "bgit"):
            while True:
                if adding:
                    fresh(cwd)
                if wait_quiet() > APART and (got["git"] or got["bgit"]):
                    raise Broken
                watch = Watch(cwd) if adding and not args.plain else None
                r = run([who[p], *argv], cwd, out[p], watch)
                if r["code"]:
                    raise SystemExit("%s %s ended with %d" % (p, name, r["code"]))
                if clean(r, adding):
                    break
                if watch:
                    watch.close()
                thrown += 1
                say("threw away %s %s: others %.2f, most %s %.2f, all told %.2f, disk blocks %d" % (p, name, r["others"], r["worst"][1], r["worst"][0], r["rest"], r["disk"]))
                if thrown > 2 * args.runs:
                    raise Broken
            if adding:
                r["print"] = git(cwd, "write-tree")
                if watch:
                    r["steps"], r["order"] = watch.steps(tracked)
                    watch.close()
            elif args.plain:
                os.unlink(out[p])
            else:
                r["print"] = digest(out[p])
                r["steps"] = counted(out[p], unit, r["sizes"])
                r["bytes"] = r["sizes"][-1][1]
                if sample is None:
                    sample = samples(name, out[p])
                os.unlink(out[p])
            prints.add(r.get("print"))
            got[p].append(r)
            say(name, p, i + 1, "%.1f ms" % r["ms"], "others %.2f beside %.2f" % (r["others"], r["beside"]))
    if len(prints) != 1:
        raise SystemExit("%s: git and bgit did not give the same bytes" % name)
    mid = {p: median(got[p]) for p in got}
    say("== %s git %.1f ms bgit %.1f ms %.1fx, %d thrown away" % (name, mid["git"]["ms"], mid["bgit"]["ms"], mid["git"]["ms"] / mid["bgit"]["ms"], thrown))
    if args.plain:
        return {"name": name, "git": round(mid["git"]["ms"], 1), "bgit": round(mid["bgit"]["ms"], 1)}
    total = mid["git"]["steps"][-1][1]
    for p in mid:
        if mid[p]["steps"][-1][1] != total:
            raise SystemExit("%s: the totals differ" % name)
    if adding:
        sample = fit(os.fsdecode(x) for x in mid["git"]["order"])
    one = {"name": name, "command": name, "unit": unit, "total": total}
    for p in ("git", "bgit"):
        one[p] = {"ms": round(mid[p]["ms"], 1), "points": thinned(mid[p]["steps"], mid[p]["ms"], total), "all_ms": [round(r["ms"], 1) for r in got[p]]}
    one["sample"] = sample
    one["same"] = True
    if adding:
        one["tree"] = prints.pop()
    else:
        one["bytes"] = mid["git"]["bytes"]
        one["sha256"] = prints.pop()
    one["beside_cores"] = round(max(r["beside"] for p in got for r in got[p]), 2)
    one["others_cores"] = round(max(r["others"] for p in got for r in got[p]), 2)
    one["thrown_away"] = thrown
    return one


def under():
    wait_quiet()
    window = Window()
    code = subprocess.run(args.under, shell=True, env=env).returncode
    others, kept, _, worst = window.close()
    say("while it ran, others used %.2f cores (most: %s %.2f) beside %.2f" % (others, worst[1], worst[0], kept))
    raise SystemExit(code)


def machine():
    chip, cores, package = "", set(), ""
    with open("/proc/cpuinfo") as f:
        for l in f:
            key, _, value = (x.strip() for x in l.partition(":"))
            if key == "model name":
                chip = value
            elif key == "physical id":
                package = value
            elif key == "core id":
                cores.add((package, value))
    chip = re.sub(r"\(R\)|\(TM\)| CPU| @.*| w/.*", "", chip)
    return "%s, %d cores, %d threads, Linux" % (chip, len(cores), os.cpu_count())


def kept(result):
    try:
        with open(args.out) as f:
            old = json.load(f)
    except (OSError, ValueError):
        return []
    same = all(old.get(k) == result[k] for k in ("machine", "git", "bgit", "commits", "commit_graph", "method"))
    return old["runs"] if same and not args.any_load else []


def main():
    if args.under:
        under()
    mine(repo)
    os.makedirs(shm)
    tree = os.path.join(work, "tree")
    wanted = [
        ("log", ["log"], "commits"),
        ("diff %s %s" % (args.old, args.new), ["diff", args.old, args.new], "lines"),
        ("blame %s" % args.file, ["blame", args.file], "lines"),
        ("status", ["status"], "lines"),
        ("log -p -2000", ["log", "-p", "-2000"], "commits"),
        ("log -20", ["log", "-20"], "commits"),
        ("add -A", ["add", "-A"], "files"),
    ]
    only = [w for w in args.only.split(",") if w]
    if only:
        wanted = [w for w in wanted if w[0] in only]
    tracked = set()
    wait_quiet()
    if any(w[0] == "add -A" for w in wanted):
        shutil.rmtree(tree, ignore_errors=True)
        os.makedirs(tree)
        git(repo, "checkout-index", "-a", "--prefix=" + tree + "/")
        fresh(tree)
        git(tree, "add", "-A")
        tracked = set(os.fsencode(p) for p in git(tree, "ls-files", "-z").split("\0") if p)
        say("add -A runs on a copy of %d files" % len(tracked))
    result = {
        "machine": machine(),
        "git": git(repo, "--version").split()[-1],
        "bgit": "%s (%s)" % (subprocess.run([bgit, "--version"], stdout=subprocess.PIPE, check=True).stdout.decode().split()[1].rstrip(","), args.commit[:7]),
        "commits": int(git(repo, "rev-list", "--count", "HEAD")),
        "recorded": time.strftime("%Y-%m-%d"),
        "script": "site/race.py",
        "commit_graph": any(os.path.exists(os.path.join(repo, ".git", "objects", "info", n)) for n in ("commit-graph", "commit-graphs")),
        "method": "git and bgit take turns, %d runs each, the middle one is kept. Each writes to a file in memory, as with > file, and the size of that file is read every 25 ms; for add -A, the count is files read so far. Every run of a pair gave the same bytes." % args.runs,
        "runs": [],
    }
    if args.any_load:
        result["draft"] = True
        result["method"] = "DRAFT to fix the shape of this file: recorded on a busy machine, so the times are not a speed claim. " + result["method"]
    order = [w[0] for w in wanted]
    had = {} if args.plain else {r["name"]: r for r in kept(result)}
    result["runs"] = [had[n] for n in order if n in had]
    quick = ["blame %s" % args.file, "log", "log -p -2000", "diff %s %s" % (args.old, args.new), "status", "log -20", "add -A"]
    try:
        for name, argv, unit in sorted(wanted, key=lambda w: quick.index(w[0])):
            if name in had:
                say("%s: already recorded" % name)
                continue
            result["runs"].append(together(name, argv, tree if name == "add -A" else repo, unit, tracked))
            result["runs"].sort(key=lambda r: order.index(r["name"]))
            if not args.plain:
                with open(args.out + ".new", "w") as f:
                    json.dump(result, f, separators=(",", ":"), ensure_ascii=False)
                os.replace(args.out + ".new", args.out)
        if args.plain:
            print(json.dumps(result["runs"]))
    finally:
        shutil.rmtree(shm, ignore_errors=True)
        shutil.rmtree(tree, ignore_errors=True)


main()
