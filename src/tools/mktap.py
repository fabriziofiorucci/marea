#!/usr/bin/env python3
"""mktap.py in.prg out.tap NAME : C16/Plus4 ROM tape format as a .tap file.
Pulse lengths, leaders and block layout are those the C16 ROM's SAVE writes."""
import sys,struct
S,M,L=54,107,213        # full waves, in units of 8 TED clocks
def byte(b):
    o=[L,M]; p=1
    for i in range(8):
        v=b>>i&1; p^=v; o+=[M,S] if v else [S,M]
    return o+([M,S] if p else [S,M])
def block(data,leader):
    x=0
    for b in data: x^=b
    o=[S]*leader
    for copy in (0x80,0):
        for c in range(9,0,-1): o+=byte(copy|c)
        for b in data+bytes([x]): o+=byte(b)
        o+=[M]+([S]*193+[M]+[S]*242 if copy else [S]*193)
    return o
prg=open(sys.argv[1],'rb').read(); start=prg[0]|prg[1]<<8; data=prg[2:]
name=sys.argv[3].encode('ascii').ljust(16)[:16]
head=(struct.pack('<BHH',1,start,start+len(data))+name).ljust(192-1)
w=block(head+b' '*(192-len(head)),16384)
out=bytearray(w)
gap=round(0.55*886724); out+=bytes([0])+struct.pack('<I',gap)[:3]
out+=bytes(block(data,16384))
hdr=b'C16-TAPE-RAW'+bytes([1,2,0,0])+struct.pack('<I',len(out))   # version 1, C16, PAL
open(sys.argv[2],'wb').write(hdr+out)
t=(sum(out[:len(w)])+sum(block(data,16384)))*8/886724+gap/886724
print('%s: %d bytes of program, %d:%02d on tape'%(sys.argv[2],len(data),t//60,t%60))
