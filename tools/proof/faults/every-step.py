#!/usr/bin/env python3
import hashlib, os, re, shutil, subprocess, sys, tempfile
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import sandbox
from concurrent.futures import ThreadPoolExecutor
bgit, shim = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
only = sys.argv[3:]
Z = os.path.realpath(tempfile.mkdtemp(prefix='bgit-steps-'))
ssh = f'{Z}/ssh'
open(ssh, 'w').write('#!/bin/sh\nwhile [ $# -gt 1 ]; do shift; done\nexec sh -c "$1"\n'); os.chmod(ssh, 0o755)
E = {**os.environ, 'HOME': Z, 'GIT_CEILING_DIRECTORIES': Z, 'GIT_CONFIG_GLOBAL': '/dev/null', 'GIT_CONFIG_NOSYSTEM': '1', 'GIT_SSH_COMMAND': ssh, 'LC_ALL': 'C', 'TZ': 'UTC',
     'GIT_AUTHOR_NAME': 'T', 'GIT_COMMITTER_NAME': 'T', 'GIT_AUTHOR_EMAIL': 't@e.invalid', 'GIT_COMMITTER_EMAIL': 't@e.invalid', 'GIT_AUTHOR_DATE': '1700000000 +0000', 'GIT_COMMITTER_DATE': '1700000000 +0000'}

def sh(cwd, script, **env):
    p = subprocess.run(['bash', '-c', script], cwd=cwd, env={**E, **env}, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    return p.returncode, p.stdout.decode(errors='replace')

BASE = '''
git init -q -b main r; cd r; echo base > f; echo k > keep; git add .; git commit -qm base; echo two > f; git commit -qam two
git branch side; git branch -f side main~1; git branch -f side main; git branch packed main~1; git pack-refs --all; git branch loose
git init -q --bare -b main ../far; git remote add origin "x:$(cd ../far; pwd)"; git push -q -u origin main side; git push -q origin main:gone; git fetch -q
git clone -q ../far ../o; cd ../o; echo theirs > t; echo three > f; git add .; git commit -qm theirs; git push -q origin main; git push -q origin :gone; git push -q -f origin main:side; cd ../r; rm -rf ../o
echo staged > s; git add s; echo work > s
'''
FAR = 'git reset -q --hard; git switch -q -c far; echo three > f; echo t > t; git add .; git commit -qm theirs; git switch -q main; '
MINE = 'echo mine > m; git add m; git commit -qm mine; '
WALKS = {'picks': ('sequencer', 'cherry-pick'), 'rebase': ('rebase-merge', 'rebase'), 'rebase-stash': ('rebase-merge', 'rebase')}
MOVES = ('pull', 'switch', 'restore', 'reset-hard', 'merge-ff', 'merge', 'pick', 'revert', 'stash', 'stash-pop')
OPS = {
    'commit': ('', 'commit -qm x'), 'commit-a': ('', 'commit -qam x'), 'amend': ('', 'commit -q --amend -m x'), 'detached': ('git switch -q --detach', 'commit -qm x'),
    'amend-a': ('', 'commit -qa --amend -m x'),
    'first': ('git switch -q --orphan n; echo 1 > q; git add q', 'commit -qm x'),
    'branch-new': ('', 'branch a/b/c'), 'branch-force': ('', 'branch -f side main~1'), 'rename-side': ('', 'branch -m side z/z'), 'rename-current': ('', 'branch -m trunk'),
    'rename-over': ('', 'branch -f -m side loose'), 'rename-packed': ('', 'branch -m packed p2'), 'delete-packed': ('', 'branch -D packed'), 'delete-side': ('', 'branch -D side'),
    'add': ('echo more > keep; echo n > n', 'add -A'), 'restore': ('echo more > keep; echo more > f', 'restore .'), 'switch': ('git reset -q --hard; git branch -q far origin/main', 'switch -q far'),
    'reset': ('', 'reset -q main~1'), 'reset-hard': ('', 'reset -q --hard main~1'), 'merge-ff': (FAR, 'merge -q far'), 'merge': (FAR + MINE, 'merge -q -m joined far'), 'pick': (FAR + MINE, 'cherry-pick far'), 'revert': (FAR + MINE, 'revert --no-edit HEAD'),
    'stash': ('echo more > keep; echo n > n', 'stash push -q -u'), 'stash-pop': (FAR + 'echo more > keep; echo n > n; git stash -q -u', 'stash pop -q'),
    'picks': (FAR + MINE + 'git switch -q far; echo a > a; git add a; git commit -qm a; echo b > a; git commit -qam b; git switch -q main', 'cherry-pick far~2..far'),
    'rebase': (FAR + MINE + 'echo o > o; git add o; git commit -qm o', 'rebase -q far'), 'rebase-stash': (FAR + MINE + 'echo more > keep', 'rebase -q --autostash far'),
    'fetch': ('', 'fetch -q -p'), 'fetch-many': ('for i in $(seq 1 20); do git -C ../far branch many/b$i main; done', 'fetch -q'), 'pull': ('git reset -q --hard', 'pull -q'), 'push-new': ('git branch fresh', 'push -q -u origin fresh'), 'track': ('', 'branch t origin/main'), 'switch-c': ('', 'switch -q -c t2'),
}
if only == ['names']: print(*OPS); sys.exit()
KNOWN = re.compile(r'(rebase-merge|sequencer)/.*$')

def held(r):
    out = []
    for root, _, files in os.walk(f'{r}/.git'): out += [p for p in (os.path.relpath(f'{root}/{f}', f'{r}/.git') for f in files) if sandbox.HELD.match(p) or 'bgit' in p or 'blood' in p or not (sandbox.ORDINARY.match(p) or sandbox.DRAFTS.match(p) or KNOWN.match(p))]
    return sorted(out)

os.mkdir(f'{Z}/base'); code, out = sh(f'{Z}/base', 'set -e' + BASE)
if code: sys.exit(out)

def tree(d):
    out = {}
    for root, dirs, files in os.walk(d):
        if root == d and '.git' in dirs: dirs.remove('.git')
        for f in files: out[os.path.relpath(f'{root}/{f}', d)] = open(f'{root}/{f}', 'rb').read()
    return out

def look(r):
    s = {}
    s['HEAD'] = open(f'{r}/.git/HEAD').read().strip()
    s['head'] = sh(r, 'git rev-parse -q --verify HEAD')[1].strip()
    s['refs'] = dict(reversed(l.split(' ')) for l in sh(r, 'git for-each-ref --format="%(objectname) %(refname)"')[1].splitlines() if ' ' in l and 'warning' not in l)
    s['index'] = sh(r, 'git ls-files -s')[1]
    s['files'] = tree(r)
    s['config'] = re.sub(r'url = .*', 'url', open(f'{r}/.git/config').read())
    logs = {}
    for root, _, files in os.walk(f'{r}/.git/logs'):
        for f in files: logs[os.path.relpath(f'{root}/{f}', f'{r}/.git/logs')] = open(f'{root}/{f}').read().splitlines()
    s['logs'] = logs
    return s

def start(tag, before):
    d = f'{Z}/{tag}'
    shutil.copytree(f'{Z}/base', d, symlinks=True)
    sh(d + '/r', f'git remote set-url origin "x:{d}/far"; {before}')
    sh(d + '/r', 'git update-index -q --refresh')
    return d

def one(op, how, n, program):
    before, cmd = OPS[op]
    d = start(f'{op}-{how}-{n}-{os.path.basename(program)}', before)
    r = d + '/r'
    old = look(r)
    code, out = sh(r, f'exec "$B" {cmd}', B=program, LD_PRELOAD=shim, FAULT_PROG=os.path.basename(program), FAULT_AT=str(n), FAULT_HOW=how, FAULT_LOG=f'{d}/log')
    steps = open(f'{d}/log').read().splitlines() if os.path.exists(f'{d}/log') else []
    return d, r, old, code, out, steps

def missing(r, old):
    have = set(tree(r).values())
    return [k for k, v in old['files'].items() if v not in have and subprocess.run(['git', 'cat-file', '-e', hashlib.sha1(b'blob %d\0' % len(v) + v).hexdigest()], cwd=r, env=E, capture_output=True).returncode]

def walked(op, how, n, end, program):
    d, r, old, code, out, steps = one(op, how, n, program)
    bad = []
    try:
        now = look(r)
        for name, id in old['refs'].items():
            if now['refs'].get(name) not in (id, end['refs'].get(name)): bad.append(f'{name} is {now["refs"].get(name)}')
        if how == 'eio' and code == 0:
            for k in ('HEAD', 'head', 'refs', 'index', 'files', 'config'):
                if now[k] != end[k]: bad.append(f'said done but {k} is not what success leaves')
        bad += [f'{k} is lost' for k in missing(r, old)]
        locks = held(r)
        if how == 'eio' and locks: bad.append(f'left {locks}')
        if any('bgit' in x or 'blood' in x for x in locks): bad.append(f'left something of its own: {locks}')
        for x in locks: os.remove(f'{r}/.git/{x}')
        c, o = sh(r, 'git fsck --full 2>&1 | grep -v "^dangling\\|^notice"')
        if o.strip(): bad.append(f'fsck {o.strip()[:140]}')
        where, verb = WALKS[op]
        if now['refs'] != end['refs'] or os.path.exists(f'{r}/.git/{where}'):
            c, o = sh(r, f'if [ -e .git/sequencer ] && ! [ -s .git/sequencer/todo -a -s .git/sequencer/head ] || [ -e .git/rebase-merge ] && ! [ -s .git/rebase-merge/orig-head -a -s .git/rebase-merge/head-name -a -s .git/rebase-merge/onto ]; then "{program}" {verb} --quit; elif [ -e .git/{where} ]; then "{program}" {verb} --abort || {{ git reset -q --hard && git clean -fdq && "{program}" {verb} --abort; }}; fi; echo rc=$?')
            back = look(r)
            if not o.strip().endswith('rc=0'): bad.append(f'no way back: {o.strip()[:200]}')
            if back['HEAD'] != old['HEAD'] or back['refs'].get('refs/heads/main') not in (old['head'], end['head']): bad.append(f'after the way back HEAD is {back["HEAD"]} at {back["head"][:9]}')
            bad += [f'{k} is lost on the way back' for k in missing(r, old)]
        c, o = sh(r, 'git commit -q --allow-empty -m next')
        if c: bad.append(f'next git: {o.strip()[:140]}')
    except Exception as e:
        bad.append(f'{type(e).__name__} {e}')
    step = steps[n - 1] if n <= len(steps) else '?'
    shutil.rmtree(d, ignore_errors=True)
    return n, step.replace(d, ''), code, out.strip().replace(d, '')[:150], bad

def judge(op, how, n, end, program):
    if op in WALKS: return walked(op, how, n, end, program)
    d, r, old, code, out, steps = one(op, how, n, program)
    bad = []
    try:
        now = look(r)
        bad += [f'{k} is lost' for k in missing(r, old) if op != 'restore' and op != 'reset-hard']
        if now['head'] not in (old['head'], end['head']): bad.append(f'HEAD is {now["head"][:9] or "nothing"}')
        if how == 'eio' and code == 0 and 'error: update_ref failed for ref' not in out:
            for k in ('HEAD', 'head', 'refs', 'index', 'files', 'config'):
                if now[k] != end[k]: bad.append(f'said done but {k} is not what success leaves')
            for k in end['logs']:
                if now['logs'].get(k) != end['logs'][k]: bad.append(f'said done but log {k} is short')
        if how == 'eio' and code != 0 and op.startswith(('commit', 'amend', 'detached', 'first')) and now['head'] != old['head'] and 'repository has been updated' not in out and 'the commit was made as ' + now['head'] not in out: bad.append('said failed but the commit was made')
        for name, id in old['refs'].items():
            if name in end['refs'] and now['refs'].get(name) not in (id, end['refs'][name]): bad.append(f'{name} is {now["refs"].get(name)}')
            if name not in end['refs'] and 'rename' in op and name not in now['refs'] and not any(now['refs'].get(x) == id for x in end['refs'] if x not in old['refs'] or end['refs'][x] != old['refs'][x]) and op != 'rename-over': bad.append(f'{name} gone')
        if now['index'] not in (old['index'], end['index']): bad.append('index is neither old nor new')
        moves = op in MOVES
        if not moves and now['files'] != old['files']: bad.append('files changed')
        if moves:
            for k, v in now['files'].items():
                if v != old['files'].get(k) and not end['files'].get(k, b'\0').startswith(v): bad.append(f'{k} is neither old nor new')
        for line in old['config'].splitlines():
            if line not in now['config'].splitlines() and line in end['config'].splitlines(): bad.append(f'config lost {line.strip()}')
        have = {l for v in now['logs'].values() for l in v}
        for name, lines in old['logs'].items():
            if name in end['logs'] or 'rename' in op:
                target = [l for l in lines if l not in have and any(l in v for v in end['logs'].values())]
                if target: bad.append(f'log lines of {name} gone')
        locks = held(r)
        if how == 'eio' and locks: bad.append(f'left {locks}')
        if any('bgit' in x or 'blood' in x for x in locks): bad.append(f'left something of its own: {locks}')
        for x in locks: os.remove(f'{r}/.git/{x}')
        c, o = sh(r, f'"{program}" branch probe origin/main; echo rc=$?')
        if 'rc=0' not in o: bad.append(f'the next command: {o.strip()[:140]}')
        again = look(r)
        if again['head'] != now['head']: bad.append('the next command moved HEAD')
        c, o = sh(r, 'git fsck --full 2>&1 | grep -v "^dangling\\|^notice"')
        if o.strip(): bad.append(f'fsck {o.strip()[:140]}')
        if moves and op in ('pull', 'switch', 'reset-hard', 'merge-ff', 'merge', 'pick', 'revert') and now['head'] != end['head'] and how == 'kill':
            c, o = sh(r, f'"{program}" {OPS[op][1]} || {{ git checkout -qf && git clean -fdq && "{program}" {OPS[op][1]}; }}; echo rc=$?; git status --porcelain')
            if not o.strip().endswith('rc=0') or look(r)['files'] != end['files']: bad.append(f'{op} again: {o.strip()[-140:]}')
        c, o = sh(r, 'git commit -q --allow-empty -m next')
        if c: bad.append(f'next git: {o.strip()[:140]}')
    except Exception as e:
        bad.append(f'{type(e).__name__} {e}')
    step = steps[n - 1] if n <= len(steps) else '?'
    shutil.rmtree(d, ignore_errors=True)
    return n, step.replace(d, ''), code, out.strip().replace(d, '')[:150], bad

def every(op, how, program):
    d, r, old, code, out, steps = one(op, 'none', 0, program)
    end = look(r)
    shutil.rmtree(d)
    if code or not steps: return code or 'no steps', out, 0, []
    with ThreadPoolExecutor(6) as pool: got = list(pool.map(lambda n: judge(op, how, n, end, program), range(1, len(steps) + 1)))
    return code, out, len(got), [g for g in got if g[4]]

for op in OPS:
    if only and op not in only: continue
    print(f'== {op}')
    for how, program in (('kill', bgit), ('eio', bgit), ('kill', 'git')):
        code, out, steps, wrong = every(op, how, program)
        if program == 'git':
            print(f'   git, killed and held to the same rules: {len(wrong)} of {steps} steps not safe')
            continue
        if code: print(f'FAIL  {op}: rc {code} {out.strip()[:200]}')
        print(f'   {how}: {steps - len(wrong)} of {steps} steps safe')
        seen = {}
        for g in wrong: seen.setdefault('; '.join(re.sub(r'[0-9a-f]{12,}|_\d+|\d{4,}[-\w]*', '#', x) for x in g[4]), []).append(g)
        for what, gs in seen.items(): print(f'      {len(gs)}x at step {gs[0][0]} ({gs[0][1]}) rc={gs[0][2]} said "{gs[0][3]}"\n         {what[:600]}')
    sys.stdout.flush()
shutil.rmtree(Z, ignore_errors=True)
