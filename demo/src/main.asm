// EVO64 demo - part 1: "Retro has EVOlved"
//
// A tired old boot screen wobbles, collapses to a line, and the line bursts
// into the EVO64 badge stripes that sweep apart to reveal the logo.
//
// Everything moves on (beat, frac), a 125 BPM clock that is independent of the
// video standard, so PAL and NTSC run at the same pace.

.const SCREEN  = $0400
.const CHARSET = $2000
.const FIRST   = 40             // first raster line the kernel controls
.const LINES   = 212
.const CENTER  = 98             // table index of the line everything grows from
.const REACH   = 60             // how far the stripes can travel from CENTER
.const BAND_MIN = 28             // smallest blue band while the stripes bounce
.const WOBBLE_TOP = 56          // raster lines around the boot text
.const WOBBLE_END = 112
.const TEXTTOP = 200            // raster line where the text area begins

// Tables the kernels display from, one byte per raster line
.const BORDER  = $3000          // kernel 1: $d020
.const PAPER   = $3100          // kernel 1: $d021
.const SHIFT   = $3200          // kernel 1: $d016 (MCM + ECM = black line)
.const STRIPE  = $3300          // kernel 2: $d020 and $d021
.const MODE    = $3400          // kernel 2: $d011 (ECM + BMM = black line)
.const RIPPLE  = $3500          // 8 pages, one per wobble strength
.const IMMLO   = $3d00
.const IMMHI   = $3e00
.const KERNEL1 = $4000
.const KERNEL2 = $6800

.var logoChars = LoadBinary("../build/logo_chars.bin")
.var tune = cmdLineVars.containsKey("tune") ? cmdLineVars.get("tune").asNumber() : 0
.const STABLE = 42 + tune       // cycles; checked by tools/stability.py
.macro wait(cycles) {
        .if (mod(cycles, 2) == 1) bit $02
        .fill floor((cycles - mod(cycles, 2) * 3) / 2), $ea
}

.const SHOW16 = $c8
.const HIDE16 = $d8
.const SHOW11 = $1b
.const HIDE11 = $7b

* = $02 "Zero page" virtual
zA:      .byte 0
zX:      .byte 0
zY:      .byte 0
cpl:     .byte 0
beat:    .byte 0
fracLo:  .byte 0
frac:    .byte 0
stepLo:  .byte 0
stepHi:  .byte 0
frames:  .byte 0
gp:      .byte 0
gpHi:    .byte 0
line:    .byte 0
qLine:   .byte 0
qField:  .byte 0
count:   .byte 0
height:  .byte 0
wave:    .byte 0
hum:     .byte 0
typed:   .byte 0
sid2:    .byte 0
tmp:     .byte 0
lastBand: .byte 0
voices:  .byte 0                // 3, or 6 with a second SID in stereo
mp:      .word 0                // music pointer
state:   .byte 0
zpEnd:


* = $0800 "Main"
start:  sei
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        ldx #zA
        lda #0
!:      sta $00, x
        inx
        cpx #zpEnd
        bne !-
        jsr copyFont            // needs the ROMs, so before banking them out
        lda #$35
        sta $01
        jsr detectVideo
        jsr detectSids
        jsr makeTables
        jsr bootScreen
        ldx cpl                 // only 63-cycle machines have the PAL clock
        lda #0
        cpx #63
        beq !+
        lda #12
!:      jsr musicInit

        lda #<KERNEL1
        ldx #>KERNEL1
        jsr setTarget
        lda #>BORDER
        sta srcHi
        lda #>PAPER
        sta srcHi + 1
        lda #>SHIFT
        sta srcHi + 2
        lda #$16
        ldx #SHOW16
        jsr makeKernel

        lda #<irq1
        sta $fffe
        lda #>irq1
        sta $ffff
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #FIRST - 3
        sta $d012
        lda #$18                // screen $0400, charset $2000
        sta $d018
        lda #$03
        sta $dd00
        lda #14
        sta $d020
        sta $d023               // ECM colour 2 draws the cursor block
        lda #0
        sta $d015
        lda #$5b                // extended colour text
        sta $d011
        lda #$01
        sta $d01a
        asl $d019
        cli

        // the second kernel is generated while the boot screen is on show
        lda #<KERNEL2
        ldx #>KERNEL2
        jsr setTarget
        lda #>STRIPE
        sta srcHi
        sta srcHi + 1
        lda #>MODE
        sta srcHi + 2
        lda #$11
        ldx #HIDE11
        jsr makeKernel

// ---------------------------------------------------------------- timeline
main:   lda frames
!:      cmp frames
        beq !-
        ldx state
        lda beat
        cmp cueBeat, x
        bcc !+
        inc state
        inx
!:      txa
        asl
        tax
        lda scenes, x
        sta go + 1
        lda scenes + 1, x
        sta go + 2
go:     jsr $ffff
        jmp main

cueBeat: .byte 4, 8, 16, 17, 18, 20, 255
scenes:  .word cursor, typing, wobble, collapse, handover, burst, showtime

// 1. READY. and a blinking cursor
cursor: lda frac
        and #$80
        ora #$20
        ldx typed
        sta SCREEN + 6*40, x
        rts

// 2. someone types, four characters to the beat
typing: lda beat
        sec
        sbc #4
        asl
        asl
        sta tmp
        lda frac
        asl
        rol
        rol
        and #3
        ora tmp
        cmp #COMMAND_LEN
        bcc !+
        lda #COMMAND_LEN
!:      sta tmp
        ldx typed
!:      cpx tmp
        bcs !+
        lda command, x
        sta SCREEN + 6*40, x
        inx
        bne !-
!:      stx typed
        jmp cursor

// 3. the picture loses its grip, a little more on every beat
wobble: jsr cursor
        lda beat
        and #7
        clc
        adc #>RIPPLE
        sta rip0 + 2
        sta rip1 + 2
        sta rip2 + 2
        sta rip3 + 2
        lda wave
        clc
        adc #5
        sta wave
        tay
        ldx #WOBBLE_TOP - FIRST // only lines with text: NTSC has no time to spare
rip0:   lda RIPPLE, y
        sta SHIFT + 0, x
        iny
rip1:   lda RIPPLE, y
        sta SHIFT + 1, x
        iny
rip2:   lda RIPPLE, y
        sta SHIFT + 2, x
        iny
rip3:   lda RIPPLE, y
        sta SHIFT + 3, x
        iny
        txa
        clc
        adc #4
        tax
        cpx #WOBBLE_END - FIRST
        bne rip0
        // a rolling hum bar, two lines per frame
        ldx hum
        lda #6
        sta PAPER, x
        sta PAPER + 1, x
        txa
        clc
        adc #24
        cmp #LINES
        bcc !+
        sbc #LINES
!:      tax
        lda #4
        sta PAPER, x
        sta PAPER + 1, x
        ldx hum
        inx
        inx
        cpx #LINES
        bcc !+
        ldx #0
!:      stx hum
        rts

// 4. switched off: the tube collapses to a line within one beat
collapse:
        lda frac
        lsr
        lsr
        tax
        lda collapseTo, x
        sta tmp
        lda height
        bne shut
        lda #LINES - CENTER     // first call
        sta height
shut:   lda height
        cmp tmp
        beq done
        bcc done
        dec height
        lda #CENTER             // black out CENTER - height and CENTER + height
        sec
        sbc height
        bcc !+
        tax
        jsr blackLine
!:      lda #CENTER
        clc
        adc height
        cmp #LINES
        bcs shut
        tax
        jsr blackLine
        jmp shut
done:   cmp #2
        bne !+
        ldx #2                  // what is left glows white
        lda #1
glow:   sta BORDER + CENTER - 1, x
        sta PAPER + CENTER - 1, x
        dex
        bpl glow
!:      rts
blackLine:
        lda #0
        sta BORDER, x
        sta PAPER, x
        lda #HIDE16
        sta SHIFT, x
        rts

// 5. behind the black, swap the set: logo in, second kernel in
handover:
        lda typed
        beq !+
        lda #0
        sta typed
        ldx #0
        jsr clearScreen
        jsr drawLogo
        ldx #<-20
        jsr drawStripes
        lda #>KERNEL2
        sta nextKernel + 1
!:      rts

// 6. the line bursts into the badge stripes
burst:  lda beat
        sec
        sbc #18
        lsr                     // beat bit 0 -> carry
        lda frac
        ror
        lsr
        tax
        lda burstTo, x
        tax
        bmi !+
        cpx lastBand            // everything inside the old band is blue already
        bcc !+
        ldy lastBand
        cpy #BAND_MIN
        stx lastBand
        bcs drawOuterStripes
!:      stx lastBand
        jmp drawStripes

// 7. on show: stripes bounce with the beat, the machine introduces itself
showtime:
        lda frac
        lsr
        lsr
        tax
        lda bounce, x
        tax
        jsr drawOuterStripes
        ldx typed
        cpx #40
        bcs !+
        txa
        bne column
        lda #SHOW11             // unhide the raster lines of the text rows
        ldy #FIRST + LINES - TEXTTOP
open:   sta MODE + TEXTTOP - FIRST - 1, y
        dey
        bne open
column: lda videoText, x
        sta SCREEN + 19*40, x
        lda sidText, x
        sta SCREEN + 21*40, x
        inc typed
!:      rts

// The same, for a blue band that is known to be at least BAND_MIN high
drawOuterStripes:
        txa
        eor #$ff
        sec
        adc #64
        tax
        jmp eachLine + BAND_MIN * 18    // 18 bytes of code per step

// Paint the stripes mirrored around CENTER. X = height of the blue band, negative while hidden
drawStripes:
        stx tmp
        lda #0
        sec
        sbc tmp
        clc
        adc #64
        tax
eachLine:
        .for (var d = 0; d <= REACH; d++) {
                lda stripeProfile + d, x
                sta STRIPE + CENTER + d
                sta STRIPE + CENTER - d
                lda modeProfile + d, x
                sta MODE + CENTER + d
                sta MODE + CENTER - d
        }
        rts

// ---------------------------------------------------------------- interrupts
        .align $100
irq1:   sta zA                  // up to 7 cycles of jitter on entry
        stx zX
        sty zY
        lda #<irq2
        sta $fffe
        inc $d012
        asl $d019
        tsx
        cli
        .fill 40, $ea
irq2:   txs                     // at most 1 cycle of jitter now
        wait(STABLE)
lineFix: .byte $c9, $00         // 2, 3 or 4 cycles for 63, 64 or 65 per line
        lda $d012
        cmp $d012
        beq !+                  // removes the last cycle
!:      ldy #9
!:      dey
        bne !-
        nop
        nop
kernel: jmp KERNEL1

kernelDone:
        lda #<irq1
        sta $fffe
        lda #FIRST - 3
        sta $d012
        asl $d019
nextKernel:
        lda #>KERNEL1           // both kernels start on a page boundary
        sta kernel + 2
        lda #SHOW16
        sta $d016
        jsr advance
        lda zA
        ldx zX
        ldy zY
nmi:    rti

advance:
        jsr musicPlay           // before the clock moves: pictures need a frame to appear
        inc frames
        lda fracLo
        clc
        adc stepLo
        sta fracLo
        lda frac
        adc stepHi
        sta frac
        bcc !+
        inc beat
!:      rts

// ---------------------------------------------------------------- kernel generator
// Per line: border, paper and one mode register, then padding to the exact
// line length. The padding of normal lines copies next frame's values from
// the tables into the code, so animation costs no extra CPU time.
setTarget:
        sta gp
        stx gpHi
        rts

makeKernel:
        sta template + 13
        stx template + 11
        lda #0
        sta line
        sta qLine
        sta qField
genLine:
        ldx line
        lda gp
        clc
        adc #1
        sta IMMLO, x
        lda gpHi
        adc #0
        sta IMMHI, x
        ldx #0
!:      lda template, x
        jsr emit
        inx
        cpx #15
        bne !-
        lda line                // is this a bad line?
        clc
        adc #FIRST
        cmp #51
        bcc normal
        cmp #244
        bcs normal
        and #7
        cmp #3
        bne normal
        lda cpl
        sec
        sbc #43 + 18
        jsr emitDelay
        jmp nextLine
normal: lda #5
        sta count
copyOne:
        lda line
        cmp qLine
        bcs !+
        lda #8
        jsr emitDelay
        jmp copied
!:      lda #$ad                // lda table + line
        jsr emit
        lda qLine
        jsr emit
        ldx qField
        lda srcHi, x
        jsr emit
        lda #$8d                // sta immediate operand
        jsr emit
        ldy qLine
        ldx qField
        lda IMMLO, y
        clc
        adc fieldOffset, x
        php
        jsr emit                // clears Y
        ldy qLine
        plp
        lda IMMHI, y
        adc #0
        jsr emit
        inc qField
        lda qField
        cmp #3
        bne copied
        lda #0
        sta qField
        inc qLine
copied: dec count
        bne copyOne
        lda cpl
        sec
        sbc #18 + 40
        jsr emitDelay
nextLine:
        inc line
        lda line
        cmp #LINES
        beq !+
        jmp genLine
!:      lda #$4c
        jsr emit
        lda #<kernelDone
        jsr emit
        lda #>kernelDone
emit:   ldy #0
        sta (gp), y
        inc gp
        bne !+
        inc gpHi
!:      rts

emitDelay:                      // A = cycles, 2 or more
        lsr
        tax
        bcc !+
        lda #$24                // odd: one 3-cycle "bit zp"
        jsr emit
        lda #$02
        jsr emit
        dex
!:      cpx #0
        beq !+
        lda #$ea
        jsr emit
        dex
        jmp !-
!:      rts

template:       lda #0
                sta $d020
                lda #0
                sta $d021
                ldx #0
                stx $d016
fieldOffset:    .byte 0, 5, 10
srcHi:          .byte 0, 0, 0

// ---------------------------------------------------------------- detection
// The length of a frame in cycles identifies every VIC-II:
// $4c PAL 63x312   $4f PAL-N 65x312   $42 NTSC 65x263   $41 old NTSC 64x262
detectVideo:
        lda #$ff
        sta $dd04
        sta $dd05
        jsr frameStart
        lda #$19
        sta $dd0e
        jsr frameStart
        lda #0
        sta $dd0e
        lda #$ff
        sec
        sbc $dd05
        ldx #3
!:      cmp frameHi, x
        beq !+
        dex
        bne !-                  // unknown: assume PAL
!:      lda cplOf, x
        sta cpl
        lda stepLoOf, x
        sta stepLo
        lda stepHiOf, x
        sta stepHi
        lda fixOp, x
        sta lineFix
        lda fixArg, x
        sta lineFix + 1
        lda videoName, x
        tax
        ldy #0
!:      lda videoNames, x
        sta videoText + 11, y
        inx
        iny
        cpy #13
        bne !-
        rts
frameStart:
        lda $d011
        bpl frameStart
!:      lda $d011
        bmi !-
        rts
frameHi:  .byte $4c, $4f, $42, $41
cplOf:    .byte 63, 65, 65, 64
fixOp:    .byte $c9, $ea, $ea, $24
fixArg:   .byte $00, $ea, $ea, $02
.function step(fps) { .return round(65536 * 125 / 60 / fps) }
.var steps = List().add(step(50.125), step(50.46), step(59.826), step(60.99))
stepLoOf: .fill 4, <steps.get(i)
stepHiOf: .fill 4, >steps.get(i)
videoName: .byte 0, 13, 26, 39

// Second SID: start a sawtooth on SID 2, then freeze SID 1. In dual-mono mode
// the freeze reaches both chips, in stereo SID 2 keeps running.
detectSids:
        lda #3
        sta voices
        ldx #$18
        lda #0
!:      sta $d400, x
        sta $d420, x
        dex
        bpl !-
        lda #$ff
        sta $d42e
        sta $d42f
        lda #$20
        sta $d432
        lda #$08
        sta $d412
        ldy #100
        ldx $d43b
        stx tmp
!:      lda $d43b
        cmp tmp
        bne stereo
        dey
        bne !-
        beq model1
stereo: lda #6
        sta voices
        jsr sidModel2
        ldx #0
!:      lda stereoText, x
        sta sidText + 20, x
        inx
        cpx #20
        bne !-
        lda sid2
        ldy #31
        jsr putModel
model1:
        lda #$ff
        sta $d412
        sta $d40e
        sta $d40f
        lda #$20
        sta $d412
        lda $d41b
        ldy #11
putModel:
        ldx #0                  // 8580 reads 2, 6581 reads 3
        cmp #2
        beq !+
        ldx #4
        cmp #3
        beq !+
        ldx #8
!:      lda #4
        sta count
!:      lda models, x
        sta sidText, y
        inx
        iny
        dec count
        bne !-
        lda #0
        sta $d412
        rts
sidModel2:
        lda #$ff
        sta $d432
        sta $d42e
        sta $d42f
        lda #$20
        sta $d432
        lda $d43b
        sta sid2
        lda #0
        sta $d432
        rts

// ---------------------------------------------------------------- setup
copyFont:
        lda #$33
        sta $01
        ldx #0
!:      lda $d000, x
        sta CHARSET, x
        lda $d100, x
        sta CHARSET + $100, x
        inx
        bne !-
        lda #$37
        sta $01
!:      .for (var p = 0; p < ceil(logoChars.getSize() / 256); p++) {
                lda logoCharData + p*256, x
                sta CHARSET + $200 + p*256, x
        }
        inx
        bne !-
        rts

makeTables:
        ldx #0
!:      lda #14
        sta BORDER, x
        lda #6
        sta PAPER, x
        lda #SHOW16
        sta SHIFT, x
        lda #0
        sta STRIPE, x
        sta wobbleSum, x
        lda #HIDE11
        sta MODE, x
        inx
        bne !-
page:   lda wobbleSum, x        // RIPPLE page p = sine * p / 32
        lsr
        lsr
        lsr
        lsr
        lsr
        ora #SHOW16
ripPage: sta RIPPLE, x
        lda wobbleSum, x
        clc
        adc sine, x
        sta wobbleSum, x
        inx
        bne page
        inc ripPage + 2
        lda ripPage + 2
        cmp #>RIPPLE + $800
        bne page
        rts

bootScreen:
        ldx #0
        jsr clearScreen
        ldx #39
!:      lda title, x
        sta SCREEN + 1*40, x
        lda memory, x
        sta SCREEN + 3*40, x
        dex
        bpl !-
        ldx #5
!:      lda ready, x
        sta SCREEN + 5*40, x
        dex
        bpl !-
        ldx #0
        lda #14
!:      .for (var p = 0; p < 4; p++) sta $d800 + p*256, x
        inx
        bne !-
        rts

clearScreen:                    // X = 0
        lda #$20
!:      .for (var p = 0; p < 4; p++) sta SCREEN + p*250, x
        inx
        bne !-
        rts

drawLogo:
        ldx #21
!:      .for (var r = 0; r < 6; r++) {
                lda logoMap + r*22, x
                sta SCREEN + (8 + r)*40 + 9, x
        }
        lda #1
        .for (var r = 0; r < 6; r++) sta $d800 + (8 + r)*40 + 9, x
        dex
        bpl !-
        ldx #39
!:      lda #14
        sta $d800 + 19*40, x
        lda #3
        sta $d800 + 21*40, x
        dex
        bpl !-
        rts

// ---------------------------------------------------------------- data
.encoding "screencode_upper"
title:      .text "    **** COMMODORE 64 BASIC V2 ****     "
memory:     .text " 64K RAM SYSTEM  38911 BASIC BYTES FREE "
ready:      .text "READY."
command:    .text @"LOAD\"EVOLUTION\""
.label COMMAND_LEN = * - command
videoText:  .text "   VIC-II                               "
sidText:    .text "   SID 1               ONE SID OR MONO  "
stereoText: .text "   SID 2            "
videoNames: .text "PAL    63X312PAL-N  65X312NTSC   65X263NTSC-A 64X262"
models:     .text "85806581 SID"

sine:       .fill 256, round(15.5 + 15.5 * sin(toRadians(i * 360 * 3 / 256)) * (0.65 + 0.35 * sin(toRadians(i * 360 * 5 / 256))))
collapseTo: .fill 64, 2 + round((LINES - CENTER - 2) * pow(max(0, 1 - i / 48), 2.2))
burstTo:    .fill 128, min(38, round(-16 + 46 * (1 - pow(1 - i / 127, 3) * cos(i / 127 * PI * 1.5))))
bounce:     .fill 64, 30 + round(6 * pow(1 - i / 63, 3) * sin(min(1, i / 6) * PI / 2))

// distance from the leading edge -> colour: blue inside, badge stripes, white rim
.function profile(d) {
        .if (d < 0) .return 6
        .if (d < 20) .return List().add(6, 5, 7, 8, 2).get(floor(d / 4))
        .if (d < 22) .return 1
        .return 0
}
.align $100
stripeProfile: .fill 64 + REACH + 32, profile(i - 64)
.align $100
modeProfile:   .fill 64 + REACH + 32, (i - 64) < 22 ? SHOW11 : HIDE11

logoMap:      .import binary "../build/logo_map.bin"
logoCharData: .fill logoChars.getSize(), logoChars.get(i)
.errorif * > $2000, "main code runs into the charset"
.print "main: " + (* - start) + " bytes"
.label wobbleSum = $3f00

* = $2800 "Music"
#import "music.asm"
.errorif patHi > $3000, "music runs into the tables"
