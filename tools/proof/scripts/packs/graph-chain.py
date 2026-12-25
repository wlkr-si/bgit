import os, sys, subprocess, shutil, signal, tempfile, time
B=os.path.abspath(sys.argv[1])
T=tempfile.mkdtemp(prefix='bgit-chain-'); r=T+'/r'
def alone(d):
    while d!=os.path.dirname(d):
        d=os.path.dirname(d)
        if os.path.exists(d+'/.git') or os.path.isfile(d+'/HEAD') and os.path.isdir(d+'/objects'): sys.exit(f'{d} above the work folder is a repository: nothing was run; set TMPDIR somewhere else')
alone(os.path.realpath(T))
E=dict(os.environ, GIT_CONFIG_GLOBAL='/dev/null', GIT_CONFIG_NOSYSTEM='1', GIT_CEILING_DIRECTORIES=T, GIT_AUTHOR_NAME='A', GIT_AUTHOR_EMAIL='a@example.com', GIT_COMMITTER_NAME='A', GIT_COMMITTER_EMAIL='a@example.com', GIT_CONFIG_COUNT='2', GIT_CONFIG_KEY_0='gc.auto', GIT_CONFIG_VALUE_0='0', GIT_CONFIG_KEY_1='maintenance.auto', GIT_CONFIG_VALUE_1='false')
os.makedirs(r)
def run(a): return subprocess.run(a,cwd=r,env=E,capture_output=True,text=True)
def git(*a):
    p=run(['git',*a])
    if p.returncode: sys.exit(f'git {a}: {p.stderr}')
    return p.stdout
bad=0
def say(good,what):
    global bad
    bad+=not good; print('ok   ' if good else 'WRONG', what)
git('init','-q','-b','main')
def more(tag):
    for i in range(5): open(f'{r}/f{i}','a').write(f'{tag} {i}\n'); git('add','-A'); git('commit','-qm',f'{tag}{i}')
more('a'); info=r+'/.git/objects/info'; os.makedirs(info+'/commit-graphs')
lock=info+'/commit-graphs/commit-graph-chain.lock'; open(lock,'w').close()
p=run([B,'gc','--all']); say(p.returncode==0 and os.path.exists(lock) and not os.path.exists(info+'/commit-graph'), f'while git holds the chain lock, gc leaves the commit-graph alone and tidies: exit {p.returncode} {p.stderr.strip()[:100]}')
os.remove(lock); more('b')
p=run([B,'gc','--all']); say(p.returncode==0 and os.path.exists(info+'/commit-graph') and not os.path.exists(info+'/commit-graphs'), f'with no lock it writes the graph and leaves no lock: exit {p.returncode}')
broke=0; stray=[]
for i in range(150):
    more(f'r{i}') if i%10==0 else (open(f'{r}/g','a').write(f'{i}\n'), git('add','-A'), git('commit','-qm',f'g{i}'))
    g=subprocess.Popen(['git','commit-graph','write','--reachable','--split'],cwd=r,env=E,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    p=subprocess.Popen([B,'gc','--all','-q'],cwd=r,env=E,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    time.sleep(0.002*(i%7))
    g2=subprocess.Popen(['git','commit-graph','write','--reachable','--split'],cwd=r,env=E,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    g.wait(); p.wait(); g2.wait()
    if os.path.exists(lock) and not stray:
        stray.append((i,g.returncode,p.returncode,g2.returncode,os.stat(lock).st_size,oct(os.stat(lock).st_mode),os.stat(lock).st_nlink,[f for f in os.listdir(r+'/.git') if f.startswith('bgit')], open(r+'/.git/bgit.lock').read()[:300]))
        print('     lock left after a round:', stray[0])
    v=run(['git','commit-graph','verify'])
    if v.returncode or 'warning' in v.stderr:
        broke+=1
        if broke==1: first=v.stderr.strip()[:200]
        shutil.rmtree(info+'/commit-graphs',ignore_errors=True)
        if os.path.exists(info+'/commit-graph'): os.remove(info+'/commit-graph')
say(not broke, f'150 rounds of git commit-graph write --split beside bgit gc: {broke} left a chain git cannot load' + (f' ({first})' if broke else ''))
left=[f for d,_,fs in os.walk(info) for f in fs if f.endswith('.lock')]
say(not left and run(['git','fsck','--full']).returncode==0, f'no lock left behind, and fsck is clean: {left}')
shutil.rmtree(T)
sys.exit(1 if bad else 0)
