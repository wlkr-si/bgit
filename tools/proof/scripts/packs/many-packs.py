import os, sys, subprocess, shutil, tempfile
B=os.path.abspath(sys.argv[1]); N=1200
T=tempfile.mkdtemp(prefix='bgit-packs-many-')
def alone(d):
    while d!=os.path.dirname(d):
        d=os.path.dirname(d)
        if os.path.exists(d+'/.git') or os.path.isfile(d+'/HEAD') and os.path.isdir(d+'/objects'): sys.exit(f'{d} above the work folder is a repository: nothing was run; set TMPDIR somewhere else')
alone(os.path.realpath(T))
E=dict(os.environ, GIT_CONFIG_GLOBAL='/dev/null', GIT_CONFIG_NOSYSTEM='1', GIT_CEILING_DIRECTORIES=os.path.dirname(T), GIT_AUTHOR_NAME='A', GIT_AUTHOR_EMAIL='a@example.com', GIT_COMMITTER_NAME='A', GIT_COMMITTER_EMAIL='a@example.com', GIT_AUTHOR_DATE='1700000000 +0000', GIT_COMMITTER_DATE='1700000000 +0000')
def git(*a,**k): return subprocess.run(['git',*a],cwd=T,env=E,capture_output=True,check=True,**k).stdout
git('init','-q','-b','main')
stream=b''
for i in range(N):
    body=f'line {i}\n'.encode(); msg=f'c{i}\n'.encode()
    stream+=b'commit refs/heads/main\ncommitter A <a@example.com> %d +0000\ndata %d\n%sM 100644 inline f%d\ndata %d\n%s\n' % (1700000000+i, len(msg), msg, i%7, len(body), body)
git('fast-import','--quiet',input=stream); git('reset','-q','--hard')
trees=git('log','--format=%T').split()
git('repack','-adq')
pack=[f for f in os.listdir(T+'/.git/objects/pack') if f.endswith('.pack')]
os.rename(T+'/.git/objects/pack',T+'/old'); os.makedirs(T+'/.git/objects/pack')
for f in pack: git('unpack-objects','-q',input=open(T+'/old/'+f,'rb').read())
shutil.rmtree(T+'/old')
for t in trees: git('pack-objects','-q','--window=0','.git/objects/pack/pack',input=t+b'\n')
git('prune-packed','-q')
bad=0
for a in (['log','--stat'],['log','-p','-n','1200'],['log','--oneline','--','f3']):
    g=git(*a); p=subprocess.run([B,*a],cwd=T,env=E,capture_output=True)
    same=p.returncode==0 and p.stdout==g
    bad+=not same
    print('same ' if same else 'WRONG', ' '.join(a), p.returncode, p.stderr.decode(errors='replace').strip()[:100])
print(len(trees),'trees, each in its own pack:', 'wrong' if bad else 'all the same')
shutil.rmtree(T)
sys.exit(1 if bad else 0)
