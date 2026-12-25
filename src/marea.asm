; ---------------------------------------------------------------------------
;  M A R E A                             a falling-cargo puzzle for the C16
;  7501/8501 + TED, stock 16 KB machine, PAL or NTSC.   64tass syntax.
;
;  Memory while the game runs
;    $0010-$008f  variables            $0200-$02fb  the well, 12 x 21 cells
;    $0334-$03ff  more variables       $0400-$07ff  character set
;    $0800-$0be7  colours              $0c00-$0fe7  screen
;    $1000-       this program         ($0314 is the only ROM vector used)
; ---------------------------------------------------------------------------
        .cpu "6502"
        .enc "marea"
        .cdef "  ",0
        .cdef "AZ",1
        .cdef "09",27
        .cdef "..",37
        .cdef "!!",38
        .cdef "--",39
        .cdef ",,",40
        .cdef "//",41

COLS    = 12
ROWS    = 21
WELLX   = 3             ; screen column of well column 0
WELLY   = 1             ; screen row of well row 0
QUAYLN   = 4+8*(ROWS+WELLY)      ; raster line where the quay starts
board   = $0200
chset   = $0400
colram  = $0800
screen  = $0c00
boatgfx = chset+c_boat0*8
moongfx = chset+c_moon0*8

SPLITX  = 36            ; beam position at which the wait for the border ends
SLACK   = 5             ; extra landings at low water
T_EMPTY = 0             ; tiles: 1-8 pieces, 9 wreck
T_WRECK = 9
T_GOLD  = 10
T_GHOST = 11
T_FOAM  = 12

I_UP=1
I_DOWN=2
I_LEFT=4
I_RIGHT=8
I_FIRE=16
I_DROP=32
I_PAUSE=64
I_QUIT=128

; --- zero page ($fb belongs to the ROM's interrupt entry) ------------------
        .virtual $10
sp       .word ?         ; screen pointer
pc      .word ?         ; colour pointer
q       .word ?         ; general pointer
mp      .word ?,?       ; music pattern pointers
tmp     .byte ?
tmp2    .byte ?
cnt     .byte ?
cx      .byte ?
cy      .byte ?
tile    .byte ?
frame   .byte ?         ; counts video frames
lastf   .byte ?
inp     .byte ?         ; what is held now
prs     .byte ?         ; what was pressed this frame
ptype    .byte ?         ; falling piece 0-7
next    .byte ?
px      .byte ?
py      .byte ?
rot     .byte ?
gy      .byte ?         ; where it would land
tx      .byte ?         ; position being tried
ty      .byte ?
tr      .byte ?
ox      .byte ?         ; position last drawn
oy      .byte ?
orot    .byte ?
ogy     .byte ?
shown   .byte ?         ; piece is on the screen
fallc   .byte ?
lockc   .byte ?
resets  .byte ?
das     .byte ?
dlock   .byte ?         ; "down" must be released first
seed    .word ?
bag     .byte ?
harb    .byte ?         ; harbour, counted from 0
hidx    .byte ?         ; harb and 7
period  .byte ?
goal    .byte ?         ; rows still to wash away
moons   .byte ?
tide    .byte ?         ; rows under water
tdir    .byte ?
tcnt    .byte ?
wy      .byte ?         ; water surface, raster line
wt      .byte ?         ; ... and where it is heading
wfast   .byte ?
chain   .byte ?
nrows   .byte ?
over    .byte ?
; raster split list
sn      .byte ?
si      .byte ?
stgt    .byte ?
; music
song    .byte ?
mon     .byte ?         ; music on
mord    .byte ?,?
mdur    .byte ?,?
mcnt    .byte ?,?
mlo     .byte ?,?
mhi     .byte ?,?
mgate   .byte ?,?
; effects
xt      .byte ?
xlo     .byte ?
xhi     .byte ?
xdl     .byte ?
xdh     .byte ?
xctl    .byte ?
boatrow .byte ?
boaty   .byte ?
phase   .byte ?
startl  .byte ?
btmp    .byte ?
bshift  .byte ?
msgt    .byte ?
quitf   .byte ?
sailing .byte ?
hiwater .byte ?         ; the tide has just reached its height
zpend   .byte ?
        .endv
        .cerror zpend>$90,"zero page full"

        .virtual $0334
sealed  .fill ROWS
score   .fill 3         ; BCD, high byte first
best    .fill 3
sline   .fill 14
sbg     .fill 14
shi     .fill 14
sshd    .fill 14
skyc    .fill 6
varend
        .endv
        .cerror varend>$0400,"variables full"

* = $1000
; ---------------------------------------------------------------------------
start   sei
        ldx #$ff
        txs
        ldx #$8f
        lda #0
-       sta $10-1,x
        dex
        bne -
        ldx #<(varend-sealed)
-       sta sealed-1,x
        dex
        bne -
        ; character set to $0400
        lda #<charset
        sta q
        lda #>charset
        sta q+1
        lda #<chset
        sta sp
        lda #>chset
        sta sp+1
        ldx #4
        ldy #0
-       lda (q),y
        sta (sp),y
        iny
        bne -
        inc q+1
        inc sp+1
        dex
        bne -
        lda $ff1d
        ora #1
        sta seed
        sta seed+1
        inc mon
        lda #QUAYLN-92
        sta wy
        sta wt
        lda #$ff
        sta phase
        sta boatrow
        jsr cls
        ; TED: 40 columns, multicolour text, characters from RAM at $0400
        lda $ff07
        and #$40
        ora #$18
        sta $ff07
        lda #$1b
        sta $ff06
        lda #$04
        sta $ff13
        lda #0
        sta $ff12
        lda #$08
        sta $ff14
        lda #$ff        ; no ROM cursor
        sta $ff0c
        sta $ff0d
        lda #0
        jsr setsky
        jsr mkspl
        lda #<irq
        sta $0314
        lda #>irq
        sta $0315
        lda #204
        sta $ff0b
        lda sn
        sta si
        lda #$02
        sta $ff0a
        sta $ff09
        lda #0
        jsr newsong
        cli

main    jsr title
        jsr game
        jmp main

; ---------------------------------------------------------------------------
;  interrupts: one list of raster splits per frame, then sound and tide
; ---------------------------------------------------------------------------
irq     lda $ff09
        sta $ff09
        ldx si
        cpx sn
        bcc split
        beq vbl
        ; line 254: the sky for the next picture
        lda skyc
        sta $ff15
        sta $ff19
        lda #$71
        sta $ff16
        lda #$00
        sta $ff17
        jsr mkspl
        ldx #0
        stx si
        jmp setirq

vbl     inc si
        lda #254
        sta $ff0b
        jsr tidemv
        jsr music
        inc frame
        jmp $fcbe

split   ldy sbg,x
        lda sshd,x
        sta tmpi
        lda shi,x
        sta tmpj
        lda sline,x
        sec
        sbc #1
        sta stgt
-       lda $ff1d       ; the line before the split ...
        cmp stgt
        bcc -
        bne late        ; (missed it: do it at once)
-       lda $ff1e       ; ... once the beam is past its start
        cmp #SPLITX
        bcs -
-       lda $ff1e       ; ... up to its right-hand border
        cmp #SPLITX
        bcc -
        sbc #SPLITX     ; take the jitter out: 0-8 cycles late
        lsr a
        lsr a
        cmp #10
        bcc +
        lda #9
+
        sta slide+1
slide   bpl *+2
        .byte $c9,$c9,$c9,$c9,$c9,$c9,$c9,$c5,$ea
late    sty $ff15
        sty $ff19
        lda #0
tmpj    = *-1
        sta $ff16
        lda #0
tmpi    = *-1
        sta $ff17
        inx
        stx si
        cpx sn
        beq last
        lda sline,x     ; next one so close that it is not worth leaving?
        sec
        sbc sline-1,x
        cmp #8
        bcc split
setirq  cpx sn
        beq last
        lda sline,x
        sec
        sbc #5
        .byte $2c
last    lda #204
        sta $ff0b
        jmp $fcbe

; build the list: sky bands down to the water, foam line, three depths
mkspl   lda frame
        lsr a
        lsr a
        lsr a
        and #7
        tay
        lda wy
        clc
        adc swell,y
        sta btmp
        ldx #0
        ldy #0
-       lda skyline,y
        clc
        adc #6
        cmp btmp
        bcs +
        sbc #5
        sta sline,x
        lda skyc+1,y
        sta sbg,x
        lda #$71
        sta shi,x
        lda #$00
        sta sshd,x
        inx
        iny
        cpy #5
        bne -
+       ldy #0
-       lda btmp
        clc
        adc seaoff,y
        cmp #196
        bcs +
        sta sline,x
        lda seacol,y
        sta sbg,x
        lda #$5d
        sta shi,x
        lda #$0e
        sta sshd,x
        inx
        iny
        cpy #4
        bne -
+       stx sn
        rts
swell   .char 0,0,1,1,1,0,0,-1
; Splits happen in the right-hand border of the line before.  On lines 3 and 4
; of every 8 the TED stops the processor, so none of these may fall there.
skyline .byte 40,72,104,128,152
seaoff  .byte 0,2,26,58
seacol  .byte $6d,$2d,$1d,$0d

; palette A (0-3) for the sky
setsky  asl a
        sta tmp
        asl a
        adc tmp
        tax
        ldy #0
-       lda skies,x
        sta skyc,y
        inx
        iny
        cpy #6
        bne -
        rts
skies   .byte $00,$0e,$0e,$1e,$14,$22   ; dusk
        .byte $00,$0e,$04,$1e,$14,$1b   ; still night
        .byte $04,$14,$14,$1b,$22,$28   ; red dawn
        .byte $00,$01,$01,$11,$11,$21   ; storm

; the sea moves towards wt, the logic only looks at "tide"
tidemv  lda wy
        cmp wt
        beq _done
        lda wfast
        bne +
        lda frame
        lsr a
        bcc _done
+       lda wy
        cmp wt
        bcc _ebb
        dec wy
        lda wfast
        beq _done
        lda wy
        cmp wt
        beq _done
        dec wy
        rts
_ebb    inc wy
_done   rts

; ---------------------------------------------------------------------------
;  sound: two-voice tune, effects borrow the second voice
; ---------------------------------------------------------------------------
newsong php
        sei
        sta song
        tax
        lda songm,x
        sta mord
        lda songb,x
        sta mord+1
        ldx #1
-       jsr nextpat
        lda #1
        sta mcnt,x
        dex
        bpl -
        plp
        rts

nextpat ldy mord,x
        lda seq,y
        bpl _pat
        cmp #$ff
        beq _end
        and #$7f
        sta mord,x
        jmp nextpat
_end    txa             ; the song is over: park on silence
        asl a
        tay
        lda #<silence
        sta mp,y
        lda #>silence
        sta mp+1,y
        rts
_pat    inc mord,x
        sta _mtmp
        txa
        asl a
        tay
        txa
        pha
        ldx #0
_mtmp    = *-1
        lda patlo,x
        sta mp,y
        lda pathi,x
        sta mp+1,y
        pla
        tax
        rts
silence .byte $ff,0,$7f

music   ldx #1
_v      dec mcnt,x
        beq _new
        lda mcnt,x
        cmp #2
        bne _nx
        lda #0
        sta mgate,x
        beq _nx
_new    txa
        asl a
        sta _btmp2
_rd     ldy #0
_btmp2   = *-1
        lda mp,y
        sta _q2
        lda mp+1,y
        sta _q2+1
        lda mp,y
        clc
        adc #1
        sta mp,y
        bcc +
        lda mp+1,y
        adc #0
        sta mp+1,y
+       lda $ffff
_q2      = *-2
        cmp #$7f
        bne +
        jsr nextpat
        jmp _rd
+       tay
        bpl _note
        and #$7f
        sta mdur,x
        jmp _rd
_note   lda notelo,y
        sta mlo,x
        lda notehi,y
        sta mhi,x
        tya
        beq +
        lda gate,x
+       sta mgate,x
        lda mdur,x
        sta mcnt,x
_nx     dex
        bpl _v
        ; to the TED
        lda mon
        beq +
        lda mgate
+       sta _ctl
        lda mlo
        sta $ff0e
        lda mhi
        sta $ff12       ; bit 2 stays 0: characters from RAM
        lda xt
        beq _tune2
        dec xt
        lda xlo
        sta $ff0f
        clc
        adc xdl
        sta xlo
        lda xhi
        and #3
        sta $ff10
        lda xhi
        adc xdh
        sta xhi
        lda xctl
        jmp _out
_tune2  lda mlo+1
        sta $ff0f
        lda mhi+1
        sta $ff10
        lda mon
        beq _out
        lda mgate+1
_out    ora #0
_ctl    = *-1
        ora #6
        sta $ff11
        rts
gate    .byte $10,$20

; play effect X
sfx     php
        sei
        lda fxt,x
        sta xt
        lda fxlo,x
        sta xlo
        lda fxhi,x
        sta xhi
        lda fxdl,x
        sta xdl
        lda fxdh,x
        sta xdh
        lda fxctl,x
        sta xctl
        plp
        rts
FX_MOVE=0
FX_ROT=1
FX_LOCK=2
FX_SEAL=3
FX_WASH=4
FX_MOON=5
FX_NO=6
fxt     .byte 2,4,6,16,34,44,8
fxlo    .byte $80,$00,$40,$80,$c0,$00,$00
fxhi    .byte $03,$03,$02,$02,$03,$01,$01
fxdl    .char 4,20,-40,18,-14,16,-10
fxdh    .char 0,0,-1,0,-1,0,-1
fxctl   .byte $20,$20,$40,$20,$40,$20,$20

; ---------------------------------------------------------------------------
;  once per frame: controls and scenery
; ---------------------------------------------------------------------------
wait    lda frame
-       cmp frame
        beq -
        jsr input
        jsr rnd
        jsr boat
        jsr moon
        jsr glint
        lda msgt
        beq +
        dec msgt
        bne +
        jsr clrmsg
+       rts

waitn   sta cnt         ; wait A frames
-       lda cnt
        pha
        jsr wait
        pla
        sta cnt
        dec cnt
        bne -
        rts

input   ldx #$ff        ; joysticks: port 1 has fire on bit 6, port 2 on 7
        stx $fd30
        lda #$fb
        sta $ff08
        lda $ff08
        eor #$ff
        tay
        and #$0f
        sta tmp
        tya
        and #$40
        beq +
        lda #I_FIRE
        ora tmp
        sta tmp
+       lda #$fd
        sta $ff08
        lda $ff08
        eor #$ff
        tay
        and #$0f
        ora tmp
        sta tmp
        tya
        bpl +
        lda #I_FIRE
        ora tmp
        sta tmp
+       ldx #nkeys-1    ; keyboard
-       lda keyrow,x
        sta $fd30
        lda #$ff
        sta $ff08
        lda $ff08
        and keybit,x
        bne +
        lda keyact,x
        ora tmp
        sta tmp
+       dex
        bpl -
        lda inp
        eor #$ff
        and tmp
        sta prs
        lda tmp
        sta inp
        ; S switches the tune, on its own edge
        lda #$fd
        sta $fd30
        lda #$ff
        sta $ff08
        lda $ff08
        and #$20
        cmp skey
        beq +
        sta skey
        tax
        bne +
        lda mon
        eor #1
        sta mon
+       rts
skey    .byte $20
;       cursor  down up  left right  Z   X   space M   P   Q   return
keyrow  .byte $df,$df,$bf,$bf,$fd,$fb,$7f,$ef,$df,$7f,$fe
keybit  .byte $01,$08,$01,$08,$10,$80,$10,$10,$02,$40,$02
keyact  .byte I_DOWN,I_FIRE,I_LEFT,I_RIGHT,I_FIRE,I_FIRE,I_DROP,I_UP,I_PAUSE,I_QUIT,I_FIRE
nkeys   = *-keyact

rnd     lda seed        ; 16-bit Galois register
        lsr seed+1
        ror seed
        bcc +
        lda seed+1
        eor #$b4
        sta seed+1
+       lda seed
        eor seed+1
        rts

; the boat rides on the water: 32 x 24 pixels redrawn at any height
boat    lda sailing
        bne +
        rts
+       lda wy
        sec
        sbc #4+14
        cmp boaty
        beq _anim
        sta boaty
        and #7
        sta bshift
        lda #0
        ldx #95
-       sta boatgfx,x
        dex
        bpl -
        ldx #0          ; source, 4 columns of 16 lines
        stx _btmp3
_col    ldy #0
_btmp3   = *-1
        lda colofs,y
        clc
        adc bshift
        tay
        lda #16
        sta cnt2
-       lda boatpic,x
        sta boatgfx,y
        inx
        iny
        dec cnt2
        bne -
        inc _btmp3
        cpx #64
        bne _col
        lda boaty
        lsr a
        lsr a
        lsr a
        cmp boatrow
        beq _anim
        pha
        lda boatrow
        bmi +
        lda #0
        jsr boatput
+       pla
        sta boatrow
        lda #1
        jsr boatput
_anim   rts
colofs  .byte 0,24,48,72

cnt2    .byte 0
; A=0 take the boat off row "boatrow", A=1 put it there
boatput sta tmp
        ldx #0
        lda boatrow
        sta cy
_r      ldy cy
        jsr rowptr
        ldy #BOATX
_c      lda tmp
        beq _blank
        lda bchars,x
_blank  ldy bcol,x
        sta (sp),y
        lda #$4a
        sta (pc),y
        inx
        cpx #12
        beq _x
        txa
        and #3
        bne _c
        inc cy
        bne _r
_x      rts
BOATX   = 21
bcol    .byte BOATX,BOATX+1,BOATX+2,BOATX+3,BOATX,BOATX+1,BOATX+2,BOATX+3,BOATX,BOATX+1,BOATX+2,BOATX+3
bchars  .byte c_boat0,c_boat3,c_boat6,c_boat9,c_boat1,c_boat4,c_boat7,c_boat10,c_boat2,c_boat5,c_boat8,c_boat11

; the moon fills as the tide comes in
moon    ldx hidx        ; phase = quarters of the way from 0 to high tide
        lda tide
        asl a
        asl a
        ldy #$ff
        sec
-       iny
        sbc l_high,x
        bcs -
        tya
        cmp #5
        bcc +
        lda #4
+       cmp phase
        beq _x
        sta phase
        tax
        lda moonlo,x
        sta q
        lda moonhi,x
        sta q+1
        ldy #71
-       lda (q),y
        sta moongfx,y
        dey
        bpl -
_x      rts
moonlo  .byte <moonpics,<(moonpics+72),<(moonpics+144),<(moonpics+216),<(moonpics+288)
moonhi  .byte >moonpics,>(moonpics+72),>(moonpics+144),>(moonpics+216),>(moonpics+288)

; a glint runs down the sealed rows, foam boils
glint   lda frame
        and #3
        bne _x
        lda frame
        lsr a
        lsr a
        and #15
        tax
        cpx #9
        bcs +
        lda goldpic-1,x
        cpx #0
        beq _g
        sta chset+c_gold*8-1,x
_g      cpx #8
        bcs +
        lda #$55
        sta chset+c_gold*8,x
+       ldx chset+c_foam*8
        ldy #0
-       lda chset+c_foam*8+1,y
        sta chset+c_foam*8,y
        iny
        cpy #7
        bne -
        stx chset+c_foam*8+7
_x      rts
goldpic = charset+c_gold*8

; ---------------------------------------------------------------------------
;  drawing
; ---------------------------------------------------------------------------
rowptr  lda scrlo,y     ; sp/pc = start of screen row Y
        sta sp
        sta pc
        lda scrhi,y
        sta sp+1
        sec
        sbc #4
        sta pc+1
        rts
scrlo   .byte <(screen+40*range(25))
scrhi   .byte >(screen+40*range(25))
rowofs  .byte COLS*range(ROWS)

plot    sta tile        ; tile A at well position cx,cy
        ldy cy
        iny
        jsr rowptr
        ldy tile
        lda tcol,y
        pha
        lda tchr,y
        pha
        lda cx
        clc
        adc #WELLX
        tay
        pla
        sta (sp),y
        pla
        sta (pc),y
        rts
tchr    .byte c_empty,c_tile0,c_tile1,c_tile2,c_tile3,c_tile4,c_tile5,c_tile6,c_tile7,c_tile8,c_gold,c_ghost,c_foam
tcol    .byte $16,$4a,$5b,$4c,$4d,$5f,$6e,$59,$6a,$39,$6f,$41,$79

cell    ldy cy          ; tile that belongs at cx,cy
        lda sealed,y
        bne +
        lda rowofs,y
        clc
        adc cx
        tay
        lda board,y
        rts
+       lda #T_GOLD
        rts

drawrow lda #COLS-1     ; well row cy
        sta cx
-       jsr cell
        jsr plot
        dec cx
        bpl -
        rts
drawall lda #ROWS-1
        sta cy
-       jsr drawrow
        dec cy
        bpl -
        rts

shapeix lda ptype        ; X = first cell of piece "ptype" turned "tr"
        asl a
        asl a
        adc tr
        sta tmp
        asl a
        asl a
        adc tmp
        tax
        lda #5
        sta cnt
        rts

; draw the piece at tx,ty,tr.  A: 0 = restore the well, else a tile
piece   sta tmp2
        jsr shapeix
-       lda shapes,x
        and #15
        clc
        adc tx
        sta cx
        lda shapes,x
        lsr a
        lsr a
        lsr a
        lsr a
        clc
        adc ty
        sta cy
        lda tmp2
        bne +
        jsr cell
+       jsr plot
        inx
        dec cnt
        bne -
        rts

; carry set if the piece does not fit at tx,ty,tr
fits    jsr shapeix
-       lda shapes,x
        and #15
        clc
        adc tx
        cmp #COLS
        bcs _no
        sta cx
        lda shapes,x
        lsr a
        lsr a
        lsr a
        lsr a
        clc
        adc ty
        cmp #ROWS
        bcs _no
        tay
        lda rowofs,y
        clc
        adc cx
        tay
        lda board,y
        bne _no
        inx
        dec cnt
        bne -
        clc
        rts
_no     sec
        rts

here    lda px
        sta tx
        lda py
        sta ty
        lda rot
        sta tr
        rts

hide    lda shown
        beq +
        lda #0
        sta shown
        lda ox
        sta tx
        lda orot
        sta tr
        lda ogy
        sta ty
        lda #0
        jsr piece
        lda oy
        sta ty
        lda #0
        jsr piece
+       rts

show    jsr hide
        jsr here
-       inc ty
        jsr fits
        bcc -
        dec ty
        lda ty
        sta gy
        sta ogy
        lda #T_GHOST
        jsr piece
        jsr here
        lda ptype
        clc
        adc #1
        jsr piece
        lda px
        sta ox
        lda py
        sta oy
        lda rot
        sta orot
        inc shown
        rts

cls     ldx #0
-       lda #c_blank
        sta screen,x
        sta screen+$100,x
        sta screen+$200,x
        sta screen+$2e8,x
        lda #$71
        sta colram,x
        sta colram+$100,x
        sta colram+$200,x
        sta colram+$2e8,x
        inx
        bne -
        lda #$ff
        sta boatrow
        sta boaty
        rts

; print list A/X: row, column, colour, text, $ff ... until row = $ff
print   sta q
        stx q+1
_str    ldy #0
        lda (q),y
        bmi _x
        tay
        jsr rowptr
        ldy #1
        lda (q),y
        sta tmp
        iny
        lda (q),y
        sta tmp2
        lda q
        clc
        adc #3
        sta q
        bcc +
        inc q+1
+       ldy #0
        ldx tmp
_ch     lda (q),y
        iny
        cmp #$ff
        beq _next
        sty tmp
        stx cnt
        ldy cnt
        sta (sp),y
        lda tmp2
        sta (pc),y
        inx
        ldy tmp
        bne _ch
_next   tya
        clc
        adc q
        sta q
        bcc _str
        inc q+1
        bne _str
_x      rts

; BCD byte A as two digits at (sp),y
bcd     pha
        lsr a
        lsr a
        lsr a
        lsr a
        jsr digit
        pla
        and #15
digit   clc
        adc #27
        sta (sp),y
        iny
        rts

; A (0-99) as two digits at (sp),y
dec2    ldx #0
-       cmp #10
        bcc +
        sbc #10
        inx
        bne -
+       pha
        txa
        jsr digit
        pla
        jmp digit

number  ldx #0          ; three BCD bytes from (q)
-       stx tmp
        txa
        sty tmp2
        tay
        lda (q),y
        ldy tmp2
        jsr bcd
        ldx tmp
        inx
        cpx #3
        bne -
        rts

showsc  lda #<score
        sta q
        lda #>score
        sta q+1
        ldy #2
        jsr rowptr
        ldy #18
        jsr number
        rts
showbst lda #<best
        sta q
        lda #>best
        sta q+1
        ldy #2
        jsr rowptr
        ldy #26
        jmp number

hud     ldy #9          ; rows to go
        jsr rowptr
        ldy #33
        lda goal
        jsr dec2
        ldy #10         ; moons in hand
        jsr rowptr
        ldy #33
        ldx #0
-       lda #c_blank
        cpx moons
        bcs +
        lda #c_luna
+       sta (sp),y
        lda #$67
        sta (pc),y
        iny
        inx
        cpx #5
        bne -
        ldx #c_up       ; which way the tide runs
        lda tdir
        bpl +
        ldx #c_down
+       txa
        pha
        ldy #11
        jsr rowptr
        ldy #33
        pla
        sta (sp),y
        lda #$73
        sta (pc),y
        rts

shownxt ldy #7          ; the crane's load
        sty cy
_r      ldy cy
        jsr rowptr
        ldy #18
        lda #c_blank
-       sta (sp),y
        iny
        cpy #21
        bne -
        inc cy
        lda cy
        cmp #10
        bne _r
        lda ptype
        pha
        lda next
        sta ptype
        lda #0
        sta tr
        lda #18-WELLX
        sta tx
        lda #7-WELLY
        sta ty
        lda ptype
        clc
        adc #1
        jsr piece
        pla
        sta ptype
        rts

clrmsg  ldy #24
        jsr rowptr
        ldy #39
        lda #c_blank
-       sta (sp),y
        dey
        bpl -
        rts
; message A/X for a while
say     pha
        txa
        pha
        jsr clrmsg
        pla
        tax
        pla
        jsr print
        lda #110
        sta msgt
        rts

; town, lighthouse, moon
scenery lda #<objs
        sta q
        lda #>objs
        sta q+1
_o      ldy #0
        lda (q),y       ; row, column, count, then char/colour pairs
        bmi _x
        tay
        jsr rowptr
        ldy #1
        lda (q),y
        sta tmp
        iny
        lda (q),y
        sta cnt
        iny
-       lda (q),y
        pha
        iny
        lda (q),y
        iny
        sty tmp2
        ldy tmp
        sta (pc),y
        pla
        sta (sp),y
        inc tmp
        ldy tmp2
        dec cnt
        bne -
        tya
        clc
        adc q
        sta q
        bcc _o
        inc q+1
        bne _o
_x      rts
MO      = $67
objs    .byte 1,35,3,c_moon0,MO,c_moon1,MO,c_moon2,MO
        .byte 2,35,3,c_moon3,MO,c_moon4,MO,c_moon5,MO
        .byte 3,35,3,c_moon6,MO,c_moon7,MO,c_moon8,MO
        .byte 12,36,3,c_lamp0,$6f,c_lamp1,$6f,c_lamp2,$6f
        .byte 13,36,3,c_lamp3,$4a,c_lamp4,$4a,c_lamp5,$4a
        .byte 14,36,3,c_tower0,$61,c_tower1,$69,c_tower2,$61
        .byte 15,36,3,c_tower0,$3a,c_tower1,$3a,c_tower2,$3a
        .byte 16,36,3,c_tower0,$69,c_tower1,$69,c_tower2,$69
        .byte 17,36,3,c_tower0,$3a,c_tower1,$3a,c_tower2,$3a
        .byte 18,36,3,c_tower0,$69,c_tower1,$69,c_tower2,$69
        .byte 19,36,3,c_tower0,$3a,c_tower1,$3a,c_tower2,$3a
        .byte 20,36,3,c_tower0,$69,c_tower1,$69,c_tower2,$69
        .byte 21,35,5,c_rockL,$39,c_rockM,$39,c_rockM,$39,c_rockM,$39,c_rockR,$39
        .byte 17,27,2,c_roofL,$3a,c_roofR,$3a
        .byte 18,27,4,c_wallL,$5f,c_wallR,$5f,c_roofL,$4a,c_roofR,$4a
        .byte 19,27,6,c_wallL,$5f,c_wallR,$5f,c_wallL,$5a,c_wallR,$5a,c_roofL,$2a,c_roofR,$2a
        .byte 20,27,6,c_wallL,$5f,c_wallR,$5f,c_wallL,$5a,c_wallR,$5a,c_wallL,$5b,c_wallR,$5b
        .byte 21,27,6,c_wallL,$5f,c_wallR,$5f,c_wallL,$5a,c_wallR,$5a,c_wallL,$5b,c_wallR,$5b
        .byte $ff

quay    ldy #22         ; quayside right across the screen
        jsr rowptr
        ldy #39
-       lda #c_quay
        sta (sp),y
        lda #$39
        sta (pc),y
        dey
        bpl -
        rts

; the playing screen
layout  jsr cls
        jsr quay
        jsr scenery
        lda #1
        sta cy
_p      ldy cy          ; mooring poles either side of the well
        jsr rowptr
        lda cy
        cmp #1
        bne +
        lda #c_capL
        ldx #c_capR
        bne _pp
+       lda #c_poleL
        ldx #c_poleR
_pp     ldy #WELLX-1
        sta (sp),y
        txa
        ldy #WELLX+COLS
        sta (sp),y
        lda #$2a
        sta (pc),y
        ldy #WELLX-1
        sta (pc),y
        inc cy
        lda cy
        cmp #22
        bne _p
        ldy #5          ; the crane
        jsr rowptr
        ldy #16
-       lda #c_truss
        cpy #19
        bcc +
        lda #c_trussE
+       sta (sp),y
        lda #$47
        sta (pc),y
        iny
        cpy #20
        bne -
        ldy #6
        jsr rowptr
        ldy #19
        lda #c_hook
        sta (sp),y
        lda #$61
        sta (pc),y
        lda #<t_play
        ldx #>t_play
        jsr print
        lda hidx        ; name of the harbour
        asl a
        tax
        lda names,x
        pha
        lda names+1,x
        tax
        pla
        jsr print
        ldy #6
        jsr rowptr
        ldy #34
        lda harb
        clc
        adc #1
        jsr dec2
        jsr showsc
        jsr showbst
        jsr drawall
        lda #1
        sta sailing
        jmp hud

t_play  .byte 1,18,$53
        .text "SCORE",$ff
        .byte 1,26,$53
        .text "BEST",$ff
        .byte 6,26,$57
        .text "HARBOUR",$ff
        .byte 9,26,$53
        .text "TO GO",$ff
        .byte 10,26,$53
        .text "MOONS",$ff
        .byte 11,26,$53
        .text "TIDE",$ff
        .byte $ff

names   .word n0,n1,n2,n3,n4,n5,n6,n7
n0      .byte 7,26,$71
        .text "CAMOGLI",$ff,$ff
n1      .byte 7,26,$71
        .text "CHIOGGIA",$ff,$ff
n2      .byte 7,26,$71
        .text "PROCIDA",$ff,$ff
n3      .byte 7,26,$71
        .text "ALGHERO",$ff,$ff
n4      .byte 7,26,$71
        .text "TRANI",$ff,$ff
n5      .byte 7,26,$71
        .text "CEFALU",$ff,$ff
n6      .byte 7,26,$71
        .text "MARATEA",$ff,$ff
n7      .byte 7,26,$71
        .text "VENEZIA",$ff,$ff

; per harbour: fall speed, low and high tide, landings per tide step,
; rows to wash away, sky
l_per   .byte 38,33,28,24,20,16,13,10
l_low   .byte 0,0,1,0,0,0,2,0
l_high  .byte 6,5,7,4,8,3,6,9
l_step  .byte 1,1,1,1,1,1,1,1
l_goal  .byte 6,8,8,10,10,12,12,14
l_sky   .byte 0,1,2,3,0,1,2,3

; ---------------------------------------------------------------------------
;  title
; ---------------------------------------------------------------------------
title   lda #0
        jsr setsky
        lda #0
        sta wfast
        sta msgt
        sta sailing
        lda #14
        sta tide
        lda #0
        jsr cls
        jsr newsong0
        lda #QUAYLN-92
        sta wt
        lda #<logo
        sta q
        lda #>logo
        sta q+1
        lda #0
        sta tmp
_r      lda tmp
        clc
        adc #5
        tay
        jsr rowptr
        lda sp
        clc
        adc #3
        sta sp
        sta pc
        ldy #LOGO_W-1
-       lda (q),y
        sta (sp),y
        ldx tmp
        lda logoc,x
        sta (pc),y
        dey
        bpl -
        lda q
        clc
        adc #LOGO_W
        sta q
        bcc +
        inc q+1
+       inc tmp
        lda tmp
        cmp #6
        bne _r
        ldx #26         ; stars
-       lda starlo,x
        sta q
        lda starhi,x
        sta q+1
        ldy #0
        lda #c_star
        sta (q),y
        dex
        bpl -
        ldx #11         ; the moon
-       lda mscr,x
        beq +
        tay
        lda mchr,x
        sta screen+40,y
        lda #MO
        sta colram+40,y
+       dex
        bpl -
        lda #<t_title
        ldx #>t_title
        jsr print
        ldy #1
        jsr rowptr
        ldy #8
        lda #<best
        sta q
        lda #>best
        sta q+1
        jsr number
        lda #0
        sta cnt3
        sta page
_loop   lda frame
        lsr a
        bcs _same
        dec cnt3
        lda cnt3
        cmp #$ff
        bne _same
        lda #200
        sta cnt3
        ldx page
        lda pagelo,x
        pha
        lda pagehi,x
        inx
        cpx #3
        bcc +
        ldx #0
+       stx page
        tax
        pla
_pr     jsr print
_same   ldy #14
        jsr rowptr
        ldy #25
        lda startl
        clc
        adc #28
        sta (sp),y
        jsr wait
        lda frame       ; the sea breathes behind the letters
        and #$7f
        bne +
        lda wt
        eor #(QUAYLN-92)^(QUAYLN-108)
        sta wt
+       lda prs
        and #I_RIGHT
        beq +
        ldx startl
        inx
        txa
        and #7
        sta startl
+       lda prs
        and #I_LEFT
        beq +
        ldx startl
        dex
        txa
        and #7
        sta startl
+       lda prs
        and #I_FIRE|I_DROP
        beq _loop
        rts
cnt3    .byte 0
page    .byte 0
logoc   .byte $71,$77,$67,$57,$52,$42
newsong0 lda song
        beq +
        lda #0
        jmp newsong
+       rts
stars   = [screen+3,screen+82,screen+58,screen+144,screen+30,screen+171,screen+127,screen+108,screen+198,screen+22,screen+72,screen+179,screen+135,screen+93,screen+38,screen+161,screen+191,screen+12,screen+280,screen+399,screen+279,screen+401,screen+358,screen+149,screen+64,screen+101,screen+121]
starlo  .byte <stars
starhi  .byte >stars
mscr    .byte 34,35,36,0,74,75,76,0,114,115,116,0
mchr    .byte c_moon0,c_moon1,c_moon2,0,c_moon3,c_moon4,c_moon5,0,c_moon6,c_moon7,c_moon8,0

t_title .byte 1,3,$47
        .text "BEST",$ff
        .byte 12,6,$71
        .text "THE TIDE CLEARS THE CARGO",$ff
        .byte 14,8,$67
        .text "START AT HARBOUR 1",$ff
        .byte 24,9,$67
        .text "PRESS FIRE TO SET SAIL",$ff
        .byte $ff
t_rule  .byte 16,3,$63
        .text "FILL A ROW TO TURN IT TO GOLD.    ",$ff
        .byte 18,3,$71
        .text "HIGH TIDE WASHES SUNKEN GOLD AWAY.",$ff
        .byte 20,3,$71
        .text "MORE ROWS IN ONE TIDE PAY MORE.   ",$ff
        .byte 22,3,$71
        .text "SPEND A MOON TO CALL A GIANT WAVE.",$ff
        .byte $ff
t_joy   .byte 16,3,$63
        .text "JOYSTICK, EITHER PORT             ",$ff
        .byte 18,3,$71
        .text "LEFT, RIGHT - MOVE   DOWN - SINK  ",$ff
        .byte 20,3,$71
        .text "FIRE - TURN                       ",$ff
        .byte 22,3,$71
        .text "UP - SPEND A MOON                 ",$ff
        .byte $ff
t_keys  .byte 16,3,$63
        .text "CURSOR KEYS - MOVE, SINK, TURN    ",$ff
        .byte 18,3,$71
        .text "Z, X - TURN   SPACE - DROP        ",$ff
        .byte 20,3,$71
        .text "M - SPEND A MOON                  ",$ff
        .byte 22,3,$71
        .text "P - PAUSE     S - MUSIC ON/OFF    ",$ff
        .byte $ff
pagelo  .byte <t_rule,<t_joy,<t_keys
pagehi  .byte >t_rule,>t_joy,>t_keys

; ---------------------------------------------------------------------------
;  the game
; ---------------------------------------------------------------------------
game    lda #0
        sta score
        sta score+1
        sta score+2
        sta bag
        sta over
        sta quitf
        sta shown
        lda #2
        sta moons
        lda startl
        sta harb
        jsr draw1
        sta next

harbour lda harb        ; ---- arrive at a harbour
        and #7
        sta hidx
        tax
        lda l_sky,x
        jsr setsky
        ldx hidx
        lda l_per,x
        ldy harb
        cpy #8
        bcc +
        lsr a           ; second voyage: nearly twice as fast
        adc #2
+       sta period
        lda l_goal,x
        sta goal
        lda l_low,x
        sta tide
        lda #1
        sta tdir
        lda #<-SLACK
        sta tcnt
        lda #0
        sta wfast
        jsr settide
        lda #0
        ldx #COLS*ROWS
-       sta board-1,x
        dex
        bne -
        ldx #ROWS-1
-       sta sealed,x
        dex
        bpl -
        lda hidx        ; wrecks in the bottom four rows
        asl a
        asl a
        tax
        lda #0
        sta cy
        ldy #COLS*(ROWS-4)
_wr     lda wreckhi,x
        sta tmp
        lda wrecklo,x
        sta tmp2
        lda #COLS
        sta cnt
-       asl tmp2
        rol tmp
        bcc +
        lda #T_WRECK
        sta board,y
+       iny
        dec cnt
        bne -
        inx
        inc cy
        lda cy
        cmp #4
        bne _wr
        jsr layout
        lda #<m_go
        ldx #>m_go
        jsr say

newpce  lda next        ; ---- next piece
        sta ptype
        jsr draw1
        sta next
        jsr shownxt
        lda #4
        sta px
        lda #0
        sta py
        sta rot
        sta fallc
        sta lockc
        sta resets
        sta das
        lda inp
        and #I_DOWN
        sta dlock
        jsr here
        jsr fits
        bcc +
        jmp gover
+       jsr show

turn    jsr wait        ; ---- every frame
        lda prs
        and #I_PAUSE
        beq +
        jsr pause
        lda quitf
        beq +
        rts
+       lda prs
        and #I_UP
        beq +
        jsr usemoon
        lda goal
        bne +
        jmp cleared
+
        ; sideways, with auto-repeat
        lda inp
        and #I_LEFT|I_RIGHT
        beq _nomove
        cmp #I_LEFT|I_RIGHT
        beq _nomove
        sta tmp2
        lda prs
        and #I_LEFT|I_RIGHT
        beq _held
        lda #11
        sta das
        bne _go
_held   dec das
        bne _moved
        lda #3
        sta das
_go     jsr here
        lda tmp2
        and #I_LEFT
        beq _r
        dec tx
        jmp +
_r      inc tx
+       jsr fits
        bcs _moved
        lda tx
        sta px
        jsr touched
        lda prs
        and #I_LEFT|I_RIGHT
        beq _moved
        ldx #FX_MOVE
        jsr sfx
_moved
_nomove
        ; turning, nudged off walls and cargo
        lda prs
        and #I_FIRE
        beq _noturn
        ldy #0
_kick   sty kick
        jsr here
        ldx rot
        inx
        txa
        and #3
        sta tr
        ldy kick
        lda px
        clc
        adc kickx,y
        sta tx
        lda py
        clc
        adc kicky,y
        bmi _nextk
        sta ty
        jsr fits
        bcc _turned
_nextk  ldy kick
        iny
        cpy #6
        bne _kick
        beq _noturn
_turned lda tx
        sta px
        lda ty
        sta py
        lda tr
        sta rot
        jsr touched
        ldx #FX_ROT
        jsr sfx
_noturn
        lda prs
        and #I_DROP
        beq +
        lda gy
        sec
        sbc py
        jsr addlow
        lda gy
        sta py
        jsr show
        jmp land
+
        ; gravity; cargo sinks more slowly under water
        inc fallc
        lda inp
        and #I_DOWN
        bne +
        sta dlock
+       cmp #0
        beq _slow
        lda dlock
        bne _slow
        lda fallc
        cmp #2
        bcc _air
        bcs _drop
_slow   lda py
        clc
        adc tide
        cmp #ROWS-1
        lda period
        bcc +
        lsr a
        adc period
+       cmp fallc
        beq _drop
        bcc _drop
_air    jmp _lockt
_drop   lda #0
        sta fallc
        jsr here
        inc ty
        jsr fits
        bcs _lockt
        inc py
        jsr show
        lda inp
        and #I_DOWN
        beq +
        lda dlock
        bne +
        lda #1
        jsr addlow
+       jmp turn
_lockt  lda py          ; resting on something: half a second to adjust
        cmp gy
        bne _fly
        inc lockc
        lda lockc
        cmp #24
        bcs land
        lda inp
        and #I_DOWN
        beq +
        lda dlock
        bne +
        lda lockc
        cmp #10
        bcs land
+       jmp turn
_fly    lda #0
        sta lockc
        jmp turn
kickx   .char 0,1,-1,0,2,-2
kicky   .char 0,0,0,-1,0,0
kick    .byte 0

touched jsr show        ; moved: the landing clock starts again, 10 times
        lda resets
        cmp #10
        bcs +
        inc resets
        lda #0
        sta lockc
+       rts

land    lda #0          ; ---- the piece comes to rest
        sta shown
        jsr here
        jsr shapeix
-       lda shapes,x
        and #15
        clc
        adc tx
        sta cx
        lda shapes,x
        lsr a
        lsr a
        lsr a
        lsr a
        clc
        adc ty
        tay
        lda rowofs,y
        adc cx
        tay
        lda ptype
        clc
        adc #1
        sta board,y
        inx
        dec cnt
        bne -
        ldx #FX_LOCK
        jsr sfx
        jsr seal
        jsr ebbflow
        lda hiwater     ; only full moon and high water take the gold
        beq +
        jsr sweep
+       lda goal
        beq cleared
        jmp newpce

cleared jsr hide        ; ---- harbour finished
        lda #<m_clr
        ldx #>m_clr
        jsr say
        lda #1
        jsr newsong
        ldx harb        ; 500 for each harbour so far
        cpx #15
        bcc +
        ldx #15
+       inx
-       lda #$05
        jsr addhund
        dex
        bne -
        jsr showsc
        lda #1          ; the sea takes the rest
        sta wfast
        lda #60
        sta wt
        lda #ROWS-1
        sta cy
-       lda #T_FOAM
        jsr fillrow
        lda cy
        pha
        lda #3
        jsr waitn
        pla
        sta cy
        lda #T_EMPTY
        jsr fillrow
        dec cy
        bpl -
        lda #60
        jsr waitn
        lda moons
        cmp #5
        bcs +
        inc moons
+       inc harb
        lda harb
        cmp #8
        bne +
        jsr finale
+       lda harb
        cmp #99
        bcc +
        lda #98
        sta harb
+       jsr newsong0
        jmp harbour

fillrow pha
        lda #COLS-1
        sta cx
        pla
-       pha
        jsr plot
        pla
        dec cx
        bpl -
        rts

finale  lda #0
        sta sailing
        jsr cls
        jsr quay
        lda #<t_fin
        ldx #>t_fin
        jsr print
        lda #QUAYLN-28
        sta wt
        ldx #3
-       txa
        pha
        lda #100
        jsr waitn
        pla
        tax
        dex
        cpx #1          ; the boat comes in once the water has gone down
        bne +
        stx sailing
+       txa
        bne -
        rts
t_fin   .byte 5,7,$67
        .text "YOU MADE EVERY HARBOUR",$ff
        .byte 8,5,$71
        .text "THE SEA KNOWS YOUR NAME NOW",$ff
        .byte 11,5,$71
        .text "THE SECOND VOYAGE IS FASTER",$ff
        .byte $ff

gover   lda #2          ; ---- the well is full
        jsr newsong
        jsr newbest
        lda #<m_over
        ldx #>m_over
        jsr print
        lda #0
        sta msgt
        lda #ROWS-1
        sta cy
-       lda #T_WRECK
        jsr fillrow
        lda cy
        pha
        lda #3
        jsr waitn
        pla
        sta cy
        dec cy
        bpl -
        lda #50
        jsr waitn
-       jsr wait
        lda prs
        and #I_FIRE|I_DROP
        beq -
        rts

newbest ldx #0
-       lda score,x
        cmp best,x
        bcc _x
        bne _take
        inx
        cpx #3
        bne -
_x      rts
_take   ldx #2
-       lda score,x
        sta best,x
        dex
        bpl -
        rts

pause   lda mon
        pha
        lda #0
        sta mon
        sta msgt
        jsr clrmsg
        lda #<m_pause
        ldx #>m_pause
        jsr print
-       jsr wait
        lda prs
        bmi _quit
        and #I_PAUSE|I_FIRE
        beq -
        jsr clrmsg
_back   pla
        sta mon
        lda #0
        sta prs
        rts
_quit   jsr newbest
        inc quitf
        bne _back

; draw from a bag that holds each piece once
draw1   lda bag
        bne +
        lda #$ff
        sta bag
+       jsr rnd
        and #7
        tax
-       lda bitval,x
        and bag
        bne +
        inx
        txa
        and #7
        tax
        bpl -
+       eor bag
        sta bag
        txa
        rts
bitval    .byte 1,2,4,8,16,32,64,128

settide lda tide        ; water line for "tide" rows
        asl a
        asl a
        asl a
        eor #$ff
        sec
        adc #QUAYLN-4
        sta wt
        rts

; every l_step landings the tide moves one row; hiwater is set as it turns
ebbflow ldx hidx
        lda #0
        sta hiwater
        inc tcnt
        lda tcnt
        bmi _x
        cmp l_step,x
        bcc _x
        lda #0
        sta tcnt
        lda tide
        clc
        adc tdir
        sta tide
        cmp l_high,x
        bcc +
        lda #$ff
        sta tdir
        inc hiwater
+       lda l_low,x
        cmp tide
        bcc +
        lda #1
        sta tdir
        lda #<-SLACK    ; low water lasts longer: time to stack gold
        sta tcnt
+       jsr settide
        jsr hud
_x      rts

; full rows turn to gold
seal    lda #0
        sta nrows
        ldy #ROWS-1
_row    lda sealed,y
        bne _next
        lda rowofs,y
        tax
        lda #COLS
        sta cnt
-       lda board,x
        beq _next
        inx
        dec cnt
        bne -
        lda #1
        sta sealed,y
        inc nrows
        sty cy
        jsr drawrow
        ldy cy
_next   dey
        bpl _row
        lda nrows
        beq +
        ldx #FX_SEAL
        jsr sfx
+       rts

; carry set if a sealed row lies under water; nrows = how many
under   ldx #0
        stx nrows
        lda #ROWS
        sec
        sbc tide
        tay
-       cpy #ROWS
        bcs +
        lda sealed,y
        beq _n
        inc nrows
_n      iny
        bne -
+       lda nrows
        cmp #1
        rts

; the sea takes every sealed row it covers, as often as that uncovers more
sweep   lda #0
        sta chain
_again  jsr under
        bcs +
        rts
+
_w      jsr wait        ; let the water get there first
        lda wy
        cmp wt
        bne _w
        ldx #FX_WASH
        jsr sfx
        lda #0          ; foam runs across
        sta kick
_foam   lda #ROWS
        sec
        sbc tide
        sta cy
-       ldy cy
        lda sealed,y
        beq _nf
        lda kick
        sta cx
        lda #T_FOAM
        jsr plot
_nf     inc cy
        lda cy
        cmp #ROWS
        bne -
        jsr wait
        inc kick
        lda kick
        cmp #COLS
        bne _foam
        lda #6
        jsr waitn
        jsr under       ; count again: nrows
        jsr payout
        ; take the rows out, bottom up
        lda #ROWS-1
        sta cy
_del    ldy cy
        lda sealed,y
        beq _up
        tya             ; only below the surface
        clc
        adc tide
        cmp #ROWS
        bcc _up
        ldx rowofs,y    ; everything above moves down one row
        dex
        cpx #$ff
        beq _top
-       lda board,x
        sta board+COLS,x
        dex
        cpx #$ff
        bne -
_top    lda #0
        ldx #COLS-1
-       sta board,x
        dex
        bpl -
        ldy cy
-       lda sealed-1,y
        sta sealed,y
        dey
        bne -
        lda #0
        sta sealed
        jmp _del        ; same row again
_up     dec cy
        bpl _del
        jsr drawall
        inc chain
        jmp _again

; nrows washed out at once: 50 x nrows x (nrows+1)/2 x harbour x chain
payout  ldx nrows
        cpx #10
        bcc +
        ldx #10
+       lda payhi,x
        sta _payh
        lda paylo,x
        sta _payl
        ldx chain
        inx
_c      lda hidx
        clc
        adc #1
        sta cnt
-       lda #0
_payl    = *-1
        ldy #0
_payh    = *-1
        jsr addsc
        dec cnt
        bne -
        dex
        bne _c
        jsr showsc
        lda goal
        sec
        sbc nrows
        bcs +
        lda #0
+       sta goal
        lda nrows
        cmp #6          ; six or more together earn a moon
        bcc +
        lda moons
        cmp #5
        bcs +
        inc moons
+       jsr hud
        lda #<m_wash
        ldx #>m_wash
        jsr say
        ldy #24
        jsr rowptr
        ldy #14
        lda nrows
        jsr dec2
        lda chain
        beq +
        lda #<m_chain
        ldx #>m_chain
        jmp print
+       rts
paylo   .byte $00,$50,$50,$00,$00,$50,$50,$00,$00,$50,$50
payhi   .byte $00,$00,$01,$03,$05,$07,$10,$14,$18,$22,$27

addhund tay             ; A hundreds (BCD)
        lda #0
        beq addsc
addlow  cmp #10         ; A points, below 20
        bcc +
        adc #5
+       ldy #0
addsc   sed             ; Y:A, BCD
        clc
        adc score+2
        sta score+2
        tya
        adc score+1
        sta score+1
        lda score
        adc #0
        sta score
        cld
        bcc +
        lda #$99
        sta score
        sta score+1
        sta score+2
+       txa
        pha
        lda cnt
        pha
        jsr showsc
        pla
        sta cnt
        pla
        tax
        rts

; spend a moon: one great wave, fourteen rows high
usemoon lda moons
        beq _no
        ldy #ROWS-1     ; is there any gold it could reach?
-       lda sealed,y
        bne _yes
        dey
        cpy #ROWS-14
        bcs -
_no     lda #<m_no
        ldx #>m_no
        jsr say
        ldx #FX_NO
        jmp sfx
_yes    dec moons
        jsr hide
        jsr hud
        ldx #FX_MOON
        jsr sfx
        lda tide
        pha
        lda #14
        sta tide
        inc wfast
        jsr settide
        jsr sweep
        pla
        sta tide
        lda #0
        sta wfast
        jsr settide
        ; the stack moved: lift the piece if cargo now sits where it was
-       jsr here
        jsr fits
        bcc +
        lda py
        beq +
        dec py
        bpl -
+       lda #0
        sta fallc
        sta lockc
        jsr here
        jsr fits
        bcs +
        jsr show
+       rts

m_go    .byte 24,6,$71
        .text "GOLD LEAVES WITH THE HIGH TIDE",$ff,$ff
m_clr   .byte 24,8,$67
        .text "HARBOUR CLEAR! NEXT PORT",$ff,$ff
m_over  .byte 24,4,$72
        .text "THE WELL IS FULL - PRESS FIRE     ",$ff,$ff
m_pause .byte 24,4,$71
        .text "PAUSED - P GOES ON, Q GIVES UP",$ff,$ff
m_no    .byte 24,6,$71
        .text "NO GOLD FOR THE MOON TO MOVE",$ff,$ff
m_wash  .byte 24,7,$67
        .text "WASHED    ROWS",$ff,$ff
m_chain .byte 24,23,$72
        .text "CHAIN!",$ff,$ff

        .include "build/assets.inc"
end
        .cerror end>$3f00,"program too long"
