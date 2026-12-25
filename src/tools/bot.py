#!/usr/bin/env python3
"""Plays the game in VICE through the joystick port and checks it as it goes.
bot.py PROGRAM(.prg or .tap) START_HARBOUR(1-8) MAX_PIECES SECONDS [PORT] [MODEL]"""
import sys,time,random,os
MODE=os.environ.get('MODE','')   # moon: call the moon early; bad: play badly
sys.path.insert(0,sys.path[0]); from vmon import Vice
f,start,maxp,secs=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),float(sys.argv[4])
port=int(sys.argv[5]) if len(sys.argv)>5 else 6502; model=sys.argv[6] if len(sys.argv)>6 else 'c16'
out='/tmp/bot%d'%port
L={}
for l in open(sys.path[0]+'/../build/marea.lbl'):
    k,_,v=l.partition('='); v=v.strip()
    if v[:1]=='$': L[k.strip()]=int(v[1:],16)
    elif v.isdigit(): L[k.strip()]=int(v)
img=open(sys.path[0]+'/../build/marea.bin','rb').read()
sh=img[L['shapes']-0x1000:][:160]
SH=[[sorted({(b&15,b>>4) for b in sh[(t*4+r)*5:][:5]}) for r in range(4)] for t in range(8)]
v=Vice(['-autostartprgmode','1','-autostart',f],port=port,model=model); v.s.settimeout(60)
t0=time.time()
def b(n): return v.mem(L[n],L[n])[0]
W=L['wait']
def fr(n=1): v.frames(W,n)
def tap(j): v.joy(j); fr(1); v.joy(0); fr(1)
k=v.bp(W); v.run_to_stop(); v.bpdel(k); print('title after %.1fs'%(time.time()-t0),flush=True)
fr(30); v.shot(out+'_title.png')
for i in range(start-1): tap(8)
from collections import Counter
sizes=Counter()
ev={n:v.bp(L[n]) for n in ('payout','gover','cleared','finale','_nothing') if n in L}
nb=v.bp(L['newpce'])
v.joy(16)
names={L[n]:n for n in ('payout','gover','cleared','finale','newpce')}
def dropy(bd,c,x):
    y=0
    if any(not(0<=x+a<12) or bd[d][x+a] for a,d in c): return None
    while all(d+y+1<21 and not bd[d+y+1][x+a] for a,d in c): y+=1
    return y
def score(bd,sealed,tide):
    # rows that are complete count as solid until the tide comes, as in the game
    full=[y for y in range(21) if all(bd[y])]
    keep=[bd[y] for y in range(21) if y not in full]; keep=[[0]*12]*(21-len(keep))+keep
    h=[next((21-y for y in range(21) if keep[y][x]),0) for x in range(12)]
    holes=sum(1 for x in range(12) for y in range(21-h[x],21) if not keep[y][x])
    real=[next((21-y for y in range(21) if bd[y][x]),0) for x in range(12)]
    wells=sum(max(0,min(h[x-1] if x else 99,h[x+1] if x<11 else 99)-h[x]-2) for x in range(12))
    return -7*holes-sum(abs(a-b) for a,b in zip(h,h[1:]))*1.0-sum(h)*.45-max(real)*.3+len(full)*4-wells*1.5-(max(0,max(real)-15)*8)
def best(bd,t,nxt=None):
    r=None
    for q in range(4):
        for x in range(-2,12):
            c=SH[t][q]; y=dropy(bd,c,x)
            if y is None: continue
            n=[list(k) for k in bd]
            for a,d in c: n[y+d][x+a]=t+1
            s=score(n,None,None)
            if r is None or s>r[0]: r=(s,q,x,y)
    return r
pieces=0; washes=0; lastgoal=None; log=[]; shots=0; moonuse=0; over=False; prevscore=0; maxsweep=0
first=True
while pieces<maxp and time.time()-t0<secs:
    pc=v.run_to_stop(); n=names.get(pc,hex(pc)); 
    if n=='payout': sizes[(b('nrows'),b('chain'))]+=1; continue
    if n!='newpce':
        print('%-8s harbour %d after %d pieces, score %s, %.0fs'%(n,b('harb')+1,pieces,v.mem(L['score'],L['score']+2).hex(),time.time()-t0),flush=True)
        v.joy(0)
        if n=='gover': over=True; break
        if n=='finale': fr(60); v.shot(out+'_finale.png')
        continue
    v.joy(0)
    k=v.bp(L['turn']); 
    pc=v.run_to_stop(); 
    v.bpdel(k)
    if names.get(pc)=='gover': over=True; print('gover at spawn, harbour',b('harb')+1,'pieces',pieces,'score',v.mem(L['score'],L['score']+2).hex()); break
    fr(1); pieces+=1
    m=v.mem(0x200,0x2fb); bd=[list(m[y*12:y*12+12]) for y in range(21)]; sealed=v.mem(L['sealed'],L['sealed']+20)
    z=v.mem(0,0xff); g=lambda n:z[L[n]]
    t=g('ptype'); assert t<8
    # --- checks
    for y in range(21): assert bool(sealed[y])==all(bd[y]),('seal flag',y,sealed[y],bd[y])
    tide=g('tide'); assert not (g('hiwater') and any(sealed[21-tide:])),('gold left at high water',tide,list(sealed))
    scr=v.mem(0xc00,0xfe7); own={(g('ox')+a,g('oy')+d) for a,d in SH[t][g('orot')]}|{(g('ox')+a,g('ogy')+d) for a,d in SH[t][g('orot')]}
    for y in range(21):
        for x in range(12):
            if (x,y) in own: continue
            want=L['c_gold'] if sealed[y] else L['c_empty'] if not bd[y][x] else L['c_tile0']+bd[y][x]-1
            got=scr[40*(y+1)+3+x]; assert got==want,('screen',x,y,got,want)
    sc=int(v.mem(L['score'],L['score']+2).hex()); assert sc>=prevscore; prevscore=sc
    if pieces in (6,25) or (sum(sealed)>=2 and shots<3): v.shot('%s_%d.png'%(out,pieces)); shots+=1
    nsealed=sum(1 for y in range(7,21) if sealed[y])
    if MODE=='moon' and nsealed>=2 and g('moons')>0 or nsealed>=9 and g('moons')>0 or (nsealed>=1 and g('moons')>0 and sum(any(r) for r in bd)>14):
        h0=v.mem(0x200,0x2fb); mo=g('moons'); v.joy(1); fr(1); v.joy(0); moonuse+=1
        if moonuse==1:
            fr(26); v.shot(out+'_wave.png')
        print('moon: harbour %d, %d gold rows, score %d'%(g('harb')+1,nsealed,sc),end='',flush=True)
        kk=v.bp(L['fits']); pc=v.run_to_stop()
        while names.get(pc)=='payout': sizes[('moon',b('nrows'),b('chain'))]+=1; pc=v.run_to_stop()
        v.bpdel(kk); kk=v.bp(L['turn']); pc=v.run_to_stop(); v.bpdel(kk)
        if names.get(pc)=='cleared': print(' -> cleared'); continue
        assert b('moons') in (mo-1,mo),(mo,b('moons'))
        sl=v.mem(L['sealed'],L['sealed']+20); assert not any(sl[7:])
        print(' ->',int(v.mem(L['score'],L['score']+2).hex())); fr(1)
        m=v.mem(0x200,0x2fb); bd=[list(m[y*12:y*12+12]) for y in range(21)]
    r=best(bd,t)
    if MODE=='bad': r=(0,random.randrange(4),random.randrange(2,7),0)
    if r:
        s,q,x,y=r
        for i in range(q):
            tap(16)
        for i in range(14):
            z=v.mem(L['px'],L['px'])[0]; z=z-256 if z>127 else z
            if z==x: break
            tap(4 if z>x else 8)
    if pieces==3:   # is every video frame served while the piece is being moved?
        a=b('frame')
        for i in range(10): tap(4 if i&1 else 8)
        d=(b('frame')-a)&255; print('20 game turns took',d,'video frames'); assert d<=21
        fr(1)
    v.joy(2)
v.shot(out+'_end.png'); print('sweeps (rows, chain):',dict(sizes))
print('pieces %d, game over %s, moons used %d, score %d, harbour %d, %.0fs'%(pieces,over,moonuse,prevscore,b('harb')+1,time.time()-t0))
if over:
    v.joy(0); 
    for n in list(ev.values())+[nb]: v.bpdel(n)
    k=v.bp(L['title']); 
    fr(200); v.joy(16); v.run_to_stop(); v.bpdel(k); v.joy(0); fr(20); v.shot(out+'_title2.png'); assert v.mem(L['best'],L['best']+2)==v.mem(L['score'],L['score']+2); print('back at the title, best score kept')
v.quit()
