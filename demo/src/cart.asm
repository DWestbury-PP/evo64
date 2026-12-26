// 16K cartridge wrapper: unpacks the demo to RAM and starts it.
// The packed format is described in tools/pack.py.
.var payload = LoadBinary("../build/demo.pack")
.const RUN = $0800
.const UNPACK = $0200
.const src = $fb
.const dst = $fd
.const from = $f9
.const token = $f8
* = $8000 "Cartridge header"
        .word cold, cold
        .byte $c3, $c2, $cd, $38, $30           // "CBM80"
cold:   sei
        cld
        ldx #$ff
        txs
        lda #$37                                // data latch BEFORE direction register:
        sta $01                                 // the other order unmaps this ROM mid-instruction
        lda #$2f
        sta $00
        lda #$0b
        sta $d011
        lda #0
        sta $d020
        ldx #>($d000 - RUN)                     // clear RAM: the packed data skips long runs of zeros
        ldy #0
        sty dst
        lda #>RUN
        sta dst + 1
        tya
!:      sta (dst), y
        iny
        bne !-
        inc dst + 1
        dex
        bne !-
        lda dst + 1                             // then from $e000, leaving out the I/O area
        beq cleared
        lda #$e0
        sta dst + 1
        ldx #$20
        tya
        beq !-
cleared: ldx #0
!:      lda unpackCode, x
        sta UNPACK, x
        inx
        bne !-
        lda #<data
        sta src
        lda #>data
        sta src + 1
        lda #<RUN
        sta dst
        lda #>RUN
        sta dst + 1
        ldy #0
        jmp UNPACK

// Runs in RAM: the output may lie under this ROM. Writes there reach the RAM, but
// reading earlier output back needs the ROM switched off.
unpackCode:
.pseudopc UNPACK {
next:   jsr fetch
        beq done
        bmi match
        cmp #$7f
        beq skip
        tax                                     // literals
!:      jsr fetch
        jsr store
        dex
        bne !-
        beq next
skip:   jsr fetch
        clc
        adc dst
        sta dst
        php
        jsr fetch
        plp
        adc dst + 1
        sta dst + 1
        jmp next
match:  sta token
        jsr fetch
        eor #$ff                                // from = dst - offset - 1
        clc
        adc dst
        sta from
        lda dst + 1
        adc #$ff
        sta from + 1
        bit token
        bvc !+
        jsr fetch
        eor #$ff
        sec
        adc from + 1
        sta from + 1
!:      lda token
        and #$3f
        tax
        inx
        inx
        lda #$35
        sta $01
!:      lda (from), y
        jsr store
        inc from
        bne !+
        inc from + 1
!:      dex
        bne !--
        lda #$37
        sta $01
        bne next
done:   jmp RUN
fetch:  lda (src), y
        inc src
        bne !+
        inc src + 1
!:      cmp #0                                  // flags for the caller, X untouched
        rts
store:  sta (dst), y
        inc dst
        bne !+
        inc dst + 1
!:      rts
}
.errorif * - unpackCode > 256, "unpacker is over a page"
data:   .fill payload.getSize(), payload.get(i)
.errorif * > $c000, "cartridge is over 16K"
.print "cartridge: " + (* - $8000) + " bytes used of 16384"
        .fill $c000 - *, $ff
