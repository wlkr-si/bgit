#!/usr/bin/env python3
import os, re, shutil, signal, subprocess, sys, tempfile
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import sandbox
from concurrent.futures import ThreadPoolExecutor

bgit = os.path.abspath(sys.argv[1])
only = sys.argv[2:]
here = os.path.dirname(os.path.abspath(__file__))
Z = os.path.realpath(tempfile.mkdtemp(prefix='bgit-signals-'))
if subprocess.run(['git', '-C', Z, 'rev-parse', '--git-dir'], capture_output=True).returncode == 0:
    sys.exit(f'refusing to run: {Z} is inside a Git repository')
shim = f'{Z}/signal.so'
subprocess.run(['cc', '-shared', '-fPIC', '-o', shim, f'{here}/signal.c', '-ldl'], check=True)
ssh = f'{Z}/ssh'
open(ssh, 'w').write('#!/bin/sh\nwhile [ $# -gt 1 ]; do shift; done\nexec sh -c "$1"\n'); os.chmod(ssh, 0o755)
E = {**os.environ, 'HOME': Z, 'GIT_CEILING_DIRECTORIES': Z, 'GIT_CONFIG_GLOBAL': '/dev/null', 'GIT_CONFIG_NOSYSTEM': '1', 'GIT_SSH_COMMAND': ssh, 'LC_ALL': 'C', 'TZ': 'UTC',
     'GIT_AUTHOR_NAME': 'T', 'GIT_COMMITTER_NAME': 'T', 'GIT_AUTHOR_EMAIL': 't@e.invalid', 'GIT_COMMITTER_EMAIL': 't@e.invalid', 'GIT_AUTHOR_DATE': '1700000000 +0000', 'GIT_COMMITTER_DATE': '1700000000 +0000'}

def sh(cwd, script, **env):
    p = subprocess.run(['bash', '-c', script], cwd=cwd, env={**E, **env}, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    return p.returncode, p.stdout.decode(errors='replace')

BASE = '''
git init -q -b main r; cd r; echo base > f; mkdir d; for i in 1 2 3 4 5; do echo $i > d/$i; echo $i > k$i; done; git add .; git commit -qm base
git switch -qc other; echo other > f; rm d/1; echo new > d/new; rm k1; mkdir k1; echo in > k1/in; git add -A; git commit -qm other; git switch -q main
git branch side; git branch packed; git pack-refs --all
git init -q --bare -b main ../far; git remote add origin "x:$(cd ../far; pwd)"; git push -q -u origin main other side
git clone -q ../far ../o; cd ../o; echo theirs > t; echo three > f; git add .; git commit -qm theirs; git push -q origin main; git push -q origin :side; cd ../r; rm -rf ../o
git config gc.auto 0; git config maintenance.auto false
'''
MINE = 'echo mine > m; git add m; git commit -qm mine'
OPS = {
    'add': ('echo more > f; for i in $(seq 1 6); do echo n$i > n$i; done; rm k2', 'add -A', ''),
    'add-many': ('for i in $(seq 1 120); do echo n$i > n$i; done', 'add .', ''),
    'switch': ('', 'switch -q other', ''),
    'switch-new': ('', 'switch -q -c fresh other', 'switch -q fresh'),
    'checkout-paths': ('', 'checkout -q other -- f d', ''),
    'restore': ('echo x > f; echo y > d/2; rm k3', 'restore .', ''),
    'restore-staged': ('echo x > f; git add f', 'restore --staged f', ''),
    'pull': ('', 'pull -q', ''),
    'fetch': ('', 'fetch -q -p', ''),
    'fetch-many': ('for i in $(seq 1 20); do git -C ../far branch many/b$i main; done', 'fetch -q', ''),
    'push': ('echo z > z; git add z; git commit -qm z; git fetch -q; git merge -q -m m origin/main', 'push -q origin main', ''),
    'branch-new': ('', 'branch a/b/c', ''),
    'branch-delete': ('', 'branch -D packed', ''),
    'branch-rename': ('', 'branch -m side z/z', 'branch -f -m side z/z'),
    'merge': (MINE, 'merge -q -m joined other', ''),
    'reset-hard': ('', 'reset -q --hard other', ''),
    'stash': ('echo x > d/2; echo n > n', 'stash push -q -u', ''),
    'stash-pop': ('echo x > d/2; echo n > n; git stash -q -u', 'stash pop -q', ''),
    'pick': (MINE, 'cherry-pick other', ''),
    'rebase': (MINE, 'rebase -q other', ''),
    'gc': ('for i in 1 2 3 4; do echo $i >> f; git commit -qam g$i; done', 'gc', ''),
}
if only == ['names']: print(*OPS); sys.exit()
os.mkdir(f'{Z}/base'); code, out = sh(f'{Z}/base', 'set -e' + BASE)
if code: sys.exit(out)

def files(r):
    out = {}
    for root, dirs, names in os.walk(r):
        if root == r and '.git' in dirs: dirs.remove('.git')
        for f in names: out[os.path.relpath(f'{root}/{f}', r)] = open(f'{root}/{f}', 'rb').read()
    return out

def state(r):
    return (sh(r, 'cat .git/HEAD; git rev-parse -q --verify HEAD; git for-each-ref --format="%(objectname) %(refname)"; git ls-files -s')[1], files(r))

def start(tag, before):
    d = f'{Z}/{tag}'
    shutil.copytree(f'{Z}/base', d, symlinks=True)
    code, out = sh(d + '/r', f'git remote set-url origin "x:{d}/far"; {before}\ngit update-index -q --refresh; true')
    return d

KNOWN = re.compile(r'(rebase-merge|sequencer)/.*$')

def left(r):
    out = []
    for root, _, names in os.walk(f'{r}/.git'):
        for f in names:
            if f.endswith(('.lock', '.keep', '.new', '-log')) or f.startswith(('tmp_', '.tmp')) or f == 'gc.pid' or 'bgit' in f or not (sandbox.ORDINARY.match(os.path.relpath(f'{root}/{f}', f'{r}/.git')) or KNOWN.match(os.path.relpath(f'{root}/{f}', f'{r}/.git'))): out.append(os.path.relpath(f'{root}/{f}', r))
    return out

def one(op, number, n, end):
    before, cmd, again = OPS[op]
    d = start(f'{op}-{number}-{n}', before)
    r = d + '/r'
    p = subprocess.run([bgit] + cmd.split(), cwd=r, env={**E, 'LD_PRELOAD': shim, 'SIGNAL_AT': str(n), 'SIGNAL_NO': str(number)}, stdin=subprocess.DEVNULL, capture_output=True, timeout=120)
    bad = []
    was, now = files(d.rsplit('/', 1)[0] + f'/{op}-start/r'), files(r)
    for path, data in now.items():
        if data != was.get(path) and not end[1].get(path, b'\0').startswith(data): bad.append(f'{path} is neither old nor new')
    if p.returncode not in (0, -number): bad.append(f'exit {p.returncode}: {p.stderr.decode(errors="replace").strip()[:200]}')
    if number != 9:
        if left(r): bad.append(f'left {left(r)}')
        probe = d + '/probe'
        shutil.copytree(r, probe, symlinks=True)
        code, out = sh(probe, 'git gc -q && git add -A && git commit -q --allow-empty -m probe && git branch -q probe && git fsck')
        if code: bad.append(f'git is blocked or unhappy: {out.strip()[:200]}')
    if state(r) != end:
        code, out = sh(r, f'exec "$B" {cmd}', B=bgit)
        if code and again: code, out = sh(r, f'exec "$B" {again}', B=bgit)
        if code and op in ('switch', 'switch-new', 'pull', 'merge', 'pick'): code, out = sh(r, f'git checkout -qf && git clean -fdq && exec "$B" {again if again and "fresh" in sh(r, "git branch")[1] else cmd}', B=bgit)
        if code and op == 'rebase': code, out = sh(r, f'{{ git rebase --abort || git rebase --quit; }} 2>/dev/null; git checkout -qf main && git clean -fdq && exec "$B" {cmd}', B=bgit)
        if code and op == 'stash-pop' and files(r) != end[1]: code, out = sh(r, f'git checkout -qf && git clean -fdq && exec "$B" {cmd}', B=bgit)
        if op == 'stash-pop' and files(r) == end[1]: return n, bad
        if op == 'stash' and code == 0 and files(r) == end[1] and sh(r, 'git stash list')[1]: return n, bad
        if state(r) != end: bad.append(f'running it again (exit {code}) does not finish: {out.strip()[:250]}')
    if not bad:
        shutil.rmtree(d)
    return n, bad

failed = 0
for op in OPS:
    if only and op not in only: continue
    before, cmd, _ = OPS[op]
    d = start(f'{op}-count', before)
    p = subprocess.run([bgit] + cmd.split(), cwd=d + '/r', env={**E, 'LD_PRELOAD': shim, 'SIGNAL_AT': '0', 'SIGNAL_LOG': f'{d}/log'}, stdin=subprocess.DEVNULL, capture_output=True, timeout=120)
    if p.returncode: print(f'FAIL  {op}: the plain run exits {p.returncode}: {p.stderr.decode(errors="replace")[:200]}'); failed = 1; continue
    end = state(d + '/r')
    start(f'{op}-start', before)
    steps = sum(1 for _ in open(f'{d}/log')) if os.path.exists(f'{d}/log') else 0
    if not steps: print(f'FAIL  {op}: no step was seen'); failed = 1; continue
    picks = range(1, steps + 1) if steps <= 250 else sorted(set(range(1, 120)) | set(range(steps - 80, steps + 1)) | set(range(120, steps - 80, max(1, steps // 80))))
    with ThreadPoolExecutor(6) as pool:
        for number in [int(n) for n in os.environ.get('NUMBERS', f'{int(signal.SIGINT)} {int(signal.SIGTERM)} {int(signal.SIGHUP)}').split()]:
            worst = [r for r in pool.map(lambda n: one(op, int(number), n, end), picks) if r[1]]
            name = signal.Signals(number).name
            if worst:
                failed = 1
                print(f'FAIL  {op} {name}: {len(worst)} of {len(picks)} steps')
                for n, bad in worst[:3]: print(f'      step {n}: {"; ".join(bad)}')
            else:
                print(f'ok    {op} {name}: interrupted at {len(picks)} of {steps} steps')
            sys.stdout.flush()
shutil.rmtree(Z)
sys.exit(failed)
