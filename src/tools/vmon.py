"""Tiny client for VICE's binary monitor, used to test the game."""
import socket,struct,subprocess,time,os
class Vice:
    def __init__(s,args,port=6502,warp=True,model='c16'):
        env=dict(os.environ)
        s.p=subprocess.Popen(['xplus4','-default','-model',model,'-controlport1device','37','-controlport2device','37','-sounddev','dummy','-binarymonitor','-binarymonitoraddress','ip4://127.0.0.1:%d'%port]+(['-warp'] if warp else [])+args,env=env,stdout=open('/tmp/vice.log','w'),stderr=subprocess.STDOUT)
        for i in range(150):
            try: s.s=socket.create_connection(('127.0.0.1',port),timeout=60);break
            except OSError: time.sleep(.2)
        s.rid=0; s.s.settimeout(20); s.joy(0); s.joy(0,1)
    def cmd(s,c,body=b'',want=None):
        s.rid+=1
        s.s.sendall(struct.pack('<BBIIB',2,2,len(body),s.rid,c)+body)
        while 1:
            r=s.resp()
            if r[2]==s.rid:
                if r[1]: raise RuntimeError('mon err %x cmd %x'%(r[1],c))
                return r[3]
    def rd(s,n):
        b=b''
        while len(b)<n:
            d=s.s.recv(n-len(b))
            if not d: raise EOFError
            b+=d
        return b
    def resp(s):
        h=s.rd(12); stx,api,ln,typ,err,rid=struct.unpack('<BBIBBI',h)
        return typ,err,rid,s.rd(ln)
    def mem(s,a,b): return s.cmd(1,struct.pack('<BHHBH',0,a,b,0,0))[2:]
    def poke(s,a,d): s.cmd(2,struct.pack('<BHHBH',0,a,a+len(d)-1,0,0)+bytes(d))
    def go(s): s.cmd(0xaa)
    def bp(s,a,op=4,temp=False): 
        r=s.cmd(0x12,struct.pack('<HHBBBB',a,a,1,1,op,int(temp))); return struct.unpack('<I',r[:4])[0]
    def bpdel(s,n): s.cmd(0x13,struct.pack('<I',n))
    def run_to_stop(s):
        s.go()
        while 1:
            r=s.resp()
            if r[0]==0x62: return struct.unpack('<H',r[3][:2])[0]
    def frames(s,addr,n=1):
        k=s.bp(addr)
        for i in range(n): s.run_to_stop()
        s.bpdel(k)
    def joy(s,v,port=0): s.cmd(0xa2,struct.pack('<HH',port,0xff^v))
    def keys(s,t):
        t=t.encode('latin1'); s.cmd(0x72,bytes([len(t)])+t)
    def regs(s):
        r=s.cmd(0x31,b'\0'); n=struct.unpack('<H',r[:2])[0]; o={};p=2
        for i in range(n):
            o[r[p+1]]=struct.unpack('<H',r[p+2:p+4])[0]; p+=r[p]+1
        return o
    def shot(s,fn,scale=2):
        from PIL import Image
        r=s.cmd(0x84,b'\1\0')
        o=struct.unpack('<I',r[:4])[0]
        dw,dh,ox,oy,iw,ih,bpp=struct.unpack('<HHHHHHB',r[4:17]); 
        im=Image.frombytes('P',(dw,dh),r[4+o:4+o+dw*dh] if len(r)>=4+o+dw*dh else r[-dw*dh:])
        p=s.cmd(0x91,b'\1'); n=struct.unpack('<H',p[:2])[0]; pal=[];q=2
        for i in range(n): pal+=list(p[q+1:q+4]); q+=p[q]+1
        im.putpalette(pal); im=im.convert('RGB').crop((ox,oy,ox+iw,oy+ih))
        im.resize((iw*scale,ih*scale),0).save(fn); return im
    def quit(s):
        try: s.cmd(0xbb)
        except Exception: pass
        try: s.p.wait(5)
        except Exception: s.p.kill()
