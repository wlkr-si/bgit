import os, sys, subprocess, shutil, signal, tempfile, time
B=os.path.abspath(sys.argv[1])
T=tempfile.mkdtemp(prefix='bgit-same-'); r=T+'/r'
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
def run(a,**k): return subprocess.run(a,cwd=r,env=E,capture_output=True,text=True,**k)
def git(*a,**k):
    p=run([real,*a],**k)
    if p.returncode: sys.exit(f'git {a}: {p.stderr}')
    return p.stdout
bad=0
for what in (['repack','-a','-d','-q'],['repack','-d','-l','-q','--cruft','--cruft-expiration=2.weeks.ago'],['repack','-A','-d','-q']):
    for attempt in range(20):
        shutil.rmtree(r,ignore_errors=True); os.makedirs(r); [os.path.exists(T+x) and os.remove(T+x) for x in ('/at','/go')]
        git('init','-q','-b','main')
        for i in range(30): open(f'{r}/f{i%7}','a').write(f'{i}\n'*20); git('add','-A'); git('commit','-qm',f'{i}')
        packs=r+'/.git/objects/pack'
        for turn in range(8):
            had={f for f in os.listdir(packs) if f.endswith('.pack')} if os.path.isdir(packs) else set()
            run([B,'gc','--all'])
            if had=={f for f in os.listdir(packs) if f.endswith('.pack')}: break
        spare=git('rev-parse','HEAD:f0')
        subprocess.run([real,'pack-objects','-q',packs+'/pack'],cwd=r,env=E,input=spare,text=True,stdout=subprocess.DEVNULL,check=True)
        ids=git('cat-file','--batch-all-objects','--batch-check=%(objectname)').split()
        was=[f for f in os.listdir(packs) if f.endswith('.pack')]
        g=subprocess.Popen([real,*what],cwd=r,env=dict(E,GIT_EXEC_PATH=T+'/exec'),stdout=subprocess.DEVNULL,stderr=subprocess.PIPE,text=True)
        for _ in range(500):
            if os.path.exists(T+'/at') or g.poll() is not None: break
            time.sleep(.01)
        if not os.path.exists(T+'/at'): sys.exit('git did not pause where expected')
        p=subprocess.Popen([B,'gc','--all'],cwd=r,env=E,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        held=False
        while p.poll() is None:
            if any(f.endswith('.keep') for f in os.listdir(packs)): os.kill(p.pid,signal.SIGSTOP); held=True; break
        open(T+'/go','w').close(); g.communicate()
        if held: os.kill(p.pid,signal.SIGCONT)
        said,err=p.communicate(); tidy='Already tidy' in said
        out=run([real,'cat-file','--batch-check=%(objectname)'],input=''.join(h+'\n' for h in ids)).stdout.splitlines()
        gone=sum(l.endswith('missing') for l in out); f=run([real,'fsck','--full']).returncode
        bad+=gone>0 or f!=0 or p.returncode not in (0, 1)
        print('ok   ' if not gone and not f else 'FAIL ', 'git', ' '.join(what), f'already under way while bgit gc --all wrote the same pack again (held at its .keep: {held}): git {g.returncode}, bgit {p.returncode} {err.strip()[:100]}, {gone} of {len(ids)} pieces gone, fsck {f}')
        if held or tidy or bad: break
    if not held and not tidy: bad+=1; print('FAIL bgit gc was never caught holding its .keep, and never said that nothing was left to pack')
shutil.rmtree(T)
sys.exit(1 if bad else 0)
