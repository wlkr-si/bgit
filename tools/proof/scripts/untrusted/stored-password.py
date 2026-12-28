import base64
import http.server
import os
import shutil
import subprocess
import sys
import tempfile
import threading

BGIT = sys.argv[1]
T = os.path.realpath(tempfile.mkdtemp(prefix='bgit-stored-', dir=os.environ.get('PROOF_DIR')))
ASKED = T + '/asked'
if subprocess.run(['git', 'rev-parse', '--git-dir'], cwd=T, capture_output=True).returncode == 0:
    raise SystemExit(f'stopped: there is a repository above {T}')
ENV = {k: v for k, v in os.environ.items() if not k.startswith('GIT_CONFIG_') and k.lower() not in ('http_proxy', 'all_proxy')}
ENV.update(HOME=T + '/home', GIT_CONFIG_NOSYSTEM='1', GIT_CONFIG_GLOBAL=T + '/home/.gitconfig', GIT_CEILING_DIRECTORIES=T, GIT_TERMINAL_PROMPT='0')
ENV.update({f'GIT_{who}_{what}': f'{who.lower()}@example.invalid' for who in ('AUTHOR', 'COMMITTER') for what in ('NAME', 'EMAIL')})
for name in ('GIT_ASKPASS', 'SSH_ASKPASS'):
    ENV.pop(name, None)
seen = []
target = ['']
bad = 0


def git(*args, cwd=T):
    subprocess.run(['git', *args], cwd=cwd, env=ENV, check=True, capture_output=True)


class Server(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def answer(self, code, headers, body=b''):
        self.send_response(code)
        for key, value in headers:
            self.send_header(key, value)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def go(self):
        body = self.rfile.read(int(self.headers.get('Content-Length') or 0))
        said = self.headers.get('Authorization') or self.headers.get('Proxy-Authorization')
        who = base64.b64decode(said.split()[1]).decode() if said else ''
        if who:
            seen.append((self.server.name, who))
        if self.path.startswith('/go/'):
            return self.answer(302, [('Location', target[0] + self.path[3:])])
        if not who or who.endswith(':'):
            return self.answer(401, [('WWW-Authenticate', 'Basic realm="x"')])
        path, _, query = self.path.partition('?')
        env = dict(ENV, GIT_PROJECT_ROOT=T, GIT_HTTP_EXPORT_ALL='1', REQUEST_METHOD=self.command, PATH_INFO=path, QUERY_STRING=query, CONTENT_TYPE=self.headers.get('Content-Type', ''), CONTENT_LENGTH=str(len(body)), GIT_PROTOCOL=self.headers.get('Git-Protocol', ''))
        head, _, rest = subprocess.run(['git', 'http-backend'], input=body, env=env, capture_output=True).stdout.partition(b'\r\n\r\n')
        lines = [line.split(': ', 1) for line in head.decode().split('\r\n') if ': ' in line]
        self.answer(next((int(v.split()[0]) for k, v in lines if k == 'Status'), 200), [(k, v) for k, v in lines if k != 'Status'], rest)

    do_GET = do_POST = go


def serve(name):
    s = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Server)
    s.name = name
    threading.Thread(target=s.serve_forever, daemon=True).start()
    return s.server_address[1]


def helper(name, text):
    with open(f'{T}/{name}.txt', 'wb') as f:
        f.write(text)
    with open(f'{T}/{name}', 'w') as f:
        f.write(f'#!/bin/sh\n{{ echo "[$1]"; cat; }} >>{ASKED}\n[ "$1" = get ] && cat {T}/{name}.txt\nexit 0\n')
    os.chmod(f'{T}/{name}', 0o755)
    return f'credential.helper={T}/{name}'


def run(program, words, settings, cwd):
    seen.clear()
    open(ASKED, 'w').close()
    with open(T + '/home/.git-credentials', 'w') as f:
        f.write('http://victim:made-up-secret@bank.example\nhttp://victim:made-up-nowhere@\n')
    args = [a for one in settings for a in ('-c', one)]
    r = subprocess.run([program, *args, *words], cwd=cwd, env=ENV, capture_output=True, timeout=60)
    with open(ASKED, 'rb') as f:
        return r.returncode, r.stderr.decode(errors='replace'), f.read(), list(seen)


def judge(name, words, settings, same=False, only=None, cwd=None, before=None):
    global bad
    ends = []
    for program in ('git', BGIT):
        shutil.rmtree(T + '/w', ignore_errors=True)
        os.makedirs(T + '/w')
        if before:
            before()
        ends.append(run(program, words, settings, cwd or T + '/w'))
    code, said, asked, given = ends[1]
    wrong = []
    for one in asked.split(b'[')[1:]:
        lines = one.split(b'\n')[1:]
        keys = [line.split(b'=')[0] for line in lines if line]
        if len(set(keys)) != len(keys) or any(k not in (b'protocol', b'host', b'path', b'username', b'password') for k in keys):
            wrong.append(f'a helper was asked {one!r}')
        if b'host=' in lines or b'\0' in one or b'\r' in one:
            wrong.append(f'a helper was asked {one!r}')
    for server, who in given:
        if 'made-up' in who or (only and server != only):
            wrong.append(f'server {server} was given {who!r}')
    if same and (ends[0][:2] != ends[1][:2] or asked):
        wrong.append(f'git ends {ends[0][:2]}, bgit {ends[1][:2]} after asking {asked!r}')
    bad += bool(wrong)
    print(f'{"FAIL" if wrong else "ok"} {name}{": " if wrong else ""}{"; ".join(wrong)}')


os.makedirs(T + '/home')
git('init', '-q', '-b', 'main', 'r.git')
git('commit', '-q', '--allow-empty', '-m', 'one', cwd=T + '/r.git')
A, B = serve('A'), serve('B')
a, b = f'127.0.0.1:{A}', f'127.0.0.1:{B}'
STORE = [helper('log', b''), 'credential.helper=store']
LINE = 'victim%0ahost=bank.example%0aa=b'


def clone(name, url, settings=(), **more):
    judge(name, ['clone', '-q', url, 'out'], [*STORE, *settings], **more)


clone('a line break in the name', f'http://{LINE}@{a}/r.git', same=True)
clone('a line break in the name, written %0A', f'http://x%0Ahost=bank.example@{a}/r.git', same=True)
clone('a second protocol', f'http://x%0aprotocol=https%0ahost=bank.example@{a}/r.git', same=True)
clone('a line break in the password', f'http://x:p%0ahost=bank.example@{a}/r.git', same=True)
clone('a line break in the path', f'http://{a}/r%0ahost=bank.example/r.git', same=True)
clone('a line break in the path that is sent', f'http://{a}/r%0ahost=bank.example/r.git', ['credential.useHttpPath=true'], same=True)
clone('a line break in the host', f'http://127.0.0.1%0ahost=bank.example:{A}/r.git')
clone('a zero byte in the name', f'http://x%00y@{a}/r.git')
clone('a name in the settings', f'http://{a}/r.git', ['credential.username=x\nhost=bank.example'])
clone('a carriage return in the name', f'http://x%0dhost=bank.example@{a}/r.git')
clone('a carriage return in the path that is sent', f'http://{a}/a%0db/r.git', ['credential.useHttpPath=true'])
for name, text in [('name', b'username=a\rhost=bank.example\n'), ('password', b'username=a\npassword=p\rhost=bank.example\n')]:
    judge(f'a carriage return in the {name} another helper gave', ['clone', '-q', f'http://{a}/r.git', 'out'], [helper('cr-' + name, text), *STORE])
judge('a zero byte in the name another helper gave', ['clone', '-q', f'http://{a}/r.git', 'out'], [helper('zero', b'username=a\0b\n'), *STORE])
judge('a zero byte in the password another helper gave', ['clone', '-q', f'http://{a}/r.git', 'out'], [helper('zero', b'username=a\npassword=p\0q\n'), *STORE])
clone('a name for the proxy', f'http://{a}/r.git', [f'http.proxy=http://{LINE}@{b}'], same=True)
clone('an option for curl', f'http://{a}/r.git', [f'http.proxy=http://x%0aurl=http:%2f%2f{b}%2fr.git%0a:p@{b}'], same=True)
clone('no host', 'http:///r.git')
clone('no host but a name', 'http://victim@/r.git')
clone('no host for the proxy', f'http://{a}/r.git', ['http.proxy=http://victim@'])
WILD = [helper('wild', b'username=u\npassword=made-up-wild\n').replace('credential.', 'credential.http://*.bank.example.', 1)]
for mark in '?#':
    clone(f'a {mark} before the name of another host', f'http://{a}{mark}.bank.example/r.git')
    clone(f'a {mark} after an address', f'http://2130706433:{A}{mark}.bank.example/r.git', [*WILD, 'http.userAgent=x'])
    clone(f'a {mark} before an @', f'http://{a}{mark}@bank.example/r.git')


def moved(name, to, url, settings=(), only=None, netrc=False, same=False):
    def before():
        target[0] = to
        if netrc:
            with open(T + '/home/.netrc', 'w') as f:
                f.write('machine 127.0.0.1 login me password hush\n')
    for how, extra in (('', []), (', with curl', ['http.userAgent=x'])):
        clone(name + how, url, [*settings, *extra], before=before, only=only, same=same)
    if netrc:
        os.remove(T + '/home/.netrc')


moved('sent on to a name with a line break', f'http://{LINE}@{b}', f'http://{a}/go/r.git')
moved('sent on to a path with a line break', f'http://{b}/r%0ahost=bank.example', f'http://{a}/go/r.git', ['credential.useHttpPath=true'])
moved('sent on, with a password in the address', f'http://{b}', f'http://me:hush@{a}/go/r.git', only='A')
moved('sent on, with a password in .netrc', f'http://localhost:{B}', f'http://{a}/go/r.git', only='A', netrc=True)


def module():
    git('init', '-q', 'w/sup')
    with open(T + '/w/sup/.gitmodules', 'w') as f:
        f.write(f'[submodule "s"]\n\tpath = s\n\turl = http://{LINE}@{a}/r.git\n')
    git('add', '.gitmodules', cwd=T + '/w/sup')
    git('update-index', '--add', '--cacheinfo', '160000,' + '1' * 40 + ',s', cwd=T + '/w/sup')
    git('commit', '-qm', 'x', cwd=T + '/w/sup')


def remote():
    git('init', '-q', '-b', 'main', 'w/c')
    git('config', 'remote.origin.url', f'http://{LINE}@{a}/r.git', cwd=T + '/w/c')
    git('config', 'remote.origin.fetch', '+refs/heads/*:refs/remotes/origin/*', cwd=T + '/w/c')
    git('commit', '-q', '--allow-empty', '-m', 'x', cwd=T + '/w/c')


judge('.gitmodules', ['clone', '-q', '--recurse-submodules', 'sup', 'got'], STORE, same=True, before=module)
for words in (['fetch'], ['pull', 'origin', 'main'], ['push', 'origin', 'main:x'], ['remote', 'show', 'origin'], ['remote', 'update'], ['remote', 'prune', 'origin'], ['remote', 'set-head', 'origin', '-a']):
    judge('the settings of a remote, ' + ' '.join(words), words, STORE, same=True, cwd=T + '/w/c', before=remote)
shutil.rmtree(T, ignore_errors=True)
sys.exit(1 if bad else 0)
