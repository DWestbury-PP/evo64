// EVO64 demo - the finale: the logo swings through the open side borders,
// stripes bounce with the beat, and a sprite scroller runs from edge to edge.
//
// There is no text on this screen, so the whole frame can do without bad lines:
// the display is off while the VIC passes line 48 and on again before line 51.
// That makes every raster line equally long, and all 8 sprites fit on every line.

.const F_TOP    = 70            // first raster line of the kernel
.const F_LOGO   = 107           // 63 lines of logo
.const F_SCROLL = 214           // 16 lines of scroller
.const F_KERNEL = KERNEL2       // the opening's second kernel is no longer needed
.const F_TEXT   = $3600         // 8 scroller sprites
.const COPIES   = 28            // register writes between logo and scroller
// The scroller: a letter is 6 font columns wide and starts every 9 columns. Three letters fill
// the 24 columns of a sprite, and the 3 blank columns after them need no sprite. So the 8 sprites
// stand 54 pixels apart, and with one always being refilled the text is 378 pixels wide.
.const PITCH    = 54
.const F_LEFT   = -2            // the text runs from here to F_LEFT + 7 * PITCH, the right edge

.macro emitByte(b) {
        lda #b
        jsr emit
}

finale: lda fresh
        bne finaleInit
        jsr logoSwing           // first: these positions are needed at line 49
        jsr scroller
        lda flash               // band colour: white, then quickly down to blue
        beq !+
        dec flash
        tax
        lda flashColors - 1, x
        ldx #15
!fill:  sta stripeProfile + 48, x
        dex
        bpl !fill-
        ldx #F_LOGO - 3 - FIRST
!fill:  sta STRIPE, x
        inx
        cpx #F_LOGO - FIRST
        bne !fill-
        ldx #F_LOGO + 63 - FIRST
!fill:  sta STRIPE, x
        inx
        cpx #F_LOGO + 66 - FIRST
        bne !fill-
!:      lda frac
        lsr
        lsr
        tax
        lda bounce, x
        tax
        jmp drawOuterStripes
flashColors: .byte 6, 6, 14, 14, 3, 3, 1, 1

finaleInit:
        lda #0
        sta fresh
        jsr blackout
        ldx #0
        txa
!:      sta STRIPE, x
        sta F_TEXT, x
        sta F_TEXT + $100, x
        inx
        bne !-
        sta $3fff               // what the VIC shows where there is no text
        lda finaleReady         // usually prepared during the Multi-ROM scene
        bne !+
        jsr logoSprites
        jsr finaleKernel
!:
        lda #<scrollText
        sta scrollPos
        lda #>scrollText
        sta scrollPos + 1
        lda #0
        sta scrollOff
        sta scrollFirst
        sta letterCol
        jsr nextLetter
        lda #$bd                // the collapse has shortened the stripe painter: undo that
        sta eachLine + NARROW * 18
        lda #8
        sta flash
        jsr logoSwing
        jsr scroller
        sei
        lda #<F_KERNEL
        sta kernel + 1
        lda #>F_KERNEL
        sta kernel + 2
        lda #$c8
        sta $d016
        lda #$18
        sta $d018
        lda #$03
        sta $dd00
        lda #0
        sta $d01b
        sta $d01c
        nextIrq(finaleTop, 49)
        lda #$ff
        sta $d015
        cli
        rts

// Raster line 49: display on, and the sprites go back to the logo
finaleTop:
        sta zA
        lda #$1b
        sta $d011
        stx zX
        lda #0
        sta $d017
        sta $d01d
        lda logoMsb
        sta $d010
        ldx #SPRITES / 64
        .for (var i = 0; i < 8; i++) {
                stx SCREEN + $3f8 + i
                .if (i < 7) inx
        }
        lda #F_LOGO - 1
        .for (var i = 0; i < 8; i++) sta $d001 + i * 2
        .for (var i = 0; i < 8; i++) {
                lda logoX + i
                sta $d000 + i * 2
        }
        lda #6                  // as blue as the band, until the blank second line of the logo: at the
                                // right edge the sprites already appear one line early, with old data
        .for (var i = 0; i < 8; i++) sta $d027 + i
        nextIrq(irq1, F_TOP - 3)
        lda zA
        ldx zX
        rti

// The kernel ends here, on line 230. The last stripe line has left everything black
finaleEnd:
        lda #$0b
        sta $d011
        nextIrq(finaleTop, 49)
        jsr advance
        jmp leaveIrq

// ---------------------------------------------------------------- movement
// 24 pixels per sprite; positions left of the screen wrap to the end of the line
logoSwing:
        lda beat                // one swing in 8 beats
        asl
        asl
        asl
        asl
        asl
        sta tmp
        lda frac
        lsr
        lsr
        lsr
        ora tmp
        tax
        lda sine8, x            // 0-255
        sec
        sbc #40                 // left edge of the logo: -40 to 215
        sta posLo
        lda #0
        sbc #0
        sta posHi
        ldx #0
!next:  jsr wrapX
        sta logoX, x
        ror logoMsb             // bit 8 of sprite 0 ends up in bit 0
        lda posLo
        clc
        adc #24
        sta posLo
        bcc !+
        inc posHi
!:      inx
        cpx #8
        bne !next-
        rts

// position -> A = low byte, carry = bit 8. Left of 0 the coordinates continue from the
// end of the line, at 503 with 63 cycles per line and at 511 with 64 or 65
wrapX:  lda posHi
        bmi !+
        lsr
        lda posLo
        rts
!:      lda posLo
        sec
        sbc wrapFix
        sec
        rts

scroller:
        lda scrollOff           // reveal the next column of the rightmost sprite
        lsr
        ldy letterCol
        cpy #6                  // blank columns between the letters
        bcc !+
        jmp !skipColumn+
!:      ldx bitOf + 1, y        // the font leaves its first column empty
        stx tmp1
        pha
        lsr
        lsr
        lsr
        sta tmp                 // byte 0-2 within the sprite row
        pla
        and #7
        tay
        lda bitOf, y
        sta count
        lda scrollFirst
        clc
        adc #7
        and #7
        tay                     // sprite Y is the rightmost
        lda times64, y
        clc
        adc tmp
        tax
        tya
        lsr
        lsr
        clc
        adc #>F_TEXT
        sta plotTo + 2
        sta plotFrom + 2
        ldy #0
!:      lda letter, y
        and tmp1
        beq !skip+
plotFrom: lda F_TEXT, x
        ora count
plotTo: sta F_TEXT, x
!skip:  inx
        inx
        inx
        iny
        cpy #8
        bne !-
!skipColumn:
        lda scrollOff
        clc
        adc #2
        sta scrollOff
        inc letterCol
        lda letterCol
        cmp #9
        bne !+
        lda #0
        sta letterCol
        jsr nextLetter
        lda scrollOff
        cmp #PITCH
        bne !+
        lda #0                  // the leftmost sprite is out of view: reuse it on the right
        sta scrollOff
        ldy scrollFirst
        jsr wipeSprite
        lda scrollFirst
        clc
        adc #1
        and #7
        sta scrollFirst
!:      lda #<F_LEFT
        sec
        sbc scrollOff
        sta posLo
        lda #>F_LEFT
        sbc #0
        sta posHi
        ldx #0                  // sprite 0 is always on the left, 7 on the right. The VIC fetches
!next:  txa                     // sprite 0 at X = 360, 7 at 472: in any other order, a sprite at
        clc                     // the edge would be drawn during its own fetch, and smear
        adc scrollFirst
        and #7
        ora #F_TEXT / 64
        sta scrollPtr, x
        jsr wrapX
        sta scrollX, x
        lda scrollMsb
        and notBit, x
        bcc !+
        ora orBit, x
!:      sta scrollMsb
        lda posLo
        clc
        adc #PITCH
        sta posLo
        bcc !+
        inc posHi
!:      inx
        cpx #8
        bne !next-
        rts

wipeSprite:                     // Y = sprite
        lda times64, y
        tax
        tya
        lsr
        lsr
        clc
        adc #>F_TEXT
        sta wipeTo + 2
        ldy #24
        lda #0
wipeTo: sta F_TEXT, x
        inx
        dey
        bne wipeTo
        rts

nextLetter:
        ldy #0
        lda (scrollPos), y
        bpl !+
        lda #<scrollText
        sta scrollPos
        lda #>scrollText
        sta scrollPos + 1
        lda (scrollPos), y
!:      sta tmp
        inc scrollPos
        bne !+
        inc scrollPos + 1
!:      ldx #0
        stx tmp2
        asl
        asl
        asl
        rol tmp2
        sta tmp1
        lda tmp2
        ora #>CHARSET
        sta tmp2
        ldy #7
!:      lda (tmp1), y
        sta letter, y
        dey
        bpl !-
        ldx #0                  // three characters are too wide: draw them narrower
        lda tmp
        cmp #52                 // 4
        beq !narrow+
        ldx #8
        cmp #13                 // M
        beq !narrow+
        ldx #16
        cmp #23                 // W
        beq !narrow+
        rts
!narrow:
        ldy #0
!:      lda narrow, x
        sta letter, y
        inx
        iny
        cpy #8
        bne !-
        rts
narrow: .byte $0c, $1c, $3c, $6c, $7e, $0c, $0c, $00
        .byte $42, $66, $7e, $5a, $42, $42, $42, $00
        .byte $42, $42, $42, $5a, $7e, $66, $42, $00

times64: .fill 8, i * 64
bitOf:  .fill 8, $80 >> i
orBit:  .fill 8, 1 << i
notBit: .fill 8, $ff - (1 << i)
sine8:  .fill 256, round(127.5 + 127.5 * sin(toRadians(i * 360 / 256)))

// ---------------------------------------------------------------- logo characters -> sprites
// Same layout as the shading sprites: block b holds lines 16b to 16b+20 at sprite line
// (y mod 21), so the pointers can change anywhere in a five-line window
logoSprites:
        lda #0
        sta line                // block * 16
!block: lda #0
        sta count
!row:   lda line
        clc
        adc count
        cmp #63
        bcs !skipRow+
        sta tmp                 // art line
        and #7
        sta mod8 + 1
        lda tmp
        lsr
        lsr
        lsr
        tax
        lda mapLo, x
        sta mapAt + 1
        lda mapHi, x
        sta mapAt + 2
        lda tmp                 // slot * 3
!:      cmp #21
        bcc !+
        sbc #21
        bcs !-
!:      sta tmp
        asl
        adc tmp
        sta tmp
        lda line                // sprites of this block start at SPRITES + block * 512
        lsr
        lsr
        lsr
        ora #>SPRITES
        sta gpHi
        lda tmp
        sta gp
        ldx #0
!spr:   ldy #0
!col:   sty tmp
        lda #0
        sta tmp2
mapAt:  lda logoMap, x
        asl
        rol tmp2
        asl
        rol tmp2
        asl
        rol tmp2
mod8:   ora #0
        sta tmp1
        lda tmp2
        ora #>CHARSET
        sta tmp2
        ldy #0
        lda (tmp1), y
        ldy tmp
        sta (gp), y
        inx
        iny
        cpy #3
        bne !col-
        lda gp
        clc
        adc #64
        sta gp
        bcc !+
        inc gpHi
!:      cpx #24
        bne !spr-
!skipRow:
        inc count
        lda count
        cmp #21
        beq !+
        jmp !row-
!:        lda line
        clc
        adc #16
        sta line
        cmp #64
        beq !+
        jmp !block-
!:      rts
mapLo:  .fill 8, <(logoMap + i * 24)
mapHi:  .fill 8, >(logoMap + i * 24)

// ---------------------------------------------------------------- kernel generator
// Lines without sprites start their code at cycle 59 of the line before. Lines with
// sprites run from the end of the sprite fetches to cycle 56, where "dec $d016" keeps
// the border from closing; its write cycles still get through when the VIC takes the bus.
finaleKernel:
        inc finaleReady
        lda #<F_KERNEL
        ldx #>F_KERNEL
        jsr setTarget
        lda cpl
        sec
        sbc #63
        tax
        lda wrapOf, x
        sta wrapFix
        lda spriteLine, x
        sta budget
        emitByte($a2)           // ldx #0, for "inc $d016,x"
        emitByte(0)
        lda #F_TOP
        sta line
!:      jsr stripeLine
        lda cpl
        sec
        sbc #12
        jsr emitDelay
        inc line
        lda line
        cmp #F_LOGO - 1
        bne !-
        jsr enterSprites
        ldx #0
!:      stx saveLine
        lda logoLines, x
        jsr spriteLineCode
        ldx saveLine
        inx
        cpx #63
        bne !-
        lda #F_LOGO + 63
        sta line
        lda #0
        sta saveLine            // position in the copy list
        emitByte($ee)           // inc $d016
        emitByte($16)
        emitByte($d0)
        jsr stripeLine
        lda cpl
        sec
        sbc #16
        jsr emitDelay
!line:  inc line
        lda line
        cmp #F_SCROLL - 1
        beq !scroll+
        jsr stripeLine
        lda #5                  // between logo and scroller: move the sprites down
        sta count
!copy:  ldx saveLine
        cpx #COPIES
        bcc !+
        lda #8
        jsr emitDelay
        jmp !next+
!:      emitByte($ad)
        lda copySrcLo, x
        jsr emit
        lda copySrcHi, x
        jsr emit
        emitByte($8d)
        lda copyDstLo, x
        jsr emit
        lda copyDstHi, x
        jsr emit
        inc saveLine
!next:  dec count
        bne !copy-
        lda cpl
        sec
        sbc #12 + 40
        jsr emitDelay
        jmp !line-
!scroll:
        jsr enterSprites
        ldx #0
!:      stx saveLine
        lda scrollColors, x
        jsr spriteLineCode
        ldx saveLine
        inx
        cpx #16
        bne !-
        emitByte($ee)
        emitByte($16)
        emitByte($d0)
        emitByte($4c)
        emitByte(<finaleEnd)
        emitByte(>finaleEnd)
        rts

stripeLine:                     // 12 cycles
        emitByte($ad)
        lda line
        sec
        sbc #FIRST
        jsr emit
        emitByte(>STRIPE)
        emitByte($8d)
        emitByte($20)
        emitByte($d0)
        emitByte($8d)
        emitByte($21)
        emitByte($d0)
        rts
enterSprites:                   // the last line before the sprites opens the first border
        jsr stripeLine
        lda cpl
        sec
        sbc #20
        jsr emitDelay
closeLine:
        emitByte($ce)           // dec $d016
        emitByte($16)
        emitByte($d0)
        rts

// A = colour, or IDLE, or YROW + row, or PTRS + block, or PTRS2: the rest of the pointers
.const IDLE = $ff
.const YROW = $40
.const PTRS = $80
.const PTRS2 = $c0
spriteLineCode:
        sta tmp
        lda budget
        sec
        sbc #12
        sta height              // cycles left for this line
        ldy tmp
        cpy #YROW + $20
        bcs !plain+
        and #1                  // an odd budget: "inc $d016,x" takes a cycle more
        beq !plain+
        dec height
        emitByte($fe)
        bne !operand+
!plain: emitByte($ee)
!operand:
        emitByte($16)
        emitByte($d0)
        lda tmp
        bmi !special+
        cmp #YROW
        bcs !yrow+
        ldx #$27                // eight colours
        jsr loadStore
        jmp !done+
!yrow:  and #$3f
        tay
        lda rowY, y
        ldx #$01
        jsr loadStore
        jmp !done+
!special:
        cmp #IDLE
        beq !done+
        cmp #PTRS2
        beq !second+
        and #$3f
        asl
        asl
        asl
        ora #SPRITES / 64
        pha
        emitByte($a2)           // ldx #
        pla
        jsr emit
        ldy #0
        sty tmp2
        lda #24
        bne !ptr+
!second: lda #4
        sta tmp2
        emitByte($e8)           // inx
        lda #26
!ptr:   sta tmp
        lda height
        sec
        sbc tmp
        sta height
!:      emitByte($8e)           // stx screen + $3f8 + n
        lda tmp2
        ora #$f8
        jsr emit
        emitByte(>(SCREEN + $3f8))
        inc tmp2
        lda tmp2
        and #3
        beq !+
        emitByte($e8)
        jmp !-
!:      lda tmp2
        cmp #8
        bne !done+
        emitByte($a2)           // ldx #0
        emitByte(0)
!done:  lda height
        beq !+
        jsr emitDelay
!:      jmp closeLine

loadStore:                      // lda #A, then store it to eight sprites from $d000 + X
        stx tmp2
        pha
        emitByte($a9)
        pla
        jsr emit
        lda #8
        sta count
!:      emitByte($8d)
        lda tmp2
        jsr emit
        emitByte($d0)
        inc tmp2
        lda tmp2
        cmp #$20
        bcs !+
        inc tmp2                // Y registers are two apart
!:      dec count
        bne !--
        lda height
        sec
        sbc #34
        sta height
        rts
rowY:   .byte F_LOGO - 1, F_LOGO + 20, F_LOGO + 41

// per line length 63, 64, 65
spriteLine: .byte 46, 46, 47    // cycles between the sprite fetches
wrapOf:     .byte 8, 0, 0

// the ramp of the logo, white to cyan to light blue, and the sprite changes in between
.var ll = List()
.for (var y = 0; y < 63; y++) .eval ll.add(IDLE)
.var ramp = List().add(20,3, 21,1, 24,3, 25,1, 26,3, 27,1, 28,3, 29,1, 30,3, 40,14, 41,3, 44,14, 45,3, 48,14, 49,3,
        52,14, 53,3, 54,14, 55,3, 56,14, 57,3, 58,14, 61,3, 62,14)
.for (var i = 0; i < ramp.size(); i += 2) .eval ll.set(ramp.get(i), ramp.get(i + 1))
.eval ll.set(1, 1)               // white
.eval ll.set(5, YROW + 1)
.eval ll.set(22, YROW + 2)
.for (var b = 1; b < 4; b++) {
        .var y = List().add(17, 33, 50).get(b - 1)
        .eval ll.set(y, PTRS + b)
        .eval ll.set(y + 1, PTRS2)
}
logoLines: .fill 63, ll.get(i)
scrollColors: .byte 14, IDLE, 14, 3, 3, 13, 13, 7, 7, 1, 1, 7, 13, 3, 14, IDLE

// register writes between logo and scroller: X, pointers, Y, X bit 8, stretch in both directions
.for (var h = 0; h < 2; h++) {
        .fill 8, h == 0 ? <(scrollX + i) : >(scrollX + i)
        .fill 8, h == 0 ? <(scrollPtr + i) : >(scrollPtr + i)
        .fill 8, h == 0 ? <scrollY : >scrollY
        .byte h == 0 ? <scrollMsb : >scrollMsb, h == 0 ? <allOn : >allOn, h == 0 ? <allOn : >allOn
        .byte h == 0 ? <black : >black
}
.label copySrcLo = * - 2 * COPIES
.label copySrcHi = * - COPIES
copyDstLo: .fill 8, i * 2
        .fill 8, <(SCREEN + $3f8 + i)
        .fill 8, 1 + i * 2
        .byte $10, $17, $1d
        .byte $2e               // sprite 7 is black until the first line of text: at the right edge
                                // it already appears one line earlier, with old data
copyDstHi: .fill 8, $d0
        .fill 8, >(SCREEN + $3f8)
        .fill 12, $d0
scrollY: .byte F_SCROLL - 1
allOn:  .byte $ff
black:  .byte 0
logoX:  .fill 8, 0
logoMsb: .byte 0
scrollX: .fill 8, 0
scrollPtr: .fill 8, 0
scrollMsb: .byte 0
letter: .fill 8, 0
letterCol: .byte 0             // column of the letter that is being revealed, 0-8

.encoding "screencode_upper"
scrollText:
        .text "RETRO HAS EVOLVED.   THIS IS EVO64, A COMMODORE 64 BUILT FOR THE NEXT 40 YEARS.   "
        .text "TWO SIDS. CLEAR VIDEO. A ROM FOR EVERY MOOD.   100% 6510 CODE IN 16K.   "
        .byte $ff
