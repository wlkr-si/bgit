import os, sys, subprocess, shutil, signal, tempfile, time
B=os.path.abspath(sys.argv[1])
T=tempfile.mkdtemp(prefix='bgit-kept-'); r=T+'/r'
def alone(d):
    while d!=os.path.dirname(d):
        d=os.path.dirname(d)
        if os.path.exists(d+'/.git') or os.path.isfile(d+'/HEAD') and os.path.isdir(d+'/objects'): sys.exit(f'{d} above the work folder is a repository: nothing was run; set TMPDIR somewhere else')
alone(os.path.realpath(T))
E=dict(os.environ, GIT_CONFIG_GLOBAL='/dev/null', GIT_CONFIG_NOSYSTEM='1', GIT_CEILING_DIRECTORIES=T, GIT_AUTHOR_NAME='A', GIT_AUTHOR_EMAIL='a@example.com', GIT_COMMITTER_NAME='A', GIT_COMMITTER_EMAIL='a@example.com', GIT_CONFIG_COUNT='2', GIT_CONFIG_KEY_0='gc.auto', GIT_CONFIG_VALUE_0='0', GIT_CONFIG_KEY_1='maintenance.auto', GIT_CONFIG_VALUE_1='false')
real=shutil.which('git')
os.makedirs(T+'/exec')
open(T+'/exec/git','w').write(f'''#!/bin/sh
unset GIT_EXEC_PATH
if [ "$1" = pack-objects ]; then : > {T}/at; while [ ! -e {T}/go ]; do sleep 0.02; done; fi
exec {real} "$@"
''')
os.chmod(T+'/exec/git',0o755)
def run(a,cwd=r,**k): return subprocess.run(a,cwd=cwd,env=E,capture_output=True,text=True,**k)
def git(*a,cwd=r,**k):
    p=run([real,*a],cwd,**k)
    if p.returncode: sys.exit(f'git {a}: {p.stderr}')
    return p.stdout
packs=r+'/.git/objects/pack'
def keeps(d=packs): return [f for f in os.listdir(d) if f.endswith('.keep') or f.startswith('tmp_')]
bad=0
def say(good,what):
    global bad
    bad+=not good; print('ok   ' if good else 'WRONG', what)
def fresh(tag):
    for i in range(150): open(f'{r}/many/{i}','w').write(f'{tag} {i}\n')
def sound(): return run([real,'fsck','--full']).returncode==0
os.makedirs(r+'/many'); git('init','-q','-b','main'); fresh('a'); git('add','-A'); git('commit','-qm','one'); git('repack','-adq')
for name,cmd in (('add',['add','many']),('commit',['commit','-qm','two']),('commit -a',['commit','-qam','three'])):
    if name!='commit': fresh(name)
    p=run([B,*cmd]); say(p.returncode==0 and not keeps() and sound(), f'bgit {name} of 150 files leaves no .keep: exit {p.returncode} {keeps()}')
o=T+'/o'; git('clone','-q',r,o,cwd=T)
for i in range(150): open(f'{o}/many/{i}','w').write(f'there {i}\n')
git('commit','-qam','there',cwd=o); git('remote','add','o',o)
p=run([B,'fetch','o']); say(p.returncode==0 and not keeps() and sound(), f'bgit fetch leaves no .keep and no temporary pack: exit {p.returncode} {keeps()}')
p=run([B,'clone','-q','file://'+r,T+'/c'],T); say(p.returncode==0 and not keeps(T+'/c/.git/objects/pack'), f'bgit clone leaves none: exit {p.returncode} {p.stderr.strip()[:100]}')
hook=r+'/.git/hooks/pre-commit'
open(hook,'w').write(f'#!/bin/sh\nls -l /proc/$$/fd > {T}/fds 2>/dev/null\nls .git/objects/pack > {T}/during\nexit 1\n'); os.chmod(hook,0o755)
fresh('refused'); p=run([B,'commit','-qam','no']); os.remove(hook)
during=open(T+'/during').read(); fds=open(T+'/fds').read() if os.path.exists(T+'/fds') else ''
say(p.returncode!=0 and '.keep' in during and not keeps(), f'a commit -a that a hook refuses held its pack while the hook ran and let it go after: exit {p.returncode}')
say('.keep' not in fds and 'tmp_keep' not in fds, 'the hook did not inherit the lock on the .keep')
git('reset','-q')
fresh('killed')
p=subprocess.Popen([B,'add','many'],cwd=r,env=E,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
while p.poll() is None and not any(f.endswith('.keep') for f in os.listdir(packs)): pass
p.kill(); p.wait()
left=keeps()
if os.path.exists(r+'/.git/index.lock'): os.remove(r+'/.git/index.lock')
q=run([B,'add','many']); say(q.returncode==0 and keeps()==left and sound(), f'killed while holding: {len(left)} left behind, and the next bgit add works and leaves them alone: exit {q.returncode} {keeps()}')
q=run([B,'gc']); say(q.returncode==0 and all(k in q.stderr for k in left if k.endswith('.keep') and os.path.getsize(packs+'/'+k)) and sound(), f'bgit gc names them: exit {q.returncode} {q.stderr.strip()[:160]}')
for k in left:
    if os.path.exists(packs+'/'+k): os.remove(packs+'/'+k)
git('commit','-qm','after')
for what in (['repack','-a','-d','-q'],['repack','-A','-d','-q'],['repack','-d','-l','-q','--cruft','--cruft-expiration=2.weeks.ago']):
    git('repack','-adq'); fresh('twice '+' '.join(what)); run([B,'add','many']); git('reset','-q')
    for f in (T+'/at',T+'/go'):
        if os.path.exists(f): os.remove(f)
    g=subprocess.Popen([real,*what],cwd=r,env=dict(E,GIT_EXEC_PATH=T+'/exec'),stdout=subprocess.DEVNULL,stderr=subprocess.PIPE,text=True)
    for _ in range(1000):
        if os.path.exists(T+'/at') or g.poll() is not None: break
        time.sleep(.01)
    if not os.path.exists(T+'/at'): sys.exit('git did not pause where expected')
    a=run([B,'add','many'])
    open(T+'/go','w').close(); g.communicate()
    ids=git('ls-files','-s').split()[1::4]
    out=run([real,'cat-file','--batch-check=%(objectname)'],input=''.join(h+'\n' for h in ids)).stdout.splitlines()
    gone=sum(l.endswith('missing') for l in out)
    say(a.returncode==0 and g.returncode==0 and not gone and sound() and not keeps(), f'the same pack added again while git {" ".join(what[:3])} was under way: git {g.returncode}, bgit {a.returncode}, {gone} of {len(ids)} staged pieces gone')
    git('commit','-qm','twice')
shutil.rmtree(T)
print('wrong:',bad)
sys.exit(1 if bad else 0)
