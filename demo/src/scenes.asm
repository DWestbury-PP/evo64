// EVO64 demo - the scenes after the logo, and the simple display engine they share:
// one interrupt below the picture for music and registers, one above the caption.

.const SPLIT = 211              // the caption begins below this line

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
        sta v20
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
        lda v20                 // last, so it lands beside the picture: newer chips
        sta $d020               // draw a grey dot at every colour write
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

// ---------------------------------------------------------------- shared by the text scenes
.const LSCREEN = $4000
.const LCOLOR  = $d800
.const PLASMA  = $4800          // character set of the ClearVideo64 scene
.const LFONT   = $5000          // the font, plus the blocks below
.const SOLID   = $80            // solid in both sets
.const DIM     = $81            // multicolour: filled with $d022
.const BRIGHT  = $82            // multicolour: filled with $d023
.const PART    = $88            // 8 characters, filled from the bottom by 0-7 lines
.const TUBE    = $90            // to $df; the mirrored half follows, then uses $40-$6f

// Black screen with the font in the second VIC bank, nothing on it
lightOn:
        jsr blackout
        ldx #0
!:      lda CHARSET, x
        sta LFONT, x
        lda CHARSET + $100, x
        sta LFONT + $100, x
        lda #$20
        .for (var p = 0; p < 4; p++) sta LSCREEN + p * $100, x
        lda #1
        .for (var p = 0; p < 4; p++) sta LCOLOR + p * $100, x
        inx
        bne !-
        ldx #7
!:      lda #$ff
        sta LFONT + SOLID * 8, x
        lda #$55
        sta LFONT + DIM * 8, x
        lda #$aa
        sta LFONT + BRIGHT * 8, x
        dex
        bpl !-
        ldx #63                 // PART + n: the lowest n lines are set
!:      txa
        lsr
        lsr
        lsr
        sta tmp
        txa
        and #7
        clc
        adc tmp
        cmp #8
        lda #0
        bcc !+
        lda #$ff
!:      sta LFONT + PART * 8, x
        dex
        bpl !--
        lda #$04
        sta v18
        lda #SHOW16
        sta v16
        lda #0
        sta v20
        sta fresh
        lda #40
        sta capPos
        sei
        lda #$02
        sta $dd00
        lda #$1b
        sta v11
        cli
        rts

// Type two lines at the bottom. A = caption number
caption:
        tax
        lda capLo, x
        sta capFrom
        lda capHi, x
        sta capFrom + 1
        lda #0
        sta capPos
        rts
typeCaption:                    // one column per frame
        ldy capPos
        cpy #40
        bcs !+
        lda (capFrom), y
        sta LSCREEN + 21 * 40, y
        lda #1
        sta LCOLOR + 21 * 40, y
        lda #14
        sta LCOLOR + 23 * 40, y
        tya
        clc
        adc #40
        tay
        lda (capFrom), y
        ldy capPos
        sta LSCREEN + 23 * 40, y
        inc capPos
!:      rts

// The five bars sweep diagonally across the picture and leave it black. Two beats long
wipe:   lda fresh
        beq !+
        lda #0
        sta fresh
        sta wipeStep
        lda beat
        cmp #B_FINALE - 2
        bne !+
        lda #14                 // the tube's glow colours become two of the stripes
        sta v22
        lda #8
        sta v23
!:      lda beat                // 0-79
        lsr
        lda frac
        ror
        lsr
        lsr
        sta tmp
        lsr
        lsr
        clc
        adc tmp
        sta wipeEnd
        lda #2                  // catch up by at most two steps per frame
        sta wipeMax
!:      lda wipeStep
        cmp wipeEnd
        bcs !+
        jsr wipeOne
        inc wipeStep
        dec wipeMax
        bne !-
!:      rts
wipeOne:
        ldx wipeStep            // the caption goes as well
        cpx #40
        bcs !+
        lda #$20
        sta LSCREEN + 21 * 40, x
        sta LSCREEN + 23 * 40, x
!:      cpx #45
        bne !+
        lda #0
        sta v20
!:      ldx #20                 // rows: 20 above a caption split, else 25
        lda splitOn
        bne !+
        ldx #25
!:      stx wipeRows
        ldx #0
!row:   lda rowLo, x
        sta gp
        sta posLo
        lda rowHi, x
        sta gpHi
        clc
        adc #>(LCOLOR - LSCREEN)
        sta posHi
        stx tmp
        lda wipeStep
        sec
        sbc tmp
        bcc !next+              // the bars have not reached this row yet
        tay
        ldx #0
!edge:  cpy #40
        bcs !+
wipeChars: lda wipeHires, x
        sta (gp), y
wipeInks: lda wipeHiresInk, x
        sta (posLo), y
!:      tya
        sec
        sbc wipeGap, x
        bcc !out+
        tay
        inx
        cpx #10
        bne !edge-
!out:   ldx tmp
!next:  inx
        cpx wipeRows
        bne !row-
        rts
wipeGap:   .byte 2, 1, 2, 1, 2, 1, 2, 1, 2, 1
.const SO = SOLID
wipeHires:     .byte SO, SO, SO, SO, SO, SO, SO, SO, SO, SO
wipeHiresInk:  .byte 2, 0, 8, 0, 7, 0, 3, 0, 14, 0
wipeTube:      .byte SO, SO, BRIGHT, SO, SO, SO, SO, SO, DIM, SO
wipePlasma:    .byte SO, SO, 86, SO, SO, SO, SO, SO, 43, SO     // plasma characters with one flat colour
wipeMultiInk:  .byte 2, 0, 8, 0, 7, 0, 3, 0, 8, 0
rowLo:  .fill 25, <(LSCREEN + i * 40)
rowHi:  .fill 25, >(LSCREEN + i * 40)

.macro wipeWith(chars, inks) {
        lda #<chars
        sta wipeChars + 1
        lda #>chars
        sta wipeChars + 2
        lda #<inks
        sta wipeInks + 1
        lda #>inks
        sta wipeInks + 2
}

// ---------------------------------------------------------------- the logo collapses into its line
logoOut:
        lda fresh
        beq !+
        lda #0
        sta fresh
        sta $d015
        lda #$a9                // give the logo's lines back to the kernel
        sta savedLine
        lda IMMLO + ZONE0
        sec
        sbc #1
        sta gp
        lda IMMHI + ZONE0
        sbc #0
        sta gpHi
        ldy #2
!put:   lda savedLine, y
        sta (gp), y
        dey
        bpl !put-
        ldx #39
        lda #$20
!clear: sta SCREEN + 20 * 40, x
        sta SCREEN + 22 * 40, x
        dex
        bpl !clear-
!:      lda beat                // two beats, backwards through the burst
        lsr
        lda frac
        ror
        lsr
        eor #$7f
        tax
        lda burstTo, x
        tax
        jmp drawStripes
savedLine: .byte $a9, 6, $8d    // lda #blue, sta $d020

// ---------------------------------------------------------------- ClearVideo64: a plasma in clean colour
// The character set holds every value of a ramp through four colours, dithered. One
// character is drawn per frame while the logo is on show
.const P_ROWS = 20
plasmaChar:
        ldx plasmaDone
        bpl !+
        rts
!:      txa                     // level = 0-47: ramp step * 16 + dither
        sta tmp
        lsr
        clc
        adc tmp
        lsr                     // * 3 / 4..
        lsr                     // * 3 / 8
        sta tmp
        lsr
        lsr
        lsr
        lsr
        sta count               // colour below
        lda tmp
        and #15
        sta tmp                 // how much of the colour above
        lda #0
        sta gpHi
        txa
        asl
        asl
        rol gpHi
        asl
        rol gpHi
        sta gp
        lda gpHi
        ora #>PLASMA
        sta gpHi
        ldy #7
!line:  tya
        and #3
        asl
        asl
        tax
        lda #0
        sta tmp2
        lda #4
        sta tmp1
!pixel: lda bayer, x
        cmp tmp
        lda count
        bcs !+
        adc #1
!:      asl tmp2
        asl tmp2
        ora tmp2
        sta tmp2
        inx
        dec tmp1
        bne !pixel-
        sta (gp), y
        dey
        bpl !line-
        lda plasmaDone          // the falling half of the ramp: character 255 - n
        eor #$ff
        ldx #0
        stx tmp2
        asl
        rol tmp2
        asl
        rol tmp2
        asl
        rol tmp2
        sta tmp1
        lda tmp2
        ora #>PLASMA
        sta tmp2
        ldy #7
!:      lda (gp), y
        sta (tmp1), y
        dey
        bpl !-
        inc plasmaDone
        rts
bayer:  .byte 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5

plasma: lda fresh
        bne !+
        jmp plasmaFrame
!:
!:      jsr plasmaChar          // normally finished long ago
        lda plasmaDone
        bpl !-
        jsr lightOn
        ldx #7                  // the flat colours at the ends of the ramp
!:      lda #$ff
        sta PLASMA + SOLID * 8, x
        dex
        bpl !-
        ldx #39
!:      lda #SOLID
        sta LSCREEN + 20 * 40, x
        lda #0                  // black in both text modes
        sta LCOLOR + 20 * 40, x
        dex
        bpl !-
        lda #$02
        sta v18
        lda #SHOW16 | $10
        sta v16
        inc splitOn
        lda #$ff
        sta plasmaLook
        wipeWith(wipePlasma, wipeMultiInk)
        lda #0
        jsr caption
plasmaFrame:
        jsr typeCaption
        lda beat                // new colours every two bars
        sec
        sbc #B_VIDEO
        lsr
        lsr
        lsr
        cmp plasmaLook
        beq !+
        sta plasmaLook
        tax
        lda look21, x
        sta v21
        lda look22, x
        sta v22
        lda look23, x
        sta v23
        lda lookRam, x
        ldx #0
!ink:   .for (var p = 0; p < 4; p++) sta LCOLOR + p * 200, x
        inx
        cpx #200
        bne !ink-
!:      inc plasmaT
        lda plasmaT
        lsr
        bcc !+
        jmp plasmaLower
!:      lda plasmaT
        sta tmp                 // four waves at different speeds
        asl
        sta tmp1
        eor #$ff
        sta tmp2
        ldy #0
!:      ldx tmp
        lda sine8, x
        inx
        inx
        inx
        inx
        stx tmp
        ldx tmp1
        clc
        adc sine8, x
        ror
        dex
        dex
        dex
        stx tmp1
        ldx tmp2
        clc
        adc sine8, x
        inx
        inx
        stx tmp2
        sta plasmaCols, y
        iny
        cpy #40 + 32
        bne !-
        lda plasmaT
        sta tmp1
        eor #$ff
        sta tmp
        ldx #0
!row:   ldy tmp                 // every row adds its own value..
        lda sine8, y
        sta plasmaUpper + 4, x
        tya
        clc
        adc #7
        sta tmp
        ldy tmp1                // ..and reads the columns shifted by 0-31
        lda sine8, y
        lsr
        lsr
        lsr
        sta plasmaUpper + 1, x
        tya
        clc
        adc #5
        sta tmp1
        txa
        clc
        adc #8
        cmp #P_ROWS / 2 * 8
        bne !+
        lda #plasmaLowerCells - plasmaUpper
!:      tax
        cpx #plasmaLowerCells - plasmaUpper + P_ROWS / 2 * 8
        bne !row-
        ldx #39
plasmaUpper:
        .for (var r = 0; r < P_ROWS / 2; r++) plasmaCell(r)
        dex
        bpl plasmaUpper
        rts
plasmaLower:                    // the other half, one frame later
        ldx #39
plasmaLowerCells:
        .for (var r = P_ROWS / 2; r < P_ROWS; r++) plasmaCell(r)
        dex
        bpl plasmaLowerCells
        rts
.macro plasmaCell(r) {          // 8 bytes
        lda plasmaCols, x
        adc #0
        sta LSCREEN + r * 40, x
}
look21:  .byte 6, 11, 6, 6
look22:  .byte 14, 5, 4, 14
look23:  .byte 3, 13, 10, 8      // the last set also serves the wipe
lookRam: .byte 9, 9, 15, 15

// ---------------------------------------------------------------- Multi-SID: six live voices
.const BAR_BOTTOM = 17          // text row of the lowest block
sids:   lda fresh
        bne !+
        jmp sidsFrame
!:
        jsr lightOn
        ldx #39
!:      lda sidNames, x
        sta LSCREEN + 19 * 40, x
        lda sidText, x          // "SID 1  8580  SID 2  8580" from the opening
        sta LSCREEN, x
        lda #3
        sta LCOLOR, x
        lda voices              // with one SID only its half is lit
        cmp #6
        beq !lit+
        cpx #20
        lda #11
        bcs !dim+
!lit:   lda #14
!dim:   sta LCOLOR + 19 * 40, x
        dex
        bpl !-
        ldx #0                  // the bars are coloured by height
!row:   lda rowLo + 2, x
        sta gp
        lda rowHi + 2, x
        clc
        adc #>(LCOLOR - LSCREEN)
        sta gpHi
        lda barInk, x
        ldy #39
!:      sta (gp), y
        dey
        bpl !-
        inx
        cpx #16
        bne !row-
        inc splitOn
        wipeWith(wipeHires, wipeHiresInk)
        lda #1
        sta sidPhase
        ldx voices
        cpx #6
        beq !+
        lda #6                  // mono: say how to hear the other three
!:      jsr caption
sidsFrame:
        jsr typeCaption
        lda beat                // one chip, the other, both
        sec
        sbc #B_SID - 8
        lsr
        lsr
        lsr
        cmp #4
        bcs !+
        ldy voices
        cpy #6
        bne !+
        cmp sidPhase
        beq !+
        sta sidPhase
        jsr caption
!:      ldx #5
!voice: lda mHit, x             // set to 127 by every new note
        sec
        sbc #3
        bcs !+
        lda #0
!:      sta mHit, x
        cpx voices
        bcs !next+
        ldy voices              // a silenced chip shows no notes
        cpy #6
        bne !+
        ldy solo
        beq !+
        cpx #3
        lda #0
        rol
        eor solo
        and #1
        bne !+
        lda #0
        sta mHit, x
!:      stx tmp
        jsr drawBar
        ldx tmp
!next:  dex
        bpl !voice-
        rts
drawBar:                        // voice X
        lda mHit, x
        and #7
        ora #PART
        sta tmp1
        lda mHit, x
        lsr
        lsr
        lsr
        sta tmp2                // full blocks
        ldy barColumn, x
        ldx #0
!:      lda #SOLID
        cpx tmp2
        bcc !put+
        lda #$20
        cpx tmp2
        bne !put+
        lda tmp1
!put:   sta count
        jsr putBlock
        inx
        cpx #16
        bne !-
        rts
putBlock:                       // block X from the bottom, 5 characters wide from column Y
        lda barRowLo, x
        sta gp
        lda barRowHi, x
        sta gpHi
        lda count
        .for (var i = 0; i < 5; i++) {
                sta (gp), y
                .if (i < 4) iny
        }
        dey
        dey
        dey
        dey
        rts
barColumn: .byte 2, 8, 14, 21, 27, 33
barRowLo: .fill 16, <(LSCREEN + (BAR_BOTTOM - i) * 40)
barRowHi: .fill 16, >(LSCREEN + (BAR_BOTTOM - i) * 40)
barInk: .byte 2, 2, 2, 8, 8, 8, 7, 7, 7, 3, 3, 3, 3, 14, 14, 14
sidNames: .text "  BASS  ARP   DRUM   LEAD  BASS  ECHO   "

// ---------------------------------------------------------------- Multi-ROM: a new machine on every beat
roms:   lda fresh
        bne !+
        jmp romsFrame
!:
        jsr lightOn
        ldx #39
!:      lda title, x
        sta LSCREEN + 1 * 40, x
        lda memory, x
        sta LSCREEN + 3 * 40, x
        lda romLine1, x
        sta LSCREEN + 8 * 40, x
        lda romLine2, x
        sta LSCREEN + 10 * 40, x
        lda romLine3, x
        sta LSCREEN + 12 * 40, x
        lda romLine4, x
        sta LSCREEN + 14 * 40, x
        lda romSample, x
        sta LSCREEN + 18 * 40, x
        dex
        bpl !-
        ldx #5
!:      lda ready, x
        sta LSCREEN + 5 * 40, x
        dex
        bpl !-
        wipeWith(wipeHires, wipeHiresInk)
        lda #$ff
        sta romBeat
        lda #4
        jsr caption
romsFrame:
        jsr typeCaption
        lda beat
        cmp romBeat
        beq !out+
        sta romBeat
        sec
        sbc #B_ROM
        sta tmp
        and #7
        tax
        lda romPaper, x
        sta v21
        lda romBorder, x
        sta v20
        lda romInk, x
        ldx #0
!:      .for (var p = 0; p < 4; p++) sta LCOLOR + p * 250, x
        inx
        cpx #250
        bne !-
        lda tmp                 // the counters
        and #7
        clc
        adc #$31
        sta LSCREEN + 8 * 40 + 22
        sta LSCREEN + 12 * 40 + 22
        lda tmp
        and #3
        clc
        adc #$31
        sta LSCREEN + 10 * 40 + 22
        ldy #$30
        lda tmp
        clc
        adc #1
!:      cmp #10
        bcc !+
        sbc #10
        iny
        bne !-
!:      ora #$30
        sta LSCREEN + 14 * 40 + 22
        sty LSCREEN + 14 * 40 + 21
        jsr restyle
        lda tmp                 // while nothing moves: prepare the finale
        cmp #2
        bne !+
        jmp logoSprites
!:      cmp #3
        bne !out+
        jmp finaleKernel
!out:   rts
// Four alphabets from one: normal, bold, slanted, striped
restyle:
        and #3
        tax
        lda styleLo, x
        sta style + 1
        lda styleHi, x
        sta style + 2
        ldx #0
!:      lda CHARSET, x
        jsr style
        sta LFONT, x
        lda CHARSET + $100, x
        jsr style
        sta LFONT + $100, x
        inx
        bne !-
        rts
style:  jmp $ffff
bold:   sta tmp1
        lsr
        ora tmp1
plain:  rts
slant:  sta tmp1
        txa
        and #7
        cmp #3
        lda tmp1
        bcs !+
        lsr
        rts
!:      txa
        and #7
        cmp #5
        lda tmp1
        bcc plain
        asl
        rts
striped: sta tmp1
        txa
        lsr
        lda tmp1
        bcc bold
        and #$55
        rts
styleLo: .byte <plain, <bold, <slant, <striped
styleHi: .byte >plain, >bold, >slant, >striped
romPaper:  .byte 6, 0, 11, 2, 0, 9, 5, 15
romBorder: .byte 14, 0, 12, 10, 6, 8, 13, 12
romInk:    .byte 14, 5, 15, 7, 3, 7, 1, 0
romLine1: .text "              KERNAL  1 OF 8            "
romLine2: .text "              BASIC   1 OF 4            "
romLine3: .text "              CHARSET 1 OF 8            "
romLine4: .text "              CART   01 OF 32           "
romSample: .text " ABCDEFGHIJKLMNOPQRSTUVWXYZ 0123456789  "

// ---------------------------------------------------------------- preamps: a tube that breathes
.const T_COL = 15
tubes:  lda fresh
        bne !+
        jmp tubesFrame
!:
        jsr lightOn
        ldx #0                  // 80 characters, and their mirror images
!char:  txa
        jsr tubeAt              // tmp1 = the drawing of character X
        txa
        clc
        adc #TUBE
        jsr fontAt
        ldy #7
!:      lda (tmp1), y
        sta (gp), y
        dey
        bpl !-
        jsr mirrorCode
        jsr fontAt
        ldy #7
!line:  lda (tmp1), y           // swap the four double pixels
        sta tmp
        lda #0
        .for (var i = 0; i < 4; i++) {
                lsr tmp
                php
                lsr tmp
                rol
                plp
                rol
        }
        sta (gp), y
        dey
        bpl !line-
        inx
        cpx #80
        beq !+
        jmp !char-
!:
        ldx #0
        ldy #0
!row:   lda rowLo + 2, y
        clc
        adc #T_COL
        sta gp
        lda rowHi + 2, y
        adc #0
        sta gpHi
        sty count
        ldy #0
!:      txa
        clc
        adc #TUBE
        sta (gp), y
        inx
        iny
        cpy #5
        bne !-
        stx tmp
!:      dex
        jsr mirrorCode
        sta (gp), y
        iny
        cpy #10
        bne !-
        lda gpHi
        clc
        adc #>(LCOLOR - LSCREEN)
        sta gpHi
        lda #11                 // cyan glass
!:      dey
        sta (gp), y
        bne !-
        ldx tmp
        ldy count
        iny
        cpy #16
        beq !+
        jmp !row-
!:
        ldx #11
!:      lda tubeLeft, x
        sta LSCREEN + 9 * 40 + 1, x
        lda tubeLeft + 12, x
        sta LSCREEN + 11 * 40 + 1, x
        lda tubeRight, x
        sta LSCREEN + 9 * 40 + 27, x
        lda tubeRight + 12, x
        sta LSCREEN + 11 * 40 + 27, x
        lda #7
        sta LCOLOR + 9 * 40 + 1, x
        sta LCOLOR + 9 * 40 + 27, x
        lda #2
        sta LCOLOR + 11 * 40 + 1, x
        sta LCOLOR + 11 * 40 + 27, x
        dex
        bpl !-
        lda #SHOW16 | $10
        sta v16
        inc splitOn
        wipeWith(wipeTube, wipeMultiInk)
        lda #5
        jsr caption
tubesFrame:
        jsr typeCaption
        lda beat                // one breath in four beats
        asl
        asl
        asl
        asl
        asl
        asl
        sta tmp
        lda frac
        lsr
        lsr
        ora tmp
        sec
        sbc #64
        tax
        lda sine8, x
        lsr
        lsr
        lsr
        lsr
        lsr
        tax
        lda glowDim, x
        sta v22
        lda glowBright, x
        sta v23
        rts
glowDim:    .byte 0, 9, 9, 9, 2, 2, 8, 8
glowBright: .byte 9, 2, 8, 8, 8, 7, 7, 1
tubeLeft:  .text "  NUTUBE64    KORG 6P1  "
tubeRight: .text "TRIODE64    6GM8 ECC86  "

tubeAt: ldy #0                  // A = character -> tmp1 = its drawing
        sty tmp2
        asl
        rol tmp2
        asl
        rol tmp2
        asl
        rol tmp2
        clc
        adc #<tubeArt
        sta tmp1
        lda tmp2
        adc #>tubeArt
        sta tmp2
        rts
fontAt: ldy #0                  // A = character code -> gp = its place in the font
        sty gpHi
        asl
        rol gpHi
        asl
        rol gpHi
        asl
        rol gpHi
        sta gp
        lda gpHi
        ora #>LFONT
        sta gpHi
        rts
mirrorCode:                     // X = character -> A = code of its mirror image: $e0-$ff, then $40-$6f
        txa
        clc
        adc #$e0
        bcc !+
        clc
        adc #$40
!:      rts
tubeArt: .import binary "../build/tube.bin"

// ---------------------------------------------------------------- captions, two lines each
.encoding "screencode_upper"
captions:
        .text "        PICTURE BY CLEARVIDEO64         "
        .text "       CLEAN COLOR. NO JAIL BARS.       "
        .text "            THIS IS ONE SID             "
        .text "       THREE VOICES AND A FILTER        "
        .text "         THIS IS THE OTHER ONE          "
        .text "     ITS OWN ADDRESS, ITS OWN MUSIC     "
        .text "           NOW BOTH TOGETHER            "
        .text "       SIX VOICES IN TRUE STEREO        "
        .text "      A NEW MACHINE ON EVERY BEAT       "
        .text "     ALL YOUR ROMS LIVE ON ONE CHIP     "
        .text "          WARMTH FOR YOUR SIDS          "
        .text "  OPTIONAL PREAMPS, RIGHT ON THE BOARD  "
        .text "       THREE VOICES AND A FILTER        "
        .text "   SWITCH TO STEREO MODE TO HEAR SIX    "
capLo:  .fill 7, <(captions + i * 80)
capHi:  .fill 7, >(captions + i * 80)
.align $100
plasmaCols: .fill 72, 0

#import "finale.asm"
#import "menu.asm"
