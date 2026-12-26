// EVO64 demo - the menu: how to use every feature, with live tests.
// Keyboard or joystick 2. After a minute without input the show starts again.

.const KEY_UP = 6
.const KEY_DOWN = 7
.const KEY_GO = 8
.const KEY_BACK = 9
.const KEY_T = 10
.const KEYS = 9                 // size of the key table

menu:   lda fresh
        beq menuFrame
        jsr lightOn
        lda #0
        sta solo
        sta menuItem
        sta idle
        sta idle + 1
        jsr drawMenu
menuFrame:
        inc idle
        bne !+
        inc idle + 1
        lda idle + 1
        cmp #12                 // 3072 frames: about a minute
        bne !+
        jmp replay
!:      jsr readKey
        beq !out+
        ldx #0
        stx idle
        stx idle + 1
        ldx menuPage
        bne inPage
        cmp #KEY_BACK
        bne !+
        jmp replay
!:      cmp #KEY_GO
        beq openPage
        cmp #KEY_UP
        bcc !direct+
        beq !up+
        cmp #KEY_DOWN
        bne !out+
        ldx menuItem
        inx
        cpx #5
        bcc !move+
        ldx #0
        beq !move+
!up:    ldx menuItem
        dex
        bpl !move+
        ldx #4
!move:  stx menuItem
        jmp paintItems
!direct: tax
        dex
        stx menuItem
openPage:
        ldx menuItem
        inx
        stx menuPage
        jmp drawPage
!out:   rts

inPage: cmp #KEY_BACK
        beq !close+
        cmp #KEY_GO
        beq !close+
        ldy flat
        bne !next+              // in the test picture any other key shows the next colour
        cpx #2
        beq !sid+
        cpx #3
        bne !out-
        cmp #KEY_T
        bne !out-
        lda #$0b + $10
        sta v11
        ldx #0                  // the whole picture in one colour
        lda #$20
!:      .for (var p = 0; p < 4; p++) sta LSCREEN + p * 250, x
        inx
        cpx #250
        bne !-
!next:  ldx flat
        inx
        cpx #7
        bcc !+
        ldx #1
!:      stx flat
        lda flatInk - 1, x
        sta v20
        sta v21
        rts
!sid:   cmp #4                  // 1, 2, 3: SID 1, SID 2, both
        bcs !out-
        cmp #3
        bne !+
        lda #0
!:      sta solo
        rts
!close: lda #0
        sta flat
        sta v20
        sta v21
        sta solo
        jmp drawMenu
flatInk: .byte 6, 14, 12, 15, 5, 1

// ---------------------------------------------------------------- drawing
drawMenu:
        lda #0
        sta menuPage
drawPage:                       // page in menuPage
        ldx #0
        lda #$20
!:      .for (var p = 0; p < 4; p++) sta LSCREEN + p * 250, x
        inx
        cpx #250
        bne !-
        ldx #4                  // the five stripes, cut diagonally
!row:   lda rowLo, x
        sta gp
        sta posLo
        lda rowHi, x
        sta gpHi
        clc
        adc #>(LCOLOR - LSCREEN)
        sta posHi
        ldy #39
!:      lda #PART + 5
        sta (gp), y
        lda stripeInk, x
        sta (posLo), y
        dey
        tya
        cmp stripeFrom, x
        bne !-
        dex
        bpl !row-
        lda #0
        jsr printText           // the title
        lda menuPage
        clc
        adc #1
        jsr printText
        lda menuPage
        beq paintItems
        cmp #2
        bne !+
        ldx #36                 // what was detected at power-on
!sid:   lda sidText + 3, x
        sta LSCREEN + 9 * 40 + 1, x
        lda #3
        sta LCOLOR + 9 * 40 + 1, x
        dex
        bpl !sid-
!:      rts
paintItems:                     // the chosen line is white
        ldx #4
!row:   txa
        asl
        tay
        lda rowLo + 8, y
        sta gp
        lda rowHi + 8, y
        ora #>LCOLOR
        and #$fb
        sta gpHi
        lda #14
        cpx menuItem
        bne !+
        lda #1
!:      ldy #39
!:      sta (gp), y
        dey
        bpl !-
        dex
        bpl !row-
        rts
stripeInk:  .byte 2, 8, 7, 3, 14
stripeFrom: .byte 24, 23, 22, 21, 20

// Text A: characters, $80 + colour, $a0 + row (starts a new line), $ff = end
printText:
        tax
        lda textLo, x
        sta capFrom
        lda textHi, x
        sta capFrom + 1
        lda #1
        sta tmp2
!next:  ldy #0
        lda (capFrom), y
        inc capFrom
        bne !+
        inc capFrom + 1
!:      cmp #$ff
        beq !out+
        cmp #$a0
        bcs !line+
        cmp #$80
        bcs !ink+
        ldy tmp1
        sta (gp), y
        lda tmp2
        sta (posLo), y
        inc tmp1
        jmp !next-
!ink:   and #$0f
        sta tmp2
        jmp !next-
!line:  and #$1f
        tay
        lda rowLo, y
        sta gp
        sta posLo
        lda rowHi, y
        sta gpHi
        clc
        adc #>(LCOLOR - LSCREEN)
        sta posHi
        lda #1
        sta tmp1
        jmp !next-
!out:   rts

// ---------------------------------------------------------------- input
// A = number of a newly pressed key, or 0
readKey:
        ldx #KEYS - 1
!:      lda keyRow, x
        sta $dc00
        lda $dc01
        and keyBit, x
        beq !found+
        dex
        bpl !-
        lda #$ff                // joystick 2
        sta $dc00
        lda $dc00
        ldy #KEY_UP
        lsr
        bcc !new+
        iny
        lsr
        bcc !new+
        iny
        and #$04
        beq !new+
        ldy #0
        beq !new+
!found: ldy keyCode, x
        cpy #KEY_DOWN
        bne !new+
        lda #$fd                // shift turns cursor down into cursor up
        sta $dc00
        lda $dc01
        and #$80
        beq !up+
        lda #$bf
        sta $dc00
        lda $dc01
        and #$10
        bne !new+
!up:    dey
!new:   tya
        cmp lastKey
        sta lastKey
        bne !+
        lda #0
!:      cmp #0
        rts
keyRow:  .byte $7f, $7f, $fd, $fd, $fb, $fe, $fe, $7f, $fb
keyBit:  .byte $01, $08, $01, $08, $01, $80, $02, $10, $40
keyCode: .byte 1, 2, 3, 4, 5, KEY_DOWN, KEY_GO, KEY_BACK, KEY_T

// During the show any key or the fire button opens the menu
anyKey: lda #0
        sta $dc00
        lda $dc01
        cmp #$ff
        bne !+
        sta $dc00
        lda $dc00
        and #$10
        beq !+
        rts
!:      lda #KEY_BACK           // the same key press must not act in the menu as well
        sta lastKey
        sei
        lda #MENU
        sta state
        lda #1
        sta fresh
        lda #SONG_LOOP - 1      // the music moves on to its loop
        sta mBar
        lda #15
        sta mRow
        cli
        rts

// ---------------------------------------------------------------- texts
.encoding "screencode_upper"
.macro line(row, ink, string) {
        .byte $a0 + row, $80 + ink
        .text string
}
textLo: .byte <tTitle, <tMenu, <tRom, <tSid, <tVideo, <tTubes, <tSwitch
textHi: .byte >tTitle, >tMenu, >tRom, >tSid, >tVideo, >tTubes, >tSwitch
tTitle: line(1, 1, "EVO64")
        line(3, 3, "RETRO HAS EVOLVED")
        .byte $ff
tMenu:  line(8, 14, "1  MULTI-ROM")
        line(10, 14, "2  MULTI-SID")
        line(12, 14, "3  CLEARVIDEO64")
        line(14, 14, "4  TUBE PREAMPS        OPTIONAL")
        line(16, 14, "5  MULTI-SWITCH MODULE OPTIONAL")
        line(20, 3, "CURSOR KEYS + RETURN, OR JOYSTICK 2")
        line(22, 7, "SPACE  WATCH THE SHOW AGAIN")
        .byte $ff
tRom:   line(6, 7, "MULTI-ROM")
        line(8, 1, "ONE CHIP HOLDS ALL YOUR ROMS:")
        line(9, 3, "8 KERNALS, 4 BASICS, 8 CHARSETS")
        line(10, 3, "AND 32 CARTRIDGES, LIKE THIS DEMO")
        line(12, 1, "TO START IN BASIC INSTEAD:")
        line(13, 14, "TURN THE POWER OFF, THEN REMOVE THE")
        line(14, 14, "BLUE CRT ENABLE CAP ON THE JTAG PINS")
        line(16, 1, "WITH THE MULTI-SWITCH MODULE:")
        line(17, 14, "HOLD C= AND RESTORE UNTIL IT BEEPS,")
        line(18, 14, "TYPE DIAG AND PRESS RETURN")
        line(22, 7, "SPACE  BACK")
        .byte $ff
tSid:   line(6, 7, "MULTI-SID")
        line(8, 1, "FOUND IN YOUR EVO64:")
        line(11, 1, "LISTEN TO  1 SID 1  2 SID 2  3 BOTH")
        line(13, 14, "SID 1 IS ALWAYS AT $D400. SID 2 IS")
        line(14, 14, "AT $D420 AND $D500 IN STEREO MODE")
        line(16, 1, "THE MS JUMPER SETS THE MODE:")
        line(17, 14, "CLOSED  STEREO")
        line(18, 14, "OPEN    DUAL MONO, BOTH AT $D400")
        line(20, 14, "OR USE THE SWITCH MODULE: SS OR SM")
        line(22, 7, "SPACE  BACK")
        .byte $ff
tVideo: line(6, 7, "CLEARVIDEO64")
        line(8, 1, "TUNE THE PICTURE WITH FIVE POTS:")
        line(9, 14, "FIRST TURN ALL CLOCKWISE UNTIL THEY")
        line(10, 14, "CLICK, THEN ADJUST IN THIS ORDER")
        line(12, 3, "RW5  LUMA CLOCK NOISE")
        line(13, 3, "RW4  LUMA AEC NOISE")
        line(14, 3, "RW9  LUMA GAIN")
        line(15, 3, "RW6  CHROMA AEC NOISE")
        line(16, 3, "RW7  CHROMA GAIN")
        line(18, 14, "REPEAT IN SMALLER STEPS")
        line(20, 1, "T  FLAT TEST PICTURE FOR JAIL BARS")
        line(22, 7, "SPACE  BACK")
        .byte $ff
tTubes: line(6, 7, "TUBE PREAMPS              OPTIONAL")
        line(8, 1, "WARMTH AND COLOR FOR YOUR SIDS")
        line(10, 3, "NUTUBE64  KORG NUTUBE 6P1")
        line(11, 3, "TRIODE64  6GM8, 6N27P OR ECC86")
        line(13, 14, "THE 3.5MM JACK ON THE MODULE GIVES")
        line(14, 14, "YOU THE TUBE SOUND DIRECTLY")
        line(16, 14, "DIP SWITCHES CHOOSE WHAT THE A/V PORT")
        line(17, 14, "PLAYS: BUILT-IN AMP OR PREAMP.")
        line(18, 14, "SELECT ONLY ONE OF THEM")
        line(22, 7, "SPACE  BACK")
        .byte $ff
tSwitch: line(6, 7, "MULTI-SWITCH MODULE       OPTIONAL")
        line(8, 1, "HOLD C= AND RESTORE UNTIL IT BEEPS,")
        line(9, 1, "TYPE A COMMAND AND PRESS RETURN")
        line(11, 3, "K0-7  KERNAL    B0-3  BASIC")
        line(12, 3, "C0-7  CHARSET   D00-3F  CARTRIDGE")
        line(13, 3, "DIAG  CARTRIDGE OFF")
        line(14, 3, "SM  DUAL MONO   SS  STEREO")
        line(15, 3, "SN  NORMAL      SR  SWAP SIDS")
        line(16, 3, "SAVE1-8  LOAD1-8  ALL SETTINGS")
        line(18, 1, "RESET AT ANY TIME:")
        line(19, 14, "C= + LEFT ARROW + INST/DEL")
        line(22, 7, "SPACE  BACK")
        .byte $ff
