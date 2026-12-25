#!/usr/bin/env python3
"""Generates build/assets.inc (character set, pictures, shapes, tune) for marea.asm."""
import math,sys
out=[]
def emit(label,data,per=16):
    out.append(label)
    data=list(data)
    for i in range(0,len(data),per):
        out.append('        .byte '+','.join('$%02x'%(b&255) for b in data[i:i+per]))
def hires(rows): return [int(r.replace('#','1').replace('.','0').ljust(8,'0'),2) for r in rows]
def multi(rows): return [sum(int(c)<<(6-2*i) for i,c in enumerate(r)) for r in rows]
chars={}; order=[]
def add(name,data):
    assert len(data)==8,(name,len(data)); chars[name]=len(order); order.append(data)
def addimg(name,rows,f,w):
    """cut a picture into characters, left to right, top to bottom"""
    n=0
    for y in range(0,len(rows),8):
        for x in range(0,len(rows[0]),w):
            add('%s%d'%(name,n),f([r[x:x+w] for r in rows[y:y+8]])); n+=1

add('blank',[0]*8)
# ---- lettering: 5x7, drawn for this game, thickened to two pixels when packed
F='''
A .###. #...# #...# ##### #...# #...# #...#
B ####. #...# ####. #...# #...# #...# ####.
C .#### #.... #.... #.... #.... #.... .####
D ###.. #..#. #...# #...# #...# #..#. ###..
E ##### #.... #.... ####. #.... #.... #####
F ##### #.... #.... ####. #.... #.... #....
G .#### #.... #.... #..## #...# #...# .####
H #...# #...# #...# ##### #...# #...# #...#
I .###. ..#.. ..#.. ..#.. ..#.. ..#.. .###.
J ....# ....# ....# ....# #...# #...# .###.
K #...# #..#. #.#.. ##... #.#.. #..#. #...#
L #.... #.... #.... #.... #.... #.... #####
M #...# ##.## #.#.# #.#.# #...# #...# #...#
N #...# ##..# #.#.# #..## #...# #...# #...#
O .###. #...# #...# #...# #...# #...# .###.
P ####. #...# #...# ####. #.... #.... #....
Q .###. #...# #...# #...# #.#.# #..#. .##.#
R ####. #...# #...# ####. #.#.. #..#. #...#
S .#### #.... #.... .###. ....# ....# ####.
T ##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#..
U #...# #...# #...# #...# #...# #...# .###.
V #...# #...# #...# #...# .#.#. .#.#. ..#..
W #...# #...# #...# #.#.# #.#.# ##.## #...#
X #...# #...# .#.#. ..#.. .#.#. #...# #...#
Y #...# #...# .#.#. ..#.. ..#.. ..#.. ..#..
Z ##### ....# ...#. ..#.. .#... #.... #####
0 .###. #...# #..## #.#.# ##..# #...# .###.
1 ..#.. .##.. ..#.. ..#.. ..#.. ..#.. .###.
2 .###. #...# ....# ..##. .#... #.... #####
3 ####. ....# ....# .###. ....# ....# ####.
4 #..#. #..#. #..#. ##### ...#. ...#. ...#.
5 ##### #.... ####. ....# ....# #...# .###.
6 .###. #.... #.... ####. #...# #...# .###.
7 ##### ....# ...#. ..#.. ..#.. .#... .#...
8 .###. #...# #...# .###. #...# #...# .###.
9 .###. #...# #...# .#### ....# ....# .###.
. ..... ..... ..... ..... ..... ..#.. ..#..
! ..#.. ..#.. ..#.. ..#.. ..#.. ..... ..#..
- ..... ..... ..... .###. ..... ..... .....
, ..... ..... ..... ..... ..#.. ..#.. .#...
/ ....# ....# ...#. ..#.. .#... #.... #....
'''
for l in F.strip().split('\n'):
    p=l.split(); g=[]
    for r in p[1:]:
        v=int(r.replace('#','1').replace('.','0'),2)<<2
        g.append((v|v>>1)&0x7f)
    add('chr'+p[0],g+[0])
FONT=len(order)
# ---- the well
add('empty',hires(['........']*3+['...#....']+['........']*4))
add('ghost',hires(['.#.#.#..','#.....#.','........','#.....#.','........','#.....#.','.#.#.#..','........']))
T=[ # one look per piece: 0 clear, 1 light, 2 shade, 3 body
 '1113 1332 1332 1332 1332 1332 1332 2222',   # plank
 '1111 3333 3333 2222 1111 3333 3333 2222',   # beam
 '1113 1332 1322 1332 1132 1332 1332 2222',   # hook
 '1111 1332 1332 2222 1111 1332 1332 2222',   # crate
 '1133 1133 2222 1133 1133 1133 2222 1132',   # crate, mirrored
 '1111 1332 3113 1331 3333 3223 3322 2222',   # hull
 '1111 1322 1322 2222 1111 3213 3213 2222',   # pier
 '1333 1112 1332 1112 1332 1112 1332 2222',   # anchor
 '0110 1321 3323 3232 2333 3232 1323 2222']   # wreck
for i,t in enumerate(T): add('tile%d'%i,multi(t.split()))
add('gold',multi('1111 1333 1333 1333 1333 1333 1333 2222'.split()))
add('foam',multi('0100 1011 0110 1101 0111 1010 0101 0010'.split()))
add('poleL',multi('0132 0132 0132 0132 0132 0132 0132 2222'.split()))
add('poleR',multi('1320 1320 1320 1320 1320 1320 1320 2222'.split()))
add('capL',multi('0000 0000 0010 0111 0133 0132 0132 0132'.split()))
add('capR',multi('0000 0000 0100 1110 1330 1320 1320 1320'.split()))
add('quay',multi('1111 3332 3332 2222 1113 3233 3233 2222'.split()))
# ---- quadrant blocks for the title 
for q in range(16):
    a=(0xf0 if q&1 else 0)|(0x0f if q&2 else 0); b=(0xf0 if q&4 else 0)|(0x0f if q&8 else 0)
    add('quad%d'%q,[a]*4+[b]*4)
# ---- crane
add('truss',hires(['########','.#...#..','..#.#...','...#....','..#.#...','.#...#..','########','........']))
add('trussE',hires(['######..','.#...##.','..#.#.#.','...#..#.','..#.#.#.','.#...##.','######..','...#....']))
add('cable',hires(['...#....']*8))
add('hook',hires(['...#....','..###...','..###...','...#....','.#.#....','.#..#...','..##....','........']))
add('star',hires(['........','...#....','..###...','...#....','........','........','........','........']))
add('luna',hires(['..####..','.#####..','####....','####....','####....','.#####..','..####..','........']))
add('up',hires(['...#....','..###...','.#####..','...#....','...#....','...#....','...#....','........']))
add('down',hires(['...#....','...#....','...#....','...#....','.#####..','..###...','...#....','........']))
# ---- lighthouse: 3 characters wide
L='''
000000000000
000001200000
000013320000
000133332000
000011120000
000010020000
000010020000
001111112000
000222220000
000133320000
000133320000
000133320000
000133320000
001333332000
001333332000
001333332000'''.split()
addimg('lamp',L,multi,4)
addimg('tower',['001333332000']*4+['013333332000']*4,multi,4)
add('rockL',multi('0000 0001 0013 0133 0132 1323 1332 3323'.split()))
add('rockM',multi('1111 3332 3323 3233 2332 3323 3233 2332'.split()))
add('rockR',multi('0000 1000 3200 3320 2320 3232 3322 2332'.split()))
# ---- houses
add('roofL',multi('0000 0001 0001 0013 0013 0133 0133 1333'.split()))
add('roofR',multi('0000 2000 2000 3200 3200 3320 3320 3332'.split()))
add('wallL',multi('2222 1333 1311 1311 1322 1333 1333 1333'.split()))
add('wallR',multi('2222 3332 1132 1132 2232 3332 3332 3332'.split()))
# ---- pictures that are written into the character set while the game runs
BOATC=len(order)
for i in range(12): add('boat%d'%i,[0]*8)
MOONC=len(order)
for i in range(9): add('moon%d'%i,[0]*8)
assert len(order)<=128,len(order)
print('characters used:',len(order),file=sys.stderr)
for n,i in chars.items():
    if not n.startswith('chr'): out.append('c_%s = %d'%(n,i))
emit('charset',sum(order[:BOATC],[]))
out.append('CHARSET_LEN = %d'%(BOATC*8))
boat='''
0000001000000000
0000001100000000
0000001110000000
0000021111000000
0000021111100000
0000221111110000
0000221111111000
0002221111111100
0002222111111110
0000002000000000
1111112111111111
1333333333333332
0133333333333320
0133333333333320
0013333333333200
0002222222222000'''.split()
bb=[]
for c in range(4): bb+=multi([r[c*4:c*4+4] for r in boat])
emit('boatpic',bb)
# moon, 24x24, five phases from a thin crescent to full
mp=[]
for ph in range(5):
    k=[-0.72,-0.35,0.05,0.5,1.01][ph]
    rows=[]
    for y in range(24):
        r=''
        for x in range(24):
            dx,dy=(x-11.5)/11.2,(y-11.5)/11.2
            on=dx*dx+dy*dy<=1
            lit=on and -dx<=k*math.sqrt(max(0,1-dy*dy))
            crater=any((dx-a)**2+(dy-b)**2<c*c for a,b,c in [(.35,-.35,.17),(.5,.25,.13),(-.3,.2,.2),(-.1,-.55,.12),(.05,.6,.12)])
            dith=on and not lit and x%4==0 and y%4==(x//4%2)*2
            r+='#' if (lit and not (crater and (x+y)%2)) or dith else '.'
        rows.append(r)
    for cy in range(3):
        for cx in range(3): mp+=hires([r[cx*8:cx*8+8] for r in rows[cy*8:cy*8+8]])
emit('moonpics',mp)
# ---- title lettering
G={'M':'''##........##
###......###
####....####
##.##..##.##
##..####..##
##...##...##
##........##
##........##
##........##
##........##
##........##
##........##''','A':'''....####....
...######...
..###..###..
.###....###.
.##......##.
.##......##.
############
############
##........##
##........##
##........##
##........##''','R':'''#########...
##########..
##......###.
##.......##.
##......###.
##########..
#########...
##..###.....
##...###....
##....###...
##.....###..
##......###.''','E':'''###########.
###########.
##..........
##..........
##..........
#########...
#########...
##..........
##..........
##..........
###########.
###########.'''}
g=['..'.join(G[c].split('\n')[y] for c in 'MAREA') for y in range(12)]
W=len(g[0]); lg=[]
for y in range(0,12,2):
    for x in range(0,W,2):
        q=sum((g[y+dy][x+dx]=='#')<<(dy*2+dx) for dy in(0,1) for dx in(0,1))
        lg.append(chars['quad0']+q)
out.append('LOGO_W = %d'%(W//2)); emit('logo',lg)
# ---- the eight pieces, on a 3x3 grid, y in the high nibble
P=['01 11','01 11 21','10 11 21','00 10 01 11 02','10 20 11 21 22','00 20 01 11 21','00 01 02 12 22','00 10 20 11 12']
sh=[]
for p in P:
    c=[(int(a[0]),int(a[1])) for a in p.split()]
    for r in range(4):
        d=(c+[c[-1]]*5)[:5]; sh+=[y<<4|x for x,y in d]
        c=[(2-y,x) for x,y in c]
emit('shapes',sh)
# ---- harbours: wrecks lying in the well, bottom row last
WR=[[],['##........##'],['....####....','....####....'],['#..........#','##........##','###......###'],
 ['.##......##.','####....####'],['..#......#..','..##....##..'],['.....##.....','....####....','...######...'],
 ['##........##','###......###','####....####']]
wl=[];wh=[]
for w in WR:
    w=['.'*12]*(4-len(w))+w
    for r in w:
        v=int(r.replace('#','1').replace('.','0'),2); wh.append(v>>4); wl.append((v&15)<<4)
emit('wreckhi',wh); emit('wrecklo',wl)
# ---- sound: note 1 is A2 (110 Hz), TED counts down from 1024 at 110840 Hz
fr=[0]+[round(1024-110840.45/(110*2**(i/12))) for i in range(44)]
emit('notelo',[f&255 for f in fr]); emit('notehi',[f>>8 for f in fr])
N={'C':0,'C#':1,'D':2,'D#':3,'E':4,'F':5,'F#':6,'G':7,'G#':8,'A':9,'A#':10,'B':11}
def note(s): return N[s[:-1]]+12*int(s[-1])-(9+24)+1
EIGHTH=9; TR=5    # written in A minor, sounding a fourth higher
def bars(s,tr=TR,e=EIGHTH):
    o=[];last=0
    for t in s.replace('|',' ').split():
        n,d=t.split(':'); d=int(d)*e
        if d!=last: o.append(0x80|d); last=d
        o.append(0 if n=='-' else note(n)+tr)
    return o+[0x7f]
def arp(ch):
    A={'Am':'A2 E3 A3 C4 A3 E3','G':'G2 D3 G3 B3 G3 D3','F':'F2 C3 F3 A3 F3 C3','E':'E2 B2 E3 G#3 E3 B2','Dm':'D2 A2 D3 F3 D3 A2',
       'C':'C2 G2 C3 E3 C3 G2'}
    s=[]
    for c in ch.split():
        n=[note(k)+TR for k in A[c].split()]
        while min(n)<1: n=[k+12 for k in n]
        s+=n
    return [0x80|EIGHTH]+s+[0x7f]
pats={
 'mA':bars('A4:2 C5:1 E5:2 D5:1 | B4:2 D5:1 G4:3 | A4:2 C5:1 F5:2 E5:1 | E5:1 D5:1 B4:1 G#4:3'),
 'mB':bars('C5:2 E5:1 A5:3 | F5:2 D5:1 A4:3 | B4:1 C5:1 D5:1 E5:2 G#4:1 | A4:5 -:1'),
 'mC':bars('G5:2 E5:1 C5:2 E5:1 | D5:2 B4:1 G4:3 | C5:1 D5:1 E5:1 A5:2 G5:1 | F5:3 C5:3'),
 'mD':bars('F5:2 E5:1 D5:2 A4:1 | E5:2 C5:1 A4:3 | F4:1 A4:1 C5:1 B4:2 E5:1 | A4:6'),
 'mE':bars('A4:1 E4:1 A4:1 C5:1 A4:1 C5:1 | B4:1 G4:1 B4:1 D5:3 | C5:1 A4:1 C5:1 F5:1 C5:1 F5:1 | E5:3 B4:2 -:1'),
 'bA':arp('Am G F E'),'bB':arp('Am Dm E Am'),'bC':arp('C G Am F'),'bD':arp('Dm Am F Am'),
 'mW':bars('E4:1 A4:1 C5:1 E5:2 C5:1 E5:1 A5:4 -:6',e=7),'bW':bars('A3:3 E4:3 A4:5 -:6',e=7),
 'mO':bars('E5:2 D5:1 C5:2 B4:1 A4:2 G#4:1 A4:5 -:4',e=11),'bO':bars('A3:3 F3:3 E3:3 A3:5 -:4',tr=0,e=11)}
names=list(pats)
for n in names: emit('p_'+n,pats[n])
out.append('patlo   .byte '+','.join('<p_'+n for n in names)); out.append('pathi   .byte '+','.join('>p_'+n for n in names))
seq=[]; off={}
def song(n,s,loop=True):
    off[n]=len(seq); seq.extend(names.index(k) for k in s.split()); seq.append((0x80|off[n]) if loop else 0xff)
song('S0M','mA mB mA mB mC mD mE mB'); song('S0B','bA bB bA bB bC bD bA bB')
song('S1M','mW',0); song('S1B','bW',0); song('S2M','mO',0); song('S2B','bO',0)
emit('seq',seq)
emit('songm',[off['S0M'],off['S1M'],off['S2M']]); emit('songb',[off['S0B'],off['S1B'],off['S2B']])
for a in ('mA','mC'):  # sanity: every bar group must be 24 eighths
    t=0;d=0
    for b in pats[a][:-1]:
        if b&0x80: d=b&0x7f
        else: t+=d
    assert t==24*EIGHTH
open(sys.argv[1],'w').write('; made by tools/assets.py, do not edit\n'+'\n'.join(out)+'\n')
