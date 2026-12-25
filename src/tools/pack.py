#!/usr/bin/env python3
"""pack.py in out : byte-aligned LZ, optimal parse. Format: see boot.asm"""
import sys
d=open(sys.argv[1],'rb').read(); n=len(d)
INF=1<<30
def longest(i):
    """best match length for each distance class (near <=255, far)"""
    best={0:(0,0),1:(0,0)}
    j=d.rfind(d[i:i+2],0,i+1) if i+2<=n else -1
    while j>=0:
        l=2
        while l<65 and i+l<n and d[j+l]==d[i+l]: l+=1
        k=0 if i-j<256 else 1
        if l>best[k][0]: best[k]=(l,i-j)
        j=d.rfind(d[i:i+2],0,j+1) if j else -1
    return best
cost=[INF]*(n+1); cost[n]=0; how=[None]*n
for i in range(n-1,-1,-1):
    for l in range(1,min(127,n-i)+1):
        c=1+l+cost[i+l]
        if c<cost[i]: cost[i]=c; how[i]=('L',l,0)
    b=longest(i)
    for k in (0,1):
        for l in range(2,b[k][0]+1):
            c=2+k+cost[i+l]
            if c<cost[i]: cost[i]=c; how[i]=('M',l,b[k][1])
o=bytearray(); i=0; tr=[]
while i<n:
    t,l,q=how[i]
    if t=='L': o.append(l); o+=d[i:i+l]
    else: o+=bytes([0x80|l-2,q] if q<256 else [0xc0|l-2,q&255,q>>8])
    i+=l; tr.append((len(o),i))
o.append(0)
# unpacking runs upwards into the space the packed data itself sits in: check
src=0x4000-len(o)
for a,b in tr: assert 0x1000+b<=src+a,'unpacker would overwrite its input'
r=bytearray(); p=0
while o[p]:
    t=o[p]; p+=1
    if t<128: r+=o[p:p+t]; p+=t
    else:
        q=o[p]; p+=1
        if t&64: q|=o[p]<<8; p+=1
        for _ in range((t&63)+2): r.append(r[-q])
assert bytes(r)==d
open(sys.argv[2],'wb').write(o); print('packed %d -> %d bytes'%(n,len(o)))
