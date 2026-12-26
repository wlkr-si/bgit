import os, sys, subprocess, shutil, signal, tempfile, time
B=os.path.abspath(sys.argv[1]); N=int(sys.argv[2]) if len(sys.argv)>2 else 20000
T=tempfile.mkdtemp(prefix='bgit-keeprace-')
def alone(d):
    while d!=os.path.dirname(d):
        d=os.path.dirname(d)
        if os.path.exists(d+'/.git') or os.path.isfile(d+'/HEAD') and os.path.isdir(d+'/objects'): sys.exit(f'{d} above the work folder is a repository: nothing was run; set TMPDIR somewhere else')
alone(os.path.realpath(T))
E=dict(os.environ, GIT_CONFIG_GLOBAL='/dev/null', GIT_CONFIG_NOSYSTEM='1', GIT_CEILING_DIRECTORIES=os.path.dirname(T), GIT_AUTHOR_NAME='A', GIT_AUTHOR_EMAIL='a@example.com', GIT_COMMITTER_NAME='A', GIT_COMMITTER_EMAIL='a@example.com', GIT_CONFIG_COUNT='2', GIT_CONFIG_KEY_0='gc.auto', GIT_CONFIG_VALUE_0='0', GIT_CONFIG_KEY_1='maintenance.auto', GIT_CONFIG_VALUE_1='false')
def run(a,cwd,**k): return subprocess.run(a,cwd=cwd,env=E,capture_output=True,text=True,**k)
def git(cwd,*a,**k):
    p=run(['git',*a],cwd,**k)
    if p.returncode: sys.exit(f'git {a} failed: {p.stderr}')
    return p.stdout
bad=0
for packed,what in ((True,['repack','-A','-d','-q']),(False,['repack','-A','-d','-q']),(False,['repack','-a','-d','-q','--unpack-unreachable=2.weeks.ago'])):
    r=T+'/r'; shutil.rmtree(r,ignore_errors=True); os.makedirs(r+'/src')
    git(r,'init','-q','-b','main'); open(r+'/f','w').write('one\n'); git(r,'add','f'); git(r,'commit','-qm','one')
    if packed: git(r,'repack','-adq')
    open(r+'/g','w').write('two\n'); git(r,'add','g'); git(r,'commit','-qm','two')
    for i in range(N): open(f'{r}/src/{i}','w').write(f'draft {i}\n')
    ids=git(r,'hash-object','-w','--stdin-paths',input=''.join(f'src/{i}\n' for i in range(N))).split()
    shutil.rmtree(r+'/src')
    packs=r+'/.git/objects/pack'
    dirs=sorted({f'{r}/.git/objects/{h[:2]}' for h in ids})
    def stamps(): return [os.stat(d).st_mtime_ns for d in dirs]
    was=stamps()
    p=subprocess.Popen([B,'gc'],cwd=r,env=E,stdout=subprocess.DEVNULL,stderr=subprocess.PIPE,text=True)
    seen=False
    while p.poll() is None:
        if stamps()!=was:
            os.kill(p.pid,signal.SIGSTOP); seen=True; break
    if not seen: sys.exit('bgit gc ended before it could be stopped; use a larger count')
    time.sleep(0.02)
    left=sum(os.path.exists(f'{r}/.git/objects/{h[:2]}/{h[2:]}') for h in ids)
    g=run(['git',*what],r)
    os.kill(p.pid,signal.SIGCONT); err=p.communicate()[1]
    out=run(['git','cat-file','--batch-check'],r,input=''.join(h+'\n' for h in ids)).stdout.splitlines()
    gone=sum(l.endswith('missing') for l in out)
    f=run(['git','fsck','--full'],r).returncode
    bad+=gone>0 or f!=0
    print(('ok   ' if not gone and not f else 'LOST '), 'git', ' '.join(what), 'with an older pack' if packed else 'with everything loose', f'run while bgit gc was in the middle of the deletions ({left} of {N} loose still there): git {g.returncode}, bgit {p.returncode} {err.strip()[:120]}, {gone} pieces gone, fsck {f}')
r=T+'/k'; os.makedirs(r+'/src')
git(r,'init','-q','-b','main'); open(r+'/f','w').write('one\n'); git(r,'add','f'); git(r,'commit','-qm','one')
for i in range(N): open(f'{r}/src/{i}','w').write(f'draft {i}\n')
ids=git(r,'hash-object','-w','--stdin-paths',input=''.join(f'src/{i}\n' for i in range(N))).split()
shutil.rmtree(r+'/src')
packs=r+'/.git/objects/pack'
dirs=sorted({f'{r}/.git/objects/{h[:2]}' for h in ids}); was=[os.stat(d).st_mtime_ns for d in dirs]
p=subprocess.Popen([B,'gc'],cwd=r,env=E,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
while p.poll() is None and [os.stat(d).st_mtime_ns for d in dirs]==was: pass
p.kill(); p.wait()
kept=[f for f in os.listdir(packs) if f.endswith('.keep')]
again=run([B,'gc'],r)
left=[f for f in os.listdir(packs) if f.endswith('.keep')]
out=run(['git','cat-file','--batch-check'],r,input=''.join(h+'\n' for h in ids)).stdout.splitlines()
gone=sum(l.endswith('missing') for l in out)
good=left==kept and not gone and again.returncode==0 and all(k in again.stderr for k in left if os.path.getsize(packs+'/'+k))
bad+=not good
print(('ok   ' if good else 'WRONG'), f'killed during the deletions: {len(kept)} .keep left, which the next bgit gc names and leaves alone, {gone} pieces gone, bgit {again.returncode} {again.stderr.strip()[:200]}')
shutil.rmtree(T)
sys.exit(1 if bad else 0)
