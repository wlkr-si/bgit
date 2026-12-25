import hashlib, zlib, os, subprocess, sys, shutil, tempfile, threading, http.server, socket, time, urllib.request
B=os.path.abspath(sys.argv[1])
T=tempfile.mkdtemp(prefix='bgit-ring-')
def alone(d):
    while d!=os.path.dirname(d):
        d=os.path.dirname(d)
        if os.path.exists(d+'/.git') or os.path.isfile(d+'/HEAD') and os.path.isdir(d+'/objects'): sys.exit(f'{d} above the work folder is a repository: nothing was run; set TMPDIR somewhere else')
alone(os.path.realpath(T))
E=dict(os.environ, GIT_CONFIG_GLOBAL='/dev/null', GIT_CONFIG_NOSYSTEM='1', GIT_CEILING_DIRECTORIES=os.path.dirname(T), GIT_AUTHOR_NAME='A', GIT_AUTHOR_EMAIL='a@example.com', GIT_COMMITTER_NAME='A', GIT_COMMITTER_EMAIL='a@example.com')
def oid(k,d): return hashlib.sha1(f'{k} {len(d)}\0'.encode()+d).digest()
def head(t,n):
    c=(t<<4)|(n&15); n>>=4; o=b''
    while n: o+=bytes([c|128]); c=n&127; n>>=7
    return o+bytes([c])
def var(n):
    o=b''
    while True:
        c=n&127; n>>=7
        if n: o+=bytes([c|128])
        else: return o+bytes([c])
def delta(a,b):
    p=0
    while p<min(len(a),len(b),60000) and a[p]==b[p]: p+=1
    o=var(len(a))+var(len(b))
    if p: o+=bytes([0x80|0x10|0x20,p&255,p>>8])
    r=b[p:]
    while r: o+=bytes([len(r[:127])])+r[:127]; r=r[127:]
    return o
def back(n):
    o=[n&127]; n>>=7
    while n: n-=1; o.append(128|(n&127)); n>>=7
    return bytes(reversed(o))
def text(i): return b''.join(b'line %d of the file, padded so it is long enough\n'%j for j in range(40))+b'version %d\n'%i
v=[text(i) for i in range(5)]; ids=[oid('blob',x) for x in v]
tree=b''.join(b'100644 f%d\0'%i+ids[i] for i in (0,1,2)); tid=oid('tree',tree)
com=b'tree '+tid.hex().encode()+b'\nauthor a <a@b.invalid> 1700000000 +0000\ncommitter a <a@b.invalid> 1700000000 +0000\n\nx\n'; cid=oid('commit',com)
def full(i): return ('blob',ids[i],v[i],None)
def ref(i,j): return ('ref',ids[i],delta(v[j],v[i]),ids[j])
def ofs(i,j,at): return ('ofs',ids[i],delta(v[j],v[i]),at)
def build(items):
    items=[('commit',cid,com,None),('tree',tid,tree,None)]+items
    out=b'PACK'+(2).to_bytes(4,'big')+len(items).to_bytes(4,'big'); at=[]; rows=[]
    for kind,i,data,base in items:
        at.append(len(out)); z=zlib.compress(data)
        if kind=='ref': e=head(7,len(data))+base+z
        elif kind=='ofs': e=head(6,len(data))+back(len(out)-at[base+2])+z
        else: e=head({'commit':1,'tree':2,'blob':3}[kind],len(data))+z
        rows.append((i,zlib.crc32(e),len(out))); out+=e
    return out+hashlib.sha1(out).digest(), rows
def idx(rows,pack,last_first):
    rows=sorted(rows,key=lambda r:(r[0],-r[2] if last_first else r[2]))
    o=b'\xfftOc'+(2).to_bytes(4,'big')
    for b in range(256): o+=sum(r[0][0]<=b for r in rows).to_bytes(4,'big')
    o+=b''.join(r[0] for r in rows)+b''.join(r[1].to_bytes(4,'big') for r in rows)+b''.join(r[2].to_bytes(4,'big') for r in rows)+pack[-20:]
    return o+hashlib.sha1(o).digest()
BAD={
 'one full copy and one change to itself':[full(0),full(1),full(2),ref(1,1)],
 'one full copy and 40 changes to itself':[full(0),full(1),full(2)]+[ref(1,1)]*40,
 'an offset change to itself':[full(0),full(1),full(2),ofs(1,1,1)],
 'two pieces in a ring':[full(0),full(1),full(2),ref(1,2),ref(2,1)],
 'a ring through an offset':[full(0),full(1),full(2),ofs(2,1,1),ref(1,2)],
 'a ring of three':[full(0),full(1),full(2),ref(0,1),ref(1,2),ref(2,0)],
}
FINE={
 'the same piece twice, both whole':[full(0),full(1),full(1),full(2)],
 'the same piece twice, once as a change to another':[full(0),full(1),full(2),ref(2,0),ref(1,2)],
}
def line(b): return f'{len(b)+4:04x}'.encode()+b
STATE={}
class H(http.server.BaseHTTPRequestHandler):
    protocol_version='HTTP/1.1'
    def log_message(self,*a): pass
    def send(self,t,b):
        self.send_response(200); self.send_header('content-type',t); self.send_header('content-length',str(len(b))); self.end_headers(); self.wfile.write(b)
    def do_GET(self):
        c=cid.hex().encode(); caps=b'side-band-64k ofs-delta symref=HEAD:refs/heads/main agent=test'
        self.send('application/x-git-upload-pack-advertisement', line(b'# service=git-upload-pack\n')+b'0000'+line(c+b' HEAD\0'+caps+b'\n')+line(c+b' refs/heads/main\n')+b'0000')
    def do_POST(self):
        self.rfile.read(int(self.headers.get('content-length') or 0)); p=STATE['pack']; o=line(b'NAK\n')
        for i in range(0,len(p),60000): o+=line(b'\x01'+p[i:i+60000])
        self.send('application/x-git-upload-pack-result', o+b'0000')
S=http.server.ThreadingHTTPServer(('127.0.0.1',0),H); threading.Thread(target=S.serve_forever,daemon=True).start(); U=f'http://127.0.0.1:{S.server_port}/x'
def run(a,cwd,limit=60):
    try: return subprocess.run(a,cwd=cwd,env=E,capture_output=True,timeout=limit)
    except subprocess.TimeoutExpired: return subprocess.CompletedProcess(a,'hang',b'',b'')
def snap(d):
    out={}
    for r,ds,fs in os.walk(d):
        for f in fs:
            p=os.path.join(r,f)
            if f not in ('bgit.lock','index'): out[os.path.relpath(p,d)]=open(p,'rb').read()
    return out
root=T+'/srv'; os.makedirs(root)
s=socket.socket(); s.bind(('127.0.0.1',0)); port=s.getsockname()[1]; s.close()
server=subprocess.Popen([B,'serve','--root',root,'--listen',f'127.0.0.1:{port}'],env=E,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
for _ in range(300):
    try: socket.create_connection(('127.0.0.1',port),1).close(); break
    except OSError: time.sleep(.01)
def receive(name,pack):
    body=line(b'0'*40+b' '+cid.hex().encode()+b' refs/heads/main\0report-status\n')+b'0000'+pack
    q=urllib.request.Request(f'http://127.0.0.1:{port}/{name}.git/git-receive-pack',data=body,headers={'Content-Type':'application/x-git-receive-pack-request'})
    try: return urllib.request.urlopen(q,timeout=60).read()
    except Exception as e: return str(e).encode()
bad=0; n=0
for fine,cases in ((False,BAD),(True,FINE)):
    for name,items in cases.items():
        n+=1; pack,rows=build(items); STATE['pack']=pack; d=f'{T}/{n}'; os.makedirs(d); got=[]
        c=run([B,'clone','-q','--bare',U,'c.git'],d)
        got.append(('clone', c.returncode, (c.returncode==0 and os.path.isdir(d+'/c.git')) if fine else (c.returncode not in (0,'hang') and not os.path.exists(d+'/c.git'))))
        run(['git','init','-q','f'],d); run(['git','remote','add','origin',U],d+'/f'); before=snap(d+'/f/.git/objects')
        c=run([B,'fetch','-q','origin'],d+'/f')
        got.append(('fetch', c.returncode, c.returncode==0 if fine else (c.returncode not in (0,'hang') and snap(d+'/f/.git/objects')==before)))
        reply=receive(f'r{n}',pack); srv=f'{root}/r{n}.git'
        held=[k for k in snap(srv+'/objects')] if os.path.isdir(srv) else []
        why=reply.split(b'unpack ',1)[1].split(b'\n')[0].decode(errors='replace') if b'unpack ' in reply else reply[:100].decode(errors='replace')
        got.append(('receive', repr(why), b'unpack ok' in reply or (fine and why=='the bundle repeats an entry' and not held) if fine else (b'unpack ok' not in reply and not held and not os.path.exists(srv+'/refs/heads/main'))))
        for last_first in (False,True):
            g=f'{d}/g{int(last_first)}'; run(['git','init','-q',g],d)
            stem=f'{g}/.git/objects/pack/pack-{pack[-20:].hex()}'; open(stem+'.pack','wb').write(pack); open(stem+'.idx','wb').write(idx(rows,pack,last_first)); open(g+'/.git/refs/heads/main','w').write(cid.hex()+'\n')
            before=snap(g+'/.git/objects')
            c=run([B,'gc','--all'],g)
            after=snap(g+'/.git/objects')
            if fine:
                k=run(['git','fsck','--full'],g); ok=c.returncode==0 and k.returncode==0
            else:
                ok=c.returncode not in (0,'hang') and all(after.get(f)==before[f] for f in before if not f.endswith('.rev'))
                if c.returncode==0:
                    k=run(['git','fsck','--full'],g); ok=k.returncode==0 and b'error' not in k.stderr
            got.append(('gc', c.returncode, ok))
        wrong=[w for w,_,ok in got if not ok]; bad+=bool(wrong)
        print('ok   ' if not wrong else 'WRONG', name, ' '.join(f'{w}={code}' for w,code,_ in got), ('('+', '.join(wrong)+')') if wrong else '')
server.kill(); server.wait()
shutil.rmtree(T)
print('wrong:',bad)
sys.exit(1 if bad else 0)
