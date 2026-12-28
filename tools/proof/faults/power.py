import copy, os, sys, subprocess, shutil, tempfile, time, hashlib, socket, re
from concurrent.futures import ThreadPoolExecutor
B=os.path.abspath(sys.argv[1]); REC=os.path.abspath(sys.argv[2]); only=sys.argv[3:]
MUTATE=os.environ.get('MUTATE')
T=tempfile.mkdtemp(prefix='bgit-power2-', dir=os.environ.get('PROOF_DIR','/dev/shm'))
def alone(d):
    while d!=os.path.dirname(d):
        d=os.path.dirname(d)
        if os.path.exists(d+'/.git') or os.path.isfile(d+'/HEAD') and os.path.isdir(d+'/objects'): sys.exit(f'{d} above the work folder is a repository: nothing was run')
alone(os.path.realpath(T))
E={k:v for k,v in os.environ.items() if not k.startswith('GIT_')}
E.update(GIT_CONFIG_GLOBAL='/dev/null', GIT_CONFIG_NOSYSTEM='1', GIT_CEILING_DIRECTORIES=T, HOME=T, LC_ALL='C', GIT_AUTHOR_NAME='A', GIT_AUTHOR_EMAIL='a@example.invalid', GIT_COMMITTER_NAME='A', GIT_COMMITTER_EMAIL='a@example.invalid', GIT_AUTHOR_DATE='1700000000 +0000', GIT_COMMITTER_DATE='1700000000 +0000')
def run(cwd,*a,check=True,env=None,**k):
    p=subprocess.run(a,cwd=cwd,env=env or E,capture_output=True,timeout=300,**k)
    if check and p.returncode: sys.exit(f'{a} in {cwd}: {p.returncode} {p.stderr.decode(errors="replace")[:500]}')
    return p
def git(cwd,*a,**k): return run(cwd,'git',*a,**k).stdout.decode(errors='replace')
def put(p,text): os.makedirs(os.path.dirname(p),exist_ok=True); open(p,'w').write(text)
def repo(r):
    os.makedirs(r); git(r,'init','-q','-b','main')
    for k,v in (('gc.auto','0'),('maintenance.auto','false')): git(r,'config',k,v)
    for c in range(3):
        for i in range(8): put(f'{r}/d{i%3}/f{i}',f'commit {c} file {i}\n'*20)
        git(r,'add','-A'); git(r,'commit','-qm',f'c{c}')
        if c<2: git(r,'repack','-dq')
    git(r,'branch','other','HEAD~1')
def big(r,word,n=130):
    for i in range(n): put(f'{r}/many/{i}',f'{word} {i}\n'*5)
def news(r,word,many):
    if many: big(r,word)
    put(r+'/d0/f0',word+'\n'); git(r,'add','-A'); git(r,'commit','-qm',word)
class Server:
    def __init__(s,root,env=None):
        q=socket.socket(); q.bind(('127.0.0.1',0)); s.port=q.getsockname()[1]; q.close()
        s.p=subprocess.Popen([B,'serve','--root',root,'--listen',f'127.0.0.1:{s.port}'],env=env or E,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        for _ in range(500):
            try: socket.create_connection(('127.0.0.1',s.port),1).close(); break
            except OSError: time.sleep(.01)
        s.url=f'http://127.0.0.1:{s.port}/'
    def stop(s): s.p.terminate(); s.p.wait()
class Node:
    def __init__(s,kind,data=b'',target=None,mode=0o644):
        s.kind=kind; s.data=bytearray(data); s.ddata=bytes(data); s.entries={}; s.dentries={}; s.target=target; s.mode=mode
def load(root):
    nodes={}
    def walk(p):
        st=os.lstat(p); ino=st.st_ino
        if ino in nodes: return ino
        if os.path.islink(p): nodes[ino]=Node('l',target=os.readlink(p))
        elif os.path.isdir(p):
            n=nodes[ino]=Node('d')
            for e in os.listdir(p): n.entries[e]=walk(p+'/'+e)
            n.dentries=dict(n.entries)
        else: nodes[ino]=Node('f',open(p,'rb').read(),mode=st.st_mode&0o777)
        return ino
    return nodes, walk(root)
def find(nodes,top,path):
    ino=top
    for part in [x for x in path.split('/') if x]: ino=nodes[ino].entries[part]
    return ino
def split(path): a,b=path.rsplit('/',1); return a,b
def apply(nodes,top,op,a,b,ino,off,data):
    if op=='create': d,n=split(a); nodes[ino]=Node('f',mode=off); nodes[find(nodes,top,d)].entries[n]=ino
    elif op=='mkdir': d,n=split(a); nodes[ino]=Node('d'); nodes[find(nodes,top,d)].entries[n]=ino
    elif op=='symlink': d,n=split(a); nodes[ino]=Node('l',target=b); nodes[find(nodes,top,d)].entries[n]=ino
    elif op=='unlink': d,n=split(a); del nodes[find(nodes,top,d)].entries[n]
    elif op=='rename':
        d,n=split(a); e,m=split(b); src=nodes[find(nodes,top,d)]; i=src.entries.pop(n); nodes[find(nodes,top,e)].entries[m]=i
    elif op=='link': e,m=split(b); nodes[find(nodes,top,e)].entries[m]=find(nodes,top,a)
    elif op=='write':
        n=nodes[ino]
        if len(n.data)<off: n.data.extend(bytes(off-len(n.data)))
        n.data[off:off+len(data)]=data
    elif op=='truncate':
        n=nodes[ino]; n.cut=off==0; del n.data[off:]; n.data.extend(bytes(off-len(n.data)))
    elif op=='fsync':
        n=nodes[ino]
        if n.kind=='f': n.ddata=bytes(n.data); n.cut=False
        else: n.dentries=dict(n.entries)
    elif op=='fsyncdir': n=nodes[ino]; n.dentries=dict(n.entries)
def ops(path):
    raw=open(path,'rb').read(); at=0
    while at<len(raw):
        end=raw.index(b'\n',at); op,a,b,ino,off,n=raw[at:end].decode().split('\t'); n=int(n); at=end+1
        yield op,a,b,int(ino),int(off),raw[at:at+n]; at+=n

MODELS={'only what was flushed':0,'names kept, unflushed bytes lost':1,'bytes kept, unflushed names lost':2,'removals kept, other names lost unless flushed':3}
def picture(nodes,top,model):
    out=[]
    def walk(ino,path):
        n=nodes[ino]
        if n.kind=='d':
            out.append((path,'d',None,0))
            names=n.entries if model==1 else n.dentries
            if model==3: names={k:v for k,v in names.items() if (ino,k) not in GONE}
            for name,child in sorted(names.items()): walk(child,path+'/'+name)
        elif n.kind=='l': out.append((path,'l',n.target,0))
        else: out.append((path,'f',bytes(n.data) if model==2 else b'' if model==1 and getattr(n,'cut',False) else n.ddata,n.mode))
    walk(top,'')
    return out
GONE=set()
def build(pic,to):
    shutil.rmtree(to,ignore_errors=True)
    for path,kind,what,mode in pic:
        p=to+path
        if kind=='d': os.makedirs(p,exist_ok=True)
        elif kind=='l': os.symlink(what,p)
        else:
            with open(p,'wb') as f: f.write(what)
            os.chmod(p,mode or 0o644)


def look(where, r):
    r=where+'/'+r
    if not os.path.isdir(r): return ['there is no repository'], None
    q=run(where,'git','-C',r,'rev-parse','--git-dir',check=False)
    if q.returncode: return ['git does not take it for a repository: '+q.stderr.decode()[:100]], None
    bare=not os.path.exists(r+'/.git'); wrong=[]
    f=run(r,'git','fsck','--full',check=False)
    said=[l for l in (f.stdout+f.stderr).decode(errors='replace').splitlines() if not l.startswith(('dangling','notice','Checking','Verifying','warning in'))]
    if f.returncode or said: wrong.append('fsck: '+(said[0] if said else str(f.returncode)).replace(where,'')[:120])
    s={'head':run(r,'git','rev-parse','HEAD',check=False).stdout,'ref':run(r,'git','symbolic-ref','-q','HEAD',check=False).stdout,'refs':run(r,'git','for-each-ref',check=False).stdout,'config':run(r,'git','config','--local','--list',check=False).stdout,
       'objects':set(run(r,'git','cat-file','--batch-all-objects','--batch-check=%(objectname)',check=False).stdout.split())}
    if not bare:
        x=run(r,'git','ls-files','-s',check=False)
        if x.returncode: wrong.append('the index cannot be read: '+x.stderr.decode()[:100])
        s['index']=x.stdout
        l=run(r,'git','reflog','--format=%H %gs',check=False); s['reflog']=l.stdout
        if s['head'].strip()!=b'HEAD' and (l.returncode or b'warning' in l.stderr): wrong.append('the reflog cannot be read: '+l.stderr.decode()[:80])
    return wrong,s
def scenario(name,base,out,tool):
    S={'cmds':[],'watch':['r'],'serve':False,'new':False,'cwd':'r'}
    P=B if tool=='bgit' else 'git'
    if name in ('init',): S.update(cmds=[[P,'init','-q','r']],cwd='.',new=True); os.makedirs(base,exist_ok=True); return S
    if name.startswith('clone'):
        repo(out+'/src'); news(out+'/src','news',True); os.makedirs(base+'/x')
        S.update(cwd='.',new=True)
        if name=='clone-ssh': S['cmds']=[[P,'clone','-q','ssh://nowhere'+out+'/src','r']]
        if name=='clone-local': S['cmds']=[[P,'clone','-q',out+'/src','r']]
        if name=='clone-bare': S['cmds']=[[P,'clone','-q','--bare','ssh://nowhere'+out+'/src','r']]
        if name=='clone-http': S.update(cmds=[[P,'clone','-q','URL/s.git','r']],outserve=True); os.makedirs(out+'/srv'); git(out,'clone','-q','--bare','src','srv/s.git')
        return S
    if name.startswith('server'):
        repo(out+'/c'); S.update(serve=True,cwd=None,watch=['srv/s.git']); os.makedirs(base+'/srv'); C=out+'/c'
        if name!='server-new': git(out,'clone','-q','--bare','c',base+'/srv/s.git')
        else: S['new']=True; news(C,'news',True)
        push=['git','-C',C,'push','-q','URL/s.git']
        if name=='server-new': push+=['main','other']
        if name=='server-force': git(C,'checkout','-q','-B','main','HEAD~1'); news(C,'forced',True); push+=['+main']
        if name=='server-force-few': git(C,'checkout','-q','-B','main','HEAD~1'); news(C,'forced',False); push+=['+main']
        if name=='server-delete': push+=[':other']
        if name=='server-branches': [git(C,'branch',f'b{i}') for i in range(70)]; push+=['--all']
        S['cmds']=[push]; return S
    if name.startswith('snapshot'):
        os.makedirs(base+'/srv'); repo(out+'/c'); git(out,'clone','-q','--bare','-c','receive.autogc=false','c',base+'/srv/s.git')
        for k,v in (('gc.auto','0'),('maintenance.auto','false')): git(base+'/srv/s.git','config',k,v)
        if name=='snapshot-again':
            mnt=os.path.dirname(base)+'/mnt'; os.rmdir(mnt); os.rename(base,mnt); run(mnt,B,'snapshot','--root',mnt+'/srv','--to',mnt+'/copy'); os.rename(mnt,base); os.mkdir(mnt)
        news(out+'/c','news',True); git(out+'/c','push','-q',base+'/srv/s.git','main')
        S.update(cmds=[[B,'snapshot','--root','srv','--to','copy','--keep','1']],cwd='.',watch=['srv/s.git'],copies=1 if name=='snapshot-first' else 2); return S
    r=base+'/r'; repo(r)
    if name.startswith('pull') or name.startswith('receive') or name.startswith('recover'):
        shutil.copytree(r,out+'/src',symlinks=True); news(out+'/src','news','many' in name)
        os.makedirs(out+'/srv'); git(out,'clone','-q','--bare','src','srv/s.git'); git(out+'/srv/s.git','branch','far','main')
        if name.startswith('pull'): git(r,'remote','add','origin','ssh://nowhere'+out+'/src'); git(r,'fetch','-q','origin','HEAD~0:refs/remotes/origin/main',check=False,env=dict(E,GIT_SSH_COMMAND='false')); git(r,'config','remote.origin.fetch','+refs/heads/*:refs/remotes/origin/*'); git(r,'config','branch.main.remote','origin'); git(r,'config','branch.main.merge','refs/heads/main'); S['cmds']=[[P,'pull','-q','--ff-only']]
        else:
            git(r,'remote','add','origin','http://127.0.0.1:1/s.git'); S.update(outserve=True,url=True)
            S['cmds']=[[B,'receive']] if name.startswith('receive') else [[B,'recover',git(out+'/src','rev-parse','HEAD').strip()]]
        return S
    if name.startswith('push-u') or name.startswith('send'):
        news(r,'mine','many' in name); os.makedirs(out+'/srv'); git(out,'init','-q','--bare','srv/s.git'); git(r,'remote','add','origin','http://127.0.0.1:1/s.git')
        S.update(outserve=True,url=True,cmds=[[P,'push','-q','-u','origin','main']] if name.startswith('push-u') else [[B,'send']]); return S
    if name.startswith('save'):
        put(r+'/d0/f0','edited\n'); 
        if 'many' in name: big(r,'edited')
        S['cmds']=[[B,'save','-m','kept']]; return S
    if name=='restore': [put(f'{r}/d{i%3}/f{i}','edited\n') for i in range(8)]; S['cmds']=[[P,'restore','.']]; return S
    if name=='restore-staged': [put(f'{r}/d{i%3}/f{i}','edited\n') for i in range(8)]; git(r,'add','-A'); S['cmds']=[[P,'restore','--staged','--worktree','.']]; return S
    if name=='branch': S['cmds']=[[P,'branch','deep/new']]; return S
    if name=='branch-delete': git(r,'pack-refs','--all'); S['cmds']=[[P,'branch','-D','other']]; return S
    if name=='branch-move': S['cmds']=[[P,'branch','-m','other','deep/other2']]; return S
    if name=='switch-c': S['cmds']=[[P,'switch','-q','-c','fresh/one']]; return S
    if name=='switch': S['cmds']=[[P,'switch','-q','other']]; return S
    if name=='add-many': big(r,'edited'); S['cmds']=[[P,'add','-A']]; return S
    if name=='add-few': put(r+'/d0/f0','edited\n'); S['cmds']=[[P,'add','-A']]; return S
    if name=='commit': put(r+'/d0/f0','edited\n'); git(r,'add','-A'); S['cmds']=[[P,'commit','-qm','x']]; return S
    if name=='commit-a': big(r,'first'); git(r,'add','-A'); git(r,'commit','-qm','b'); big(r,'second'); S['cmds']=[[P,'commit','-qam','x']]; return S
    if name in('merge','merge-many','merge-ff','pick','picks','revert','rebase'):
        git(r,'switch','-q','-c','far'); put(r+'/d1/f1','theirs\n'); big(r,'theirs',130 if 'many' in name else 3); git(r,'add','-A'); git(r,'commit','-qm','theirs'); put(r+'/d1/f1','more\n'); git(r,'commit','-qam','more'); git(r,'switch','-q','main')
        if name!='merge-ff': put(r+'/d0/f0','mine\n'); git(r,'commit','-qam','mine')
        S['cmds']=[[P]+{'merge':['merge','-q','-m','x','far'],'merge-many':['merge','-q','-m','x','far'],'merge-ff':['merge','-q','far'],'pick':['cherry-pick','far~1'],'picks':['cherry-pick','far~2..far'],'revert':['revert','--no-edit','HEAD'],'rebase':['rebase','-q','far']}[name]]; return S
    if name in('stash','stash-pop'):
        put(r+'/d0/f0','edited\n'); put(r+'/new','new\n')
        if name=='stash-pop': git(r,'stash','push','-q','-u')
        S['cmds']=[[P,'stash','push','-q','-u'] if name=='stash' else [P,'stash','pop','-q']]; return S
    if name=='reset-hard': put(r+'/d0/f0','edited\n'); S['cmds']=[[P,'reset','-q','--hard','other']]; return S
    if name=='gc': put(r+'/d0/f0','edited\n'); git(r,'add','-A'); git(r,'hash-object','-w','--stdin',input=b'nothing points here\n'); S['cmds']=[[P,'gc','-q']]; return S
    sys.exit('no such scenario '+name)
ALL=['merge','merge-many','merge-ff','pick','picks','revert','rebase','stash','stash-pop','reset-hard','add-few','add-many','commit','commit-a','gc','init','clone-ssh','clone-local','clone-bare','clone-http','pull','pull-many','receive','receive-many','recover-many','push-u','push-u-many','send','send-many','save','save-many','restore','restore-staged','branch','branch-delete','branch-move','switch','switch-c','server-new','server-force','server-force-few','server-delete','server-branches','snapshot-first','snapshot-again']
if only==['names']: print(*ALL); sys.exit()
def one(name,tool,strict=False):
    W=f'{T}/{name}-{tool}{"-all" if strict else ""}'; base=W+'/base'; out=W+'/out'; mnt=W+'/mnt'; back=W+'/back'; log=W+'/log'; os.makedirs(base); os.makedirs(out); os.makedirs(mnt)
    env=dict(E); put(W+'/ssh','#!/bin/sh\nfor a; do l=$a; done\nexec sh -c "$l"\n'); os.chmod(W+'/ssh',0o755); env.update(GIT_SSH_COMMAND=W+'/ssh',GIT_SSH_VARIANT='ssh')
    if strict: env.update(GIT_CONFIG_COUNT='2',GIT_CONFIG_KEY_0='core.fsync',GIT_CONFIG_VALUE_0='all',GIT_CONFIG_KEY_1='core.fsyncMethod',GIT_CONFIG_VALUE_1='fsync')
    S=scenario(name,base,out,tool)
    far=Server(out+'/srv') if S.get('outserve') else None
    if S.get('url'): git(base+'/r','remote','set-url','origin',far.url+'s.git')
    shutil.copytree(base,back,symlinks=True); start,top=load(back)
    before={w:look(base,w)[1] for w in S['watch']}
    m=subprocess.Popen([REC,back,mnt,log],stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
    for _ in range(500):
        if os.path.ismount(mnt): break
        time.sleep(.01)
    if not os.path.ismount(mnt): sys.exit('could not mount: '+m.stderr.read().decode()[:300])
    near=None
    try:
        if S['serve']: near=Server(mnt+'/srv',env)
        url=(near or far).url.rstrip('/') if near or far else ''
        for c in S['cmds']:
            p=run(mnt+'/'+S['cwd'] if S['cwd'] else out,*[a.replace('URL',url) for a in c],check=False,env=env if not S['serve'] else E)
            if p.returncode: break
        os.close(os.open(mnt+'/.done',os.O_CREAT|os.O_WRONLY,0o644))
        if near: near.stop()
    finally:
        subprocess.run(['fusermount3','-u',mnt]); m.wait()
        if far: far.stop()
    label=f'{tool}{" core.fsync=all" if strict else ""} {name}'
    if p.returncode: print(f'WRONG {label}: the command itself failed: {p.returncode} {p.stderr.decode(errors="replace")[:300]}',flush=True); return 1
    final={w:look(back,w)[1] for w in S['watch']}
    steps=list(ops(log)); jobs={}
    def play(skip,known):
        nodes=copy.deepcopy(start); GONE.clear(); returned=False; got=[]
        for i,(op,a,b,ino,off,data) in enumerate(steps):
            if op=='create' and a=='/.done': returned=True
            elif i!=skip:
                if op=='unlink': d,n=split(a); GONE.add((find(nodes,top,d),n))
                if op in('create','mkdir','symlink'): d,n=split(a); GONE.discard((find(nodes,top,d),n))
                if op in('rename','link'): d,n=split(b); GONE.discard((find(nodes,top,d),n))
                apply(nodes,top,op,a,b,ino,off,data)
            if skip is not None and i<skip: continue
            for model,k in MODELS.items():
                pic=[x for x in picture(nodes,top,k) if x[0]!='/.done']; key=(hashlib.sha1(repr(pic).encode()).digest(),returned)
                if key in known: continue
                known.add(key); got.append((i,op,a,b,model,returned,pic))
        return got
    def judge(job):
        i,op,a,b,model,returned,pic=job; at=tempfile.mkdtemp(dir=W); build(pic,at); bad=[]
        seen={w:look(at,w) for w in S['watch']}
        if S.get('copies'):
            named=sorted(x for x in (os.listdir(at+'/copy') if os.path.isdir(at+'/copy') else []) if x[0]=='2')
            for x in named:
                wrong,now=look(at,f'copy/{x}/s.git'); bad+=[f'a named copy: {w}' for w in wrong]
                if run(at+'/copy/'+x,'sha1sum','-c','--quiet','taken',check=False).returncode: bad.append('a named copy does not hold what its list says')
            if not named and (S['copies']==2 or returned): bad.append('no named copy is there')
            if returned and named and look(at,f'copy/{named[-1]}/s.git')[1]['refs']!=final['srv/s.git']['refs']: bad.append('the command had returned, but the newest copy is an old one')
        for w,(wrong,now) in seen.items():
            if S['new'] and w!='srv/s.git' and not returned: continue
            if S['new'] and S['serve'] and now is None and not returned: continue
            bad+=wrong
            if now is None: continue
            if before.get(w):
                gone=before[w]['objects']-now['objects']
                if gone: bad.append(f'{len(gone)} pieces that were there before are gone')
            if returned:
                for k in final[w]:
                    if k=='objects':
                        if final[w][k]-now[k]: bad.append('the command had returned, but some of its pieces are not there')
                    elif now[k]!=final[w][k]: bad.append(f'the command had returned, but its {k} is not there')
        shutil.rmtree(at,ignore_errors=True)
        return job[:6],bad
    known=set(); jobs=play(None,known); found={}
    with ThreadPoolExecutor(6) as ex:
        for (i,op,a,b,model,returned),bad in ex.map(judge,jobs):
            for w in bad: found.setdefault((model,re.sub(r'[0-9a-f]{40}|[0-9a-f]{38}|\d+','N',w)),[0,f'after step {i+1}{" (returned)" if returned else ""}, {op} {a or ""} {b or ""}: {w}'])[0]+=1
    if len(steps)<2 or not jobs: found['none','']=[1,'no step was recorded']
    print(f'{"ok   " if not found else "WRONG"} {label}: {len(steps)} steps, {len(jobs)} different states',flush=True)
    for (model,_),(n,ex) in sorted(found.items())[:10]: print(f'        [{model}] {n} states, first {ex[:260]}',flush=True)
    if MUTATE and not found:
        for i,(op,a,b,ino,off,data) in enumerate(steps):
            if op not in('fsync','fsyncdir'): continue
            what=a if op=='fsyncdir' else next((x[1] for x in reversed(steps[:i]) if x[0]=='create' and x[3]==ino),f'inode {ino}')
            with ThreadPoolExecutor(6) as ex: hits=[(j,bad) for j,bad in ex.map(judge,play(i,set(known))) if bad]
            print(f'        without step {i+1}, {op} {re.sub("[0-9a-f_]{12,}","N",what)}: '+(f'CAUGHT in {len(hits)} states, such as {hits[0][1][0][:110]}' if hits else 'not noticed'),flush=True)
    shutil.rmtree(W,ignore_errors=True)
    return bool(found)
bad=0
for spec in only or ['bgit:'+n for n in ALL]:
    tool,name=spec.split(':') if ':' in spec else ('bgit',spec)
    for n in (ALL if name=='all' else [name]):
        if tool!='bgit' and n.split('-')[0] in ('send','save','receive','recover','snapshot','server'): continue
        bad+=one(n,tool.split('+')[0],tool.endswith('+all'))
shutil.rmtree(T,ignore_errors=True); print('wrong:',bad)
