// 16K cartridge wrapper: copies the demo to RAM and starts it.
.var payload = LoadBinary("../build/demo.prg", BF_C64FILE)
.const RUN = $0800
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
        ldy #0                                  // pointers: code in ROM cannot modify itself
        sty $fb
        sty $fd
        lda #>data
        sta $fc
        lda #>RUN
        sta $fe
        ldx #>(payload.getSize() + 255)
copy:   lda ($fb), y
        sta ($fd), y
        iny
        bne copy
        inc $fc
        inc $fe
        dex
        bne copy
        jmp RUN
        .align $100
data:   .fill payload.getSize(), payload.get(i)
.errorif * > $c000, "cartridge is over 16K"
.print "cartridge: " + (* - $8000) + " bytes used of 16384 (unpacked)"
        .fill $c000 - *, $ff
