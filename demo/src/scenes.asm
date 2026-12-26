// EVO64 demo - the scenes after the logo, and the simple display engine they share:
// one interrupt below the picture for music and registers, one above the caption.

.const SPLIT = 210              // the caption begins below this line

// Black screen, music goes on. Every scene starts from here
blackout:
        sei
        lda #$0b
        sta $d011
        sta v11
        lda #0
        sta $d015
        sta $d020
        sta $d021
        sta v21
        sta splitOn
        nextIrq(lightTop, 251)
        cli
        rts

lightTop:
        sta zA
        stx zX
        sty zY
        lda v11
        sta $d011
        lda v16
        sta $d016
        lda v18
        sta $d018
        lda v21
        sta $d021
        lda v22
        sta $d022
        lda v23
        sta $d023
        lda splitOn
        beq !+
        nextIrq(lightSplit, SPLIT)
        jmp !go+
!:      nextIrq(lightTop, 251)
!go:    jsr advance
        jmp leaveIrq

lightSplit:
        sta zA
        lda #0
        sta $d021
        lda #SHOW16
        sta $d016
        lda #$04                // screen $4000, font $5000
        sta $d018
        nextIrq(lightTop, 251)
        lda zA
        rti

#import "finale.asm"
