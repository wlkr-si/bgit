import os, sys, subprocess, shutil, tempfile
B=os.path.abspath(sys.argv[1])
T=tempfile.mkdtemp(prefix='bgit-kinds-')
def alone(d):
    while d!=os.path.dirname(d):
        d=os.path.dirname(d)
        if os.path.exists(d+'/.git') or os.path.isfile(d+'/HEAD') and os.path.isdir(d+'/objects'): sys.exit(f'{d} above the work folder is a repository: nothing was run; set TMPDIR somewhere else')
alone(os.path.realpath(T))
E=dict(os.environ, GIT_CONFIG_GLOBAL='/dev/null', GIT_CONFIG_NOSYSTEM='1', GIT_CEILING_DIRECTORIES=os.path.dirname(T), GIT_AUTHOR_NAME='A', GIT_AUTHOR_EMAIL='a@example.com', GIT_COMMITTER_NAME='A', GIT_COMMITTER_EMAIL='a@example.com', GIT_CONFIG_COUNT='2', GIT_CONFIG_KEY_0='gc.auto', GIT_CONFIG_VALUE_0='0', GIT_CONFIG_KEY_1='maintenance.auto', GIT_CONFIG_VALUE_1='false')
def run(a,cwd,**k): return subprocess.run(a,cwd=cwd,env=E,capture_output=True,text=True,**k)
def git(cwd,*a,**k):
    p=run(['git',*a],cwd,**k)
    if p.returncode: sys.exit(f'git {a} in {cwd} failed: {p.stderr}')
    return p.stdout
def make(d,n=6,tag=''):
    os.makedirs(d,exist_ok=True)
    if not os.path.exists(d+'/.git'): git(d,'init','-q','-b','main')
    for i in range(n):
        open(d+'/f','a').write(f'{tag}{i} '+'x'*60+'\n'); open(f'{d}/g{i}','w').write(f'{tag}{i}\n'); git(d,'add','-A'); git(d,'commit','-qm',f'{tag}{i}')
def everything(d): return set(git(d,'cat-file','--batch-all-objects','--batch-check=%(objectname)').split())
def missing(d,ids):
    p=run(['git','cat-file','--batch-check=%(objectname)'],d,input=''.join(i+'\n' for i in ids))
    return sum(l.endswith('missing') for l in p.stdout.splitlines())
def files(d):
    out={}
    for r,ds,fs in os.walk(d):
        for f in fs:
            p=os.path.join(r,f)
            if f!='bgit.lock' and not f.startswith('bgit-draft-') and not f.endswith('.rev'): out[os.path.relpath(p,d)]=open(p,'rb').read()
    return out
def gitdir(d): return d+'/.git' if os.path.isdir(d+'/.git') else d
def sound(d):
    f=run(['git','fsck','--full'],d)
    g=run(['git','commit-graph','verify'],d)
    return f.returncode==0 and 'missing' not in f.stdout and 'error' not in f.stderr and g.returncode==0
bad=0
def check(name,d,others=(),refused=False,at=None,args=('--all',)):
    global bad
    before={x:everything(x) for x in (d,*others)}; log=git(d,'log','--all','--oneline','--stat'); state=files(gitdir(d))
    p=run([B,'gc',*args],at or d)
    lost=sum(missing(x,ids) for x,ids in before.items())
    ok=not lost and all(sound(x) for x in (d,*others)) and git(d,'log','--all','--oneline','--stat')==log
    if refused: ok=ok and p.returncode!=0 and files(gitdir(d))==state
    else: ok=ok and p.returncode==0
    bad+=not ok
    print('ok   ' if ok else 'WRONG', f'{name}: exit {p.returncode}, {lost} pieces gone', p.stderr.replace(T,'').strip()[:130])
r=T+'/worktree'; make(r); git(r,'worktree','add','-qb','side',T+'/wt'); open(T+'/wt/w','w').write('side\n'); git(T+'/wt','add','w'); git(T+'/wt','commit','-qm','side')
git(T+'/wt','checkout','-q','--detach'); open(T+'/wt/w','a').write('detached\n'); git(T+'/wt','commit','-qam','detached only here'); detached=git(T+'/wt','rev-parse','HEAD').strip()
open(T+'/wt/staged','w').write('staged only\n'); git(T+'/wt','add','staged'); staged=git(T+'/wt','rev-parse',':staged').strip()
check('run from a linked worktree',r,at=T+'/wt')
ok=not missing(r,[detached,staged]); bad+=not ok; print('ok   ' if ok else 'WRONG', 'its detached commit and staged file are there')
a=T+'/lender'; make(a); git(a,'repack','-adq'); b=T+'/borrower'; git(T,'clone','-q','--shared',a,b); make(b,3,'b')
check('a repository others borrow from',a,others=(b,))
check('a repository that borrows',b,others=(a,),refused=True,args=())
make(a,2,'later'); b2=T+'/borrower2'; git(T,'clone','-q','--shared',a,b2)
open(b2+'/.git/objects/info/alternates','w').write('../../../lender/.git/objects\n')
check('a borrower with nothing of its own, by a relative path',b2,others=(a,))
r=T+'/kept'; make(r); git(r,'repack','-adq'); pk=[f for f in os.listdir(r+'/.git/objects/pack') if f.endswith('.pack')][0]; open(r+'/.git/objects/pack/'+pk[:-5]+'.keep','w').write('mine\n'); make(r,4,'more')
check('a kept pack',r)
ok=os.path.exists(r+'/.git/objects/pack/'+pk) and open(r+'/.git/objects/pack/'+pk[:-5]+'.keep').read()=='mine\n'; bad+=not ok; print('ok   ' if ok else 'WRONG','the kept pack and its note are untouched')
src=T+'/src'; make(src); git(src,'config','uploadpack.allowfilter','true'); r=T+'/partial'; git(T,'clone','-q','--filter=blob:none','--no-checkout','file://'+src,r)
p=run([B,'gc'],r); ok=p.returncode!=0; bad+=not ok; print('ok   ' if ok else 'WRONG', f'a partial clone: exit {p.returncode}', p.stderr.replace(T,'').strip()[:100])
r=T+'/midx'; make(r); git(r,'repack','-dq'); make(r,4,'b'); git(r,'repack','-dq'); git(r,'multi-pack-index','write','--bitmap')
check('a multi-pack-index with a bitmap',r)
left=os.listdir(r+'/.git/objects/pack'); ok=not any(f.startswith('multi') for f in left); bad+=not ok; print('ok   ' if ok else 'WRONG','no stale multi-pack-index is left')
r=T+'/cruft'; make(r); open(T+'/u','w').write('unreachable\n'); u=git(r,'hash-object','-w',T+'/u').strip(); git(r,'gc','-q'); make(r,3,'b')
ok=any(f.endswith('.mtimes') for f in os.listdir(r+'/.git/objects/pack'))
check(f'a cruft pack (present: {ok})',r)
ok=not missing(r,[u]); git(r,'gc','-q'); ok=ok and not missing(r,[u]); bad+=not ok; print('ok   ' if ok else 'WRONG','the unreachable piece is there, after git gc too')
r=T+'/bitmap'; make(r); git(r,'repack','-adbq'); make(r,3,'b'); git(r,'repack','-dq')
check('a pack with a bitmap',r)
r=T+'/graph'; make(r); git(r,'commit-graph','write','--reachable','--split'); make(r,4,'b'); git(r,'commit-graph','write','--reachable','--split=no-merge')
git(r,'checkout','-qb','other','HEAD~3'); make(r,3,'o'); git(r,'merge','-q','--no-edit','-s','ours','main')
check('a split commit-graph',r)
make(r,2,'after'); check('a commit-graph bgit wrote, with later history',r)
r=T+'/shallow'; git(T,'clone','-q','--depth','3','file://'+src,r); make(r,2,'s'); check('a shallow clone',r)
r=T+'/replace'; make(r); git(r,'replace','HEAD~2','HEAD~4'); check('a replaced commit, refused',r,refused=True)
r=T+'/bare'; git(T,'clone','-q','--bare','--no-local',src,r); check('a bare repository',r)
r=T+'/linked-packs'; make(r); git(r,'repack','-adq'); make(r,3,'b'); os.rename(r+'/.git/objects/pack',T+'/elsewhere'); os.symlink(T+'/elsewhere',r+'/.git/objects/pack')
check('a pack folder that is a link',r)
r=T+'/readonly'; make(r); git(r,'repack','-adq'); make(r,3,'b'); os.chmod(r+'/.git/objects/pack',0o500)
check('a pack folder that cannot be written',r,refused=True); os.chmod(r+'/.git/objects/pack',0o700)
r=T+'/reftable'
if run(['git','init','-q','-b','main','--ref-format=reftable',r],T).returncode==0:
    make(r); git(r,'repack','-adq'); make(r,3,'b'); before=everything(r); log=git(r,'log','--oneline'); state=files(r+'/.git'); p=run([B,'gc'],r)
    ok=p.returncode!=0 and files(r+'/.git')==state and not missing(r,before) and git(r,'log','--oneline')==log; bad+=not ok; print('ok   ' if ok else 'WRONG', f'a reftable repository: exit {p.returncode}', p.stderr.replace(T,'').strip()[:100])
r=T+'/sha256'; run(['git','init','-q','-b','main','--object-format=sha256',r],T); make(r)
git(r,'repack','-adq'); make(r,3,'b'); before=files(r+'/.git'); p=run([B,'gc'],r); ok=p.returncode!=0 and files(r+'/.git')==before; bad+=not ok; print('ok   ' if ok else 'WRONG', f'a sha256 repository: exit {p.returncode}', p.stderr.replace(T,'').strip()[:100])
for x in (T+'/readonly',): os.chmod(x+'/.git/objects/pack',0o700)
shutil.rmtree(T)
print('wrong:',bad)
sys.exit(1 if bad else 0)
