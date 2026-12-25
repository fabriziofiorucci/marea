; BASIC line "10 SYS4109" and the unpacker.  The unpacker runs in the tape
; buffer; the packed game is first moved to the top of memory and then
; unpacked downwards from $1000.
        .cpu "6502"
src     = $d8
dst     = $da
ptr     = $dc
top     = $4000-(packend-packed)

* = $1001
        .word nextl,10
        .byte $9e
        .text "4109"
        .byte 0
nextl   .word 0

* = $100d
        sei
        lda #$0b        ; screen off: quicker, and hides the shuffle
        sta $ff06
        ldx #0
-       lda unpack,x
        sta $0333,x
        inx
        cpx #unpend-unpack
        bne -
        ; move the packed data up, last byte first
        lda #<(packend-1)
        sta src
        lda #>(packend-1)
        sta src+1
        lda #$ff
        sta dst
        lda #$3f
        sta dst+1
        ldy #0
-       lda (src),y
        sta (dst),y
        lda src
        cmp #<packed
        bne +
        lda src+1
        cmp #>packed
        beq _go
+       lda src
        bne +
        dec src+1
+       dec src
        lda dst
        bne +
        dec dst+1
+       dec dst
        jmp -
_go     jmp u_start

unpack  .logical $0333
u_start lda #<top
        sta src
        lda #>top
        sta src+1
        lda #0
        sta dst
        lda #$10
        sta dst+1
        ldy #0
u_next  jsr u_get       ; 0 end, 1-127 literals, 128+ copy
        tax
        beq u_done
        bmi u_copy
-       jsr u_get
        jsr u_put
        dex
        bne -
        beq u_next
u_copy  and #$40        ; far: two-byte distance
        sta u_far+1
        txa
        and #$3f
        tax
        inx
        inx             ; length 2-65
        jsr u_get
        sta ptr
        lda #0
        sta ptr+1
u_far   lda #0
        beq +
        jsr u_get
        sta ptr+1
+       sec             ; ptr = dst - distance
        lda dst
        sbc ptr
        sta ptr
        lda dst+1
        sbc ptr+1
        sta ptr+1
-       lda (ptr),y
        jsr u_put
        inc ptr
        bne +
        inc ptr+1
+       dex
        bne -
        beq u_next
u_done  jmp $1000
u_get   lda (src),y
        inc src
        bne +
        inc src+1
+       rts
u_put   sta (dst),y
        inc dst
        bne +
        inc dst+1
+       rts
        .cerror *>$03f3,"unpacker too long for the tape buffer"
        .here
unpend
packed  .binary "build/marea.lz"
packend
