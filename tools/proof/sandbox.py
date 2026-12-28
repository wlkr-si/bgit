import atexit
import itertools
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time

LINUX = sys.platform.startswith('linux')
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def processes():
    if LINUX:
        page = os.sysconf('SC_PAGE_SIZE') // 1024
        for name in os.listdir('/proc'):
            if not name.isdigit():
                continue
            try:
                with open(f'/proc/{name}/stat', 'rb') as f:
                    text = f.read()
            except OSError:
                continue
            rest = text[text.rindex(b')') + 2:].split()
            yield int(name), int(rest[2]), int(rest[21]) * page
    else:
        for line in subprocess.run(['ps', '-axo', 'pid=,pgid=,rss='], capture_output=True, text=True).stdout.splitlines():
            yield tuple(int(x) for x in line.split())


def inside(path, root):
    return path == root or path.startswith(root + os.sep)


def holders(root):
    found = {}
    if LINUX:
        for name in os.listdir('/proc'):
            if not name.isdigit():
                continue
            try:
                cwd = os.readlink(f'/proc/{name}/cwd')
                with open(f'/proc/{name}/cmdline', 'rb') as f:
                    words = f.read().replace(b'\0', b' ').decode(errors='replace')
            except OSError:
                continue
            if inside(cwd, root) or root + os.sep in words:
                found[int(name)] = words
    else:
        words = {}
        for line in subprocess.run(['ps', '-axo', 'pid=,command='], capture_output=True, text=True, errors='replace').stdout.splitlines():
            pid, _, command = line.strip().partition(' ')
            words[int(pid)] = command
            if root + os.sep in command:
                found[int(pid)] = command
        pid = 0
        listing = subprocess.run(['lsof', '-n', '-P', '-a', '-u', str(os.getuid()), '-d', 'cwd', '-Fpn'], capture_output=True, text=True, errors='replace').stdout
        for line in listing.splitlines():
            if line[:1] == 'p':
                pid = int(line[1:])
            elif line[:1] == 'n' and inside(line[1:], root):
                found[pid] = words.get(pid, '')
    found.pop(os.getpid(), None)
    return found


ORDINARY = re.compile(r'(index|config|description|packed-refs|shallow|[A-Z_]+|(info|hooks|logs|refs)/.*|worktrees/[^/]+/(index|gitdir|commondir|locked|config\.worktree|[A-Z_]+|(logs|refs)/.*)|objects/([0-9a-f]{2}/[0-9a-f]{38}|info/.*|pack/pack-[0-9a-f]{40}\.(pack|idx|rev|bitmap|mtimes)))$')
HELD = re.compile(r'(.*\.lock|gc\.pid|packed-refs\.new|logs/refs/\.tmp-renamed-log|objects/pack/pack-[0-9a-f]{40}\.keep)$')
DRAFTS = re.compile(r'(objects/([0-9a-f]{2}|pack|info)/tmp_\w+|objects/pack/\.tmp-.*|objects/pack/tmp_.*|objects/tmp_objdir-incoming-\w{6}(/.*)?|info/\w+_\w{6}|objects/info/\w+_\w{6})$')


class Sandbox:
    def __init__(self, name, bgit=None, memory=2.0, keep=False):
        program = os.path.abspath(bgit or os.environ.get('BGIT') or os.path.join(ROOT, 'build', 'bgit'))
        if not (os.path.isfile(program) and os.access(program, os.X_OK)):
            raise SystemExit(f'no bgit at {program}: run tools/check first, or pass --bgit')
        if not shutil.which('git'):
            raise SystemExit('git is needed beside bgit to check its work')
        self.keep = keep
        self.limit = int(memory * 1024 * 1024)
        self.root = os.path.realpath(tempfile.mkdtemp(prefix=f'bgit-{name}-'))
        above = self.root
        while os.path.dirname(above) != above:
            above = os.path.dirname(above)
            if os.path.exists(os.path.join(above, '.git')) or os.path.isfile(os.path.join(above, 'HEAD')) and os.path.isdir(os.path.join(above, 'objects')):
                os.rmdir(self.root)
                raise SystemExit(f'{above} is a Git repository above the temporary folder, and a faulty bgit could write to it: set TMPDIR to a folder with no repository above it')
        self.groups = {}
        self.lock = threading.Lock()
        self.numbers = itertools.count()
        self.closed = False
        for d in ('home', 'tmp', 'out', 'bin'):
            os.mkdir(os.path.join(self.root, d))
        self.bgit = os.path.join(self.root, 'bin', 'bgit')
        shutil.copy2(program, self.bgit)
        ssh = os.path.join(self.root, 'bin', 'ssh')
        with open(ssh, 'w') as f:
            f.write('#!/bin/sh\nshift\nexec sh -c "$*"\n')
        os.chmod(ssh, 0o755)
        kept = ('PATH', 'TERM', 'SYSTEMROOT')
        self.env = {k: v for k, v in os.environ.items() if k in kept}
        self.past_the_stand_in()
        self.env.update(
            HOME=os.path.join(self.root, 'home'),
            XDG_CONFIG_HOME=os.path.join(self.root, 'home', '.config'),
            TMPDIR=os.path.join(self.root, 'tmp'),
            LC_ALL='C.UTF-8',
            TZ='UTC-3',
            GIT_CONFIG_GLOBAL='/dev/null',
            GIT_CONFIG_NOSYSTEM='1',
            GIT_ATTR_NOSYSTEM='1',
            GIT_CEILING_DIRECTORIES=self.root,
            GIT_PAGER='cat',
            PAGER='cat',
            GIT_EDITOR='true',
            GIT_TERMINAL_PROMPT='0',
            GIT_SSH=ssh,
            GIT_SSH_VARIANT='simple',
            GIT_AUTHOR_NAME='A U Thor',
            GIT_AUTHOR_EMAIL='a@example.invalid',
            GIT_COMMITTER_NAME='C O Mitter',
            GIT_COMMITTER_EMAIL='c@example.invalid',
        )
        self.configure({'gc.auto': '0', 'maintenance.auto': 'false'})
        for s in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
            signal.signal(s, self.interrupted)
        atexit.register(self.close)
        threading.Thread(target=self.watch, daemon=True).start()

    def past_the_stand_in(self):
        if sys.platform != 'darwin' or shutil.which('git') != '/usr/bin/git':
            return
        found = subprocess.run(['/usr/bin/xcrun', '-f', 'git'], capture_output=True, text=True).stdout.strip()
        if not os.access(found, os.X_OK):
            return
        there = os.path.dirname(os.path.dirname(found))
        here = os.path.join(self.root, 'git')
        os.makedirs(os.path.join(here, 'bin'))
        for name in ['libexec', 'share'] + [os.path.join('bin', n) for n in os.listdir(os.path.join(there, 'bin')) if n == 'git' or n.startswith('git-')]:
            os.symlink(os.path.join(there, name), os.path.join(here, name))
        self.env['PATH'] = os.path.join(here, 'bin') + os.pathsep + self.env['PATH']

    def beside(self):
        self.groups = {}
        self.lock = threading.Lock()
        self.numbers = (f'{os.getpid()}-{n}' for n in itertools.count())
        threading.Thread(target=self.watch, daemon=True).start()

    def configure(self, settings):
        for k in [k for k in self.env if k.startswith('GIT_CONFIG_KEY_') or k.startswith('GIT_CONFIG_VALUE_')]:
            del self.env[k]
        self.env['GIT_CONFIG_COUNT'] = str(len(settings))
        for i, (k, v) in enumerate(settings.items()):
            self.env[f'GIT_CONFIG_KEY_{i}'] = k
            self.env[f'GIT_CONFIG_VALUE_{i}'] = v

    def interrupted(self, number, frame):
        raise SystemExit(128 + number)

    def watch(self):
        while not self.closed:
            time.sleep(0.2)
            with self.lock:
                watched = dict(self.groups)
            if not watched:
                continue
            used = {}
            for _, group, rss in processes():
                if group in watched:
                    used[group] = used.get(group, 0) + rss
            for group, total in used.items():
                if total > self.limit:
                    print(f'memory limit of {self.limit // 1024} MB passed, stopped: {watched[group]}', flush=True)
                    self.kill(group)

    def kill(self, group):
        try:
            os.killpg(group, signal.SIGKILL)
        except (ProcessLookupError, PermissionError):
            pass

    def spawn(self, args, cwd, env=None, **options):
        p = subprocess.Popen(args, cwd=cwd, env=env or self.env, start_new_session=True, **options)
        with self.lock:
            self.groups[p.pid] = ' '.join(str(a) for a in args)[:200]
        return p

    def finish(self, p):
        self.kill(p.pid)
        p.wait()
        with self.lock:
            self.groups.pop(p.pid, None)

    def run(self, args, cwd=None, env=None, timeout=300, merge=True, data=None):
        base = os.path.join(self.root, 'out', str(next(self.numbers)))
        with open(base + '.in', 'wb') as f:
            f.write(data or b'')
        with open(base + '.in', 'rb') as i, open(base, 'w+b') as o, open(base + '.err', 'w+b') as e:
            p = self.spawn(args, cwd or self.root, env, stdin=i, stdout=o, stderr=o if merge else e)
            try:
                code = p.wait(timeout)
            except subprocess.TimeoutExpired:
                code = 'timeout'
            finally:
                self.finish(p)
            o.seek(0)
            e.seek(0)
            out, err = o.read(), e.read()
        for name in (base, base + '.in', base + '.err'):
            os.remove(name)
        return code, out, err

    def close(self):
        if self.closed:
            return
        self.closed = True
        with self.lock:
            groups = list(self.groups)
        for group in groups:
            self.kill(group)
        for pid in holders(self.root):
            try:
                os.kill(pid, signal.SIGKILL)
            except (ProcessLookupError, PermissionError):
                pass
        if self.keep:
            print(f'kept {self.root}', flush=True)
            return
        for folder, dirs, _ in os.walk(self.root):
            for d in dirs:
                path = os.path.join(folder, d)
                if not os.path.islink(path):
                    try:
                        os.chmod(path, 0o700)
                    except OSError:
                        pass
        shutil.rmtree(self.root, ignore_errors=True)

    def git_version(self):
        return self.run(['git', '--version'])[1].decode().strip()
