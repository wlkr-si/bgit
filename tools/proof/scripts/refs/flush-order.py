#!/usr/bin/env python3
import os, shutil, signal, socket, subprocess, sys, tempfile, time

bgit = os.path.abspath(os.environ['BGIT'])
here = os.path.dirname(os.path.abspath(__file__))
top = os.path.realpath(tempfile.mkdtemp(prefix='bgit-order.'))
env = dict(os.environ, HOME=top, GIT_CEILING_DIRECTORIES=top, GIT_CONFIG_GLOBAL='/dev/null', GIT_CONFIG_NOSYSTEM='1', LC_ALL='C',
           GIT_AUTHOR_NAME='a', GIT_AUTHOR_EMAIL='a@example.com', GIT_COMMITTER_NAME='a', GIT_COMMITTER_EMAIL='a@example.com')
if subprocess.run(['git', '-C', top, 'rev-parse', '--git-dir'], env=env, capture_output=True).returncode == 0:
    sys.exit('refusing to run inside a repository')
shim, log, served = top + '/fault.so', top + '/log', top + '/served'
subprocess.run(['cc', '-shared', '-fPIC', '-o', shim, here + '/../../faults/fault.c', '-ldl'], check=True)
bad = 0


def git(where, *args, extra=None, fine=True):
    p = subprocess.run(['git', *args], cwd=where, env={**env, **(extra or {})}, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    if fine and p.returncode:
        sys.exit(p.stdout.decode())
    return p.returncode, p.stdout.decode(errors='replace').strip()


def say(good, what, more=''):
    global bad
    print(('ok ' if good else 'FAIL ') + what + ('' if good else ': ' + more), flush=True)
    bad |= not good


def watched(name=''):
    if os.path.exists(log):
        os.remove(log)
    return {'LD_PRELOAD': shim, 'FAULT_PROG': os.path.basename(bgit), 'FAULT_LOG': log, **({'FAULT_NAME': name} if name else {})}


def calls():
    return [(w[1], w[3] if w[1].startswith('rename') else w[2]) for w in (l.rstrip('\n').split(' ') for l in open(log)) if len(w) > 3]


def flushed(seen, path):
    return [i for i, (what, at) in enumerate(seen) if 'sync' in what and at == path]


def moved(seen, start):
    return [(i, at) for i, (what, at) in enumerate(seen) if what.startswith('rename') and at.startswith(start) and not at.endswith('.lock')]


src = top + '/src'
git(top, 'init', '-q', '-b', 'main', src)
git(src, 'commit', '-q', '--allow-empty', '-m', 'one')
git(src, 'branch', 'before')
git(src, 'commit', '-q', '--allow-empty', '-m', 'two')
names = [f'{d}/b{i:02}' for d in ('one', 'two') for i in range(10)]
for n in names:
    git(src, 'branch', n)
git(src, 'branch', 'zz')

for what, spot in (('a history', 'logs/refs/heads/one/b05'), ('a folder of histories', 'logs/refs/heads/one'), ('a folder of branches', 'refs/heads/one')):
    far = top + '/far.git'
    shutil.rmtree(far, ignore_errors=True)
    git(top, 'init', '-q', '--bare', '-b', 'main', far)
    git(far, 'config', 'core.logAllRefUpdates', 'always')
    git(far, 'config', 'receive.autogc', 'false')
    code, out = git(src, 'push', '--receive-pack=' + bgit + ' receive-pack', far, *names, extra=watched(f'sync {far}/{spot} '), fine=False)
    seen = calls()
    came = moved(seen, far + '/refs/heads/')
    lost = [f'{far}/{base}/{d}' for base in ('refs/heads', 'logs/refs/heads') for d in ('one', 'two') if not any(i > max(k for k, at in came if f'/{d}/' in at) for i in flushed(seen, f'{far}/{base}/{d}'))]
    lost += [n for n in names if not flushed(seen, f'{far}/logs/refs/heads/{n}')]
    title = f'the flush of {what} is refused: '
    say(len(came) == 20 and bool(flushed(seen, f'{far}/{spot}')), title + 'it was met, after 20 names had moved', str(len(came)))
    say(not lost, title + 'every history and every folder is flushed all the same', ', '.join(lost))
    say('warning: ' in out, title + 'the one who pushes is told', out)

os.mkdir(served)
far = served + '/far.git'
kept = far + '/refs/kept/heads/zz'
for what, name in (('all goes well', ''), ('the flush of the kept version is refused', f'sync {kept} ')):
    shutil.rmtree(far, ignore_errors=True)
    git(top, 'init', '-q', '--bare', '-b', 'main', far)
    git(src, 'push', '-q', far, 'before:refs/heads/zz')
    old = git(far, 'rev-parse', 'refs/heads/zz')[1]
    git(src, 'checkout', '-q', '--orphan', 'other' + str(len(name)))
    git(src, 'commit', '-q', '--allow-empty', '-m', 'other')
    with socket.socket() as s:
        s.bind(('127.0.0.1', 0))
        port = s.getsockname()[1]
    server = subprocess.Popen([bgit, 'serve', '--root', served, '--listen', f'127.0.0.1:{port}'], env={**env, **watched(name)}, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    for _ in range(100):
        try:
            socket.create_connection(('127.0.0.1', port), 1).close()
            break
        except OSError:
            time.sleep(.1)
    code, out = git(src, 'push', f'http://127.0.0.1:{port}/far.git', '+HEAD:refs/heads/zz', *names, fine=False)
    os.killpg(server.pid, signal.SIGKILL)
    server.wait()
    seen = calls()
    now = git(far, 'rev-parse', 'refs/heads/zz')[1]
    keeps = [i for i, _ in moved(seen, kept + '/')]
    over = [i for i, at in moved(seen, far + '/refs/heads/zz') if at == far + '/refs/heads/zz']
    title = f'a forced push among 21, {what}: '
    if name:
        say(bool(flushed(seen, kept)) and now == old and not over, title + 'the branch is left as it was', out)
        say('! [remote rejected]' in out, title + 'and the push of it is rejected', out)
    else:
        say(code == 0 and now != old and len(keeps) == 1 and any(keeps[0] < i < over[0] for i in flushed(seen, kept)), title + 'the kept version is flushed before the branch is written over', out)
        say(git(far, 'for-each-ref', '--format=%(objectname)', 'refs/kept')[1] == old, title + 'and it is the old one')
    say(not git(far, 'fsck', '--full', fine=False)[0], title + 'git fsck')

shutil.rmtree(top)
sys.exit(bad)
