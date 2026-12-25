import os,sys,pty,fcntl,termios,struct,subprocess
cols=int(sys.argv[1]); m,s=pty.openpty(); fcntl.ioctl(s,termios.TIOCSWINSZ,struct.pack("HHHH",40,cols,0,0)); a=termios.tcgetattr(s); a[1]&=~termios.OPOST; termios.tcsetattr(s,termios.TCSANOW,a)
def own(): os.setsid(); fcntl.ioctl(s,termios.TIOCSCTTY,0)
p=subprocess.Popen(sys.argv[2:],stdin=subprocess.DEVNULL,stdout=s,stderr=subprocess.DEVNULL,preexec_fn=own); os.close(s)
while True:
    try: d=os.read(m,65536)
    except OSError: break
    if not d: break
    sys.stdout.buffer.write(d)
sys.stdout.flush(); sys.exit(p.wait())
