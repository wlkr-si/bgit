import os, sys, subprocess, shutil, signal, tempfile, time, socket
B=os.path.abspath(sys.argv[1])
T=tempfile.mkdtemp(prefix='bgit-gclock-')
def alone(d):
    while d!=os.path.dirname(d):
        d=os.path.dirname(d)
        if os.path.exists(d+'/.git') or os.path.isfile(d+'/HEAD') and os.path.isdir(d+'/objects'): sys.exit(f'{d} above the work folder is a repository: nothing was run; set TMPDIR somewhere else')
alone(os.path.realpath(T))
E=dict(os.environ, GIT_CONFIG_GLOBAL='/dev/null', GIT_CONFIG_NOSYSTEM='1', GIT_CEILING_DIRECTORIES=os.path.dirname(T), GIT_AUTHOR_NAME='A', GIT_AUTHOR_EMAIL='a@example.com', GIT_COMMITTER_NAME='A', GIT_COMMITTER_EMAIL='a@example.com')
r=T+'/r'; os.makedirs(r+'/src'); G=r+'/.git'; P=G+'/gc.pid'
def run(a): return subprocess.run(a,cwd=r,env=E,capture_output=True,text=True)
def git(*a,**k): return subprocess.run(['git',*a],cwd=r,env=E,capture_output=True,text=True,check=True,**k).stdout
bad=0
def say(good,what):
    global bad
    bad+=not good; print('ok   ' if good else 'WRONG', what)
git('init','-q','-b','main'); open(r+'/f','w').write('one\n'); git('add','f'); git('commit','-qm','one')
def fill(n,tag):
    os.makedirs(r+'/src',exist_ok=True)
    for i in range(n): open(f'{r}/src/{i}','w').write(f'{tag} {i}\n')
    git('hash-object','-w','--stdin-paths',input=''.join(f'src/{i}\n' for i in range(n))); shutil.rmtree(r+'/src')
def during(tag):
    fill(20000,tag)
    p=subprocess.Popen([B,'gc'],cwd=r,env=E,stdout=subprocess.DEVNULL,stderr=subprocess.PIPE,text=True)
    while p.poll() is None and not os.path.exists(P): pass
    os.kill(p.pid,signal.SIGSTOP)
    return p
p=during('a')
words=open(P).read().split() if os.path.exists(P) else []
say(words==[str(p.pid),socket.gethostname()], f'gc.pid while bgit gc runs holds its process id and this machine: {len(words)} words')
g=run(['git','gc','-q']); say(g.returncode!=0 and 'gc is already running' in g.stderr, f'git gc stays away: exit {g.returncode}')
before=sorted(os.listdir(G+'/objects/pack'))
a=run(['git','-c','gc.auto=1','gc','--auto']); say(a.returncode==0 and sorted(os.listdir(G+'/objects/pack'))==before, f'git gc --auto stays away: exit {a.returncode}')
os.kill(p.pid,signal.SIGCONT); err=p.communicate()[1]
say(p.returncode==0 and not os.path.exists(P), f'bgit gc finishes and takes gc.pid away: exit {p.returncode} {err.strip()[:100]}')
p=during('b'); p.kill(); p.wait()
say(os.path.exists(P), 'killed partway: gc.pid is left behind')
g=run(['git','gc','-q']); say(g.returncode==0, f'git gc sees it is stale and runs: exit {g.returncode} {g.stderr.strip()[:100]}')
p=during('c'); p.kill(); p.wait()
again=run([B,'gc']); say(again.returncode==0 and not os.path.exists(P), f'the next bgit gc runs after a kill and leaves no gc.pid: exit {again.returncode} {again.stderr.strip()[:100]}')
sleeper=subprocess.Popen(['sleep','60'])
dead=subprocess.Popen(['true']); dead.wait()
for name,text,age,refuses in (('git gc running here',f'{sleeper.pid} {socket.gethostname()}',0,True),('a finished process here',f'{dead.pid} {socket.gethostname()}',0,False),('another machine',f'{dead.pid} elsewhere.example',0,True),('another machine, 13 hours ago',f'{dead.pid} elsewhere.example',13*3600,False),('words that are not a process',f'nonsense',0,False)):
    open(P,'w').write(text); t=time.time()-age; os.utime(P,(t,t))
    before=open(P).read()
    g=run([B,'gc','--all'])
    kept=os.path.exists(P) and open(P).read()==before
    say((g.returncode==3 and kept) if refuses else (g.returncode==0 and not os.path.exists(P)), f'{name}: bgit gc exit {g.returncode}')
    if os.path.exists(P): os.remove(P)
sleeper.kill()
open(G+'/objects/maintenance.lock','w').close()
g=run([B,'gc']); say(g.returncode==0 and not os.path.exists(P) and os.path.exists(G+'/objects/maintenance.lock'), f'maintenance.lock is there, which git gc does not look at: bgit gc exit {g.returncode}'); os.remove(G+'/objects/maintenance.lock')
open(G+'/gc.pid.lock','w').close()
g=run([B,'gc']); say(g.returncode==3 and os.path.exists(G+'/gc.pid.lock'), f'gc.pid.lock held by someone: bgit gc exit {g.returncode}'); os.remove(G+'/gc.pid.lock')
fill(5,'d'); os.chmod(G+'/objects/pack',0o500)
g=run([B,'gc']); os.chmod(G+'/objects/pack',0o700)
say(g.returncode!=0 and not os.path.exists(P), f'a pack folder that cannot be written: bgit gc exit {g.returncode}, gc.pid taken away')
f=run(['git','fsck','--full']); say(f.returncode==0, 'fsck')
shutil.rmtree(T)
sys.exit(1 if bad else 0)
