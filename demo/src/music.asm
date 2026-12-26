// EVO64 demo - dual-SID music player and tune
//
// Driven by the demo's (beat, frac) clock instead of counting frames, so the
// tempo is 125 BPM on every machine and picture and sound share one timeline.
//
//   SID 1  kick + bass | arpeggio    | drums   complete on its own (mono)
//   SID 2  lead or pad | kick + bass | echo    only played on a stereo machine
//
// Kick and bass play on both chips, which puts them in the middle.
// Variables beat, frac, voices and mp (pointer) live in the main program.

.const SONG_LOOP = 5            // bar the song returns to
.const SONG_END  = 37
.const PREP = 42                // frac within a step (0-63) where the next step is prepared

// ---------------------------------------------------------------- instruments
.var iTab = List()
.var iGate = List()
.var iWidth = List()
.var iDepth = List()
.var iAD = List()
.var iSR = List()
.var tWave = List()
.var tPitch = List()
// table: wave, pitch, wave, pitch.. (pitch 0 = play the note)
.function instrument(ad, sr, gate, width, depth, table) {
        .eval iTab.add(tWave.size())
        .for (var i = 0; i < table.size(); i += 2) {
                .eval tWave.add(table.get(i))
                .eval tPitch.add(table.get(i + 1))
        }
        .eval tWave.add(0)
        .eval tPitch.add(0)
        .eval iAD.add(ad)
        .eval iSR.add(sr)
        .eval iGate.add(gate)
        .eval iWidth.add(width)
        .eval iDepth.add(depth)
        .return iAD.size() - 1
}
.var drums = Hashtable()
// Every sound opens with one frame of $09 (gate + test bit), which restarts the
// oscillator. With decay 0 the sustain level sets the loudness of an instrument.
.eval drums.put("k", instrument($00, $f8, 0, 6, 0, List().add($09,$70, $81,$70, $41,$11, $41,$0b, $11,$07, $11,$05, $11,$04, $11,$04, $10,$03)))
.eval drums.put("h", instrument($00, $53, 0, 0, 0, List().add($09,$f8, $81,$f8, $80,$f8)))
.eval drums.put("o", instrument($00, $57, 0, 0, 0, List().add($09,$f0, $81,$f0, $80,$e8)))
.eval drums.put("c", instrument($00, $98, 0, 0, 0, List().add($09,$50, $81,$58, $81,$2c, $81,$50, $81,$30, $80,$40)))
.eval drums.put("t", instrument($00, $42, 0, 0, 0, List().add($09,$70, $81,$70, $80,$28)))
.eval drums.put("z", instrument($0a, $00, 0, 5, 0, List().add($81,$80, $41,$70, $41,$58, $41,$44, $41,$34, $41,$28, $41,$1e, $41,$16, $41,$10, $41,$0b, $41,$07, $41,$04, $41,$02)))
.eval drums.put("x", instrument($0b, $00, 0, 0, 0, List().add($09,$ff, $81,$ff, $81,$c0, $81,$a0, $81,$90)))
.var BASS  = instrument($06, $c8, 5, 6, 0, List().add($09,$70, $81,$70, $41,0))
.eval        instrument($04, $a8, 5, 0, 0, List().add($09,$70, $81,$70, $21,0))   // the same on SID 2
.var SUB   = instrument($97, $a9, 0, 4, 0, List().add($09,0, $41,0))                 // long notes
.var ARP   = instrument($00, $98, 5, 5, 0, List().add($09,1, $41,1, $41,1, $41,0, $11,0))
.var ECHO  = instrument($00, $58, 5, 5, 0, List().add($09,1, $41,1, $11,1, $11,0))
.var ARP2  = instrument($00, $68, 5, 5, 0, List().add($09,1, $41,1, $11,1, $11,0))   // behind the theme
.var HARM  = instrument($00, $59, 0, 4, 1, List().add($09,1, $41,1, $41,0))
.var SOFT  = instrument($28, $69, 0, 7, 1, List().add($09,0, $41,0))
.var LEAD  = instrument($08, $a9, 0, 6, 1, List().add($09,1, $41,1, $41,1, $41,0))
.var PAD   = instrument($a0, $6a, 0, 5, 0, List().add($41,0))
.var DRONE = instrument($c9, $a8, 0, 4, 1, List().add($41,0))

// ---------------------------------------------------------------- player
// A = 0 for a PAL clock, 12 for an NTSC clock
musicInit:
        tax
        ldy #0                  // top octave from the table, the rest by halving
!:      lda topLo, x
        sta freqLo + 72, y
        lda topHi, x
        sta freqHi + 72, y
        inx
        iny
        cpy #12
        bne !-
        ldx #71
!:      lda freqHi + 12, x
        lsr
        sta freqHi, x
        lda freqLo + 12, x
        ror
        sta freqLo, x
        dex
        bpl !-
        ldx #mVarsEnd - mVars - 1
        lda #0
!:      sta mVars, x
        dex
        bpl !-
        ldx #$18
!:      sta $d400, x
        sta $d420, x
        dex
        bpl !-
        lda #$1f                // low-pass, full volume
        sta $d418
        ldx voices
        cpx #6
        bne !+
        sta $d438
        lda #$47                // all of SID 2 goes through its filter
        sta $d437
!:      lda #$ff                // the first prepare moves on to bar 0, row 0
        sta mBar
        lda #15
        sta mRow
        jsr nextRow
        ldx voices
        dex
        jsr prepare
        lda #1
        sta mReady
        rts

musicPlay:                      // once per frame
        ldy #0
        lda frac
        and #$3f
        cmp #PREP
        lda mReady
        bcs !late+
        beq !go+                // step already triggered
        sty mReady
        ldy #2
        bne !go+
!late:  bne !go+                // next step already prepared
        inc mReady
        ldy #1
!go:    cpy #1
        bcc !go+
        ldx voices
        dex
        cpy #2
        beq !+
        jsr nextRow
        jsr prepare
        jmp !go+
!:      jsr sweep
        ldx voices
        dex
        jsr trigger
!go:
        inc mLfo                // slow triangle for pulse width and vibrato
        lda mLfo
        bpl !+
        eor #$ff
!:      sta mTri
        asl
        asl
        asl
        sta mPwLo
        lda mTri
        lsr
        lsr
        lsr
        lsr
        lsr
        sta mPwHi
        lda mLfo                // vibrato is eight times as fast
        asl
        asl
        asl
        bpl !+
        eor #$ff
!:      lsr
        sec
        sbc #32
        sta mVib

        ldx voices
        dex
voice:  ldy mTab, x             // step through the wave table
        lda tabWave, y
        beq !+                  // end: hold the last entry
        sta mWave, x
        lda tabPitch, y
        sta mFixed, x
        inc mTab, x
!:      lda mGate, x            // timed note end
        beq !+
        dec mGate, x
        bne !+
        lda #$fe
        sta mMask, x
!:      ldy sidOffset, x
        lda mWave, x
        and mMask, x
        sta $d404, y
        lda mPwLo
        sta $d402, y
        lda mPwHi
        clc
        adc mWidth, x
        sta $d403, y
        lda mFixed, x
        cmp #2
        bcs drumPitch
        cmp #1
        bne !+
        lda mLo, x              // an octave up
        asl
        sta $d400, y
        lda mHi, x
        rol
        bne drumPitch
!:      lda mGlide, x
        beq !+
        jsr glide
!:      lda mDepth, x
        beq !still+
        lda mAge, x             // vibrato arrives late, like a player's would
        cmp #18
        bcs !+
        inc mAge, x
!still: lda mLo, x
        sta $d400, y
        lda mHi, x
        jmp drumPitch
!:      lda mLo, x
        clc
        adc mVib                // signed, centred on the note
        sta $d400, y
        lda mVib
        ora #$7f
        bmi !+
        lda #0
!:      adc mHi, x
drumPitch:
        sta $d401, y
        dex
        bmi !+
        jmp voice
!:

        // filters: automation, plus a pluck on every arpeggio note
        lda mPluck
        lsr
        lsr
        lsr
        eor #$ff
        sec
        adc mPluck
        sta mPluck
        clc
        adc mCut1 + 1
        clc
        adc cutAdd
        sta $d416
        lda mFixed              // the bass is filtered, kick and attack noise are not
        cmp #2
        lda #$a3
        bcc !+
        lda #$a2
!:      sta $d417
        lda voices
        cmp #6
        bne !+
        lda mTri
        lsr
        lsr
        lsr
        clc
        adc mCut2 + 1
        clc
        adc cutAdd + 1
        sta $d436
        lda mFixed + 4
        cmp #2
        lda #$87
        bcc !out+
        lda #$85
!out:   sta $d437
!:      rts

// slide an eighth of the way to the target pitch
glide:  lda mToLo, x
        sec
        sbc mLo, x
        sta mTmp
        lda mToHi, x
        sbc mHi, x
        .for (var i = 0; i < 3; i++) {
                cmp #$80
                ror
                ror mTmp
        }
        sta mTmp2
        lda mLo, x
        clc
        adc mTmp
        sta mLo, x
        lda mHi, x
        adc mTmp2
        sta mHi, x
        rts

nextRow:                        // advance the song by one step, keeps X
        stx mTmp
        ldy mRow
        iny
        cpy #16
        bcc !+
        ldy #0
        ldx mBar
        inx
        cpx #SONG_END
        bcc !bar+
        ldx #SONG_LOOP
!bar:   stx mBar
!:      sty mRow
        ldx mTmp
        rts

sweep:                          // filter automation, once per step
        ldx mBar
        lda mRow
        bne !+
        sta mCut1
        sta mCut2
        lda cut1, x
        sta mCut1 + 1
        lda cut2, x
        sta mCut2 + 1
        lda voices
        cmp #6
        bne !+
        lda vol2, x
        sta $d438
!:      lda mCut1
        clc
        adc cut1Lo, x
        sta mCut1
        lda mCut1 + 1
        adc cut1Hi, x
        sta mCut1 + 1
        lda mCut2
        clc
        adc cut2Lo, x
        sta mCut2
        lda mCut2 + 1
        adc cut2Hi, x
        sta mCut2 + 1
        rts

// Fetch the next step for voices X to 0. A note that is about to be
// retriggered is silenced now, so its envelope starts cleanly.
prepare:
!next:  stx mTmp
        cpx #1
        bne !+
        lda voices              // mono: the arpeggio voice also carries the theme
        cmp #6
        beq !+
        ldx #6
!:      lda mBar
        clc
        adc orderLo, x
        sta mp
        lda orderHi, x
        ldx mTmp
        adc #0
        sta mp + 1
        ldy #0
        lda (mp), y             // pattern number for this bar
        tay
        lda patLo, y
        sta mp
        lda patHi, y
        sta mp + 1
        ldy #0
        lda (mp), y
        sta mInst, x
        ldy mRow
        iny
        lda (mp), y
        sta mNext, x
        beq !+
        bmi !+
        lda #$fe
        sta mMask, x
        ldy sidOffset, x
        lda #0
        sta $d405, y
        sta $d406, y
!:      dex
        bpl !next-
        rts

trigger:                        // start the prepared step on voices X to 0
!next:  lda mNext, x
        bne !+
        jmp !skip+
!:      bpl !+
        and #$7f                // tied note: only the target pitch changes
        tay
        lda freqLo, y
        sta mToLo, x
        lda freqHi, y
        sta mToHi, x
        lda #1
        sta mGlide, x
        bne !skip+
!:      cmp #1
        beq !skip+              // note off: prepare has closed the gate
        cmp #$60
        bcc !note+
        and #$1f
        tay                     // drum: brings its own instrument and pitch
        bpl !start+
!note:  ldy mInst, x
        cpy #BASS               // all three bass sounds follow the chord
        bcc !+
        cpy #SUB + 1
        bcs !+
        ldy mBar
        clc
        adc root, y
!:      tay
        lda freqLo, y
        sta mLo, x
        lda freqHi, y
        sta mHi, x
        lda #0
        sta mGlide, x
        cpx #1
        bne !+
        lda #$38
        sta mPluck
!:      ldy mInst, x
        cpx #4                  // SID 2 has its own version of the bass
        bne !start+
        cpy #BASS
        bne !start+
        iny
!start: lda insTab, y
        sta mTab, x
        lda insGate, y
        sta mGate, x
        lda insWidth, y
        sta mWidth, x
        lda insDepth, y
        sta mDepth, x
        lda #0
        sta mAge, x
        lda #$ff
        sta mMask, x
        lda insAD, y
        sta mTmp
        lda insSR, y
        ldy sidOffset, x
        sta $d406, y
        lda mTmp
        sta $d405, y
!skip:  dex
        bmi !+
        jmp !next-
!:      rts

sidOffset: .byte 0, 7, 14, $20, $27, $2e
.function pitch(n, clock) { .return round(440 * pow(2, (n + 12 - 69) / 12) * 16777216 / clock) }
topLo:  .fill 12, <pitch(72 + i, 985248)
        .fill 12, <pitch(72 + i, 1022727)
topHi:  .fill 12, >pitch(72 + i, 985248)
        .fill 12, >pitch(72 + i, 1022727)

insTab:   .fill iTab.size(), iTab.get(i)
insGate:  .fill iGate.size(), iGate.get(i)
insWidth: .fill iWidth.size(), iWidth.get(i)
insDepth: .fill iDepth.size(), iDepth.get(i)
insAD:    .fill iAD.size(), iAD.get(i)
insSR:    .fill iSR.size(), iSR.get(i)
tabWave:  .fill tWave.size(), tWave.get(i)
tabPitch: .fill tPitch.size(), tPitch.get(i)

// ---------------------------------------------------------------- patterns
// one bar of 16 steps:  C4 = note   ~C4 = glide to   . = hold   - = off   letter = drum
.var noteOf = Hashtable()
.var names = List().add("C","C#","D","D#","E","F","F#","G","G#","A","A#","B")
.for (var o = 0; o < 7; o++) .for (var s = 0; s < 12; s++) .eval noteOf.put(names.get(s) + o, o * 12 + s)
.function stepValue(t) {
        .if (t == ".") .return 0
        .if (t == "-") .return 1
        .if (drums.containsKey(t)) .return $60 + drums.get(t)
        .if (t.charAt(0) == '~') .return $80 + noteOf.get(t.substring(1, t.size()))
        .return noteOf.get(t)
}
.function words(text) {
        .var list = List()
        .var word = ""
        .for (var i = 0; i < text.size(); i++) {
                .if (text.charAt(i) == ' ') {
                        .eval list.add(word)
                        .eval word = ""
                } else .eval word = word + text.charAt(i)
        }
        .eval list.add(word)
        .return list
}
.var pats = List()
.var patIns = List()
.function pattern(ins, text) {
        .var t = words(text)
        .if (t.size() != 16) .error "a pattern needs 16 steps: " + text
        .eval pats.add(t)
        .eval patIns.add(ins)
        .return pats.size() - 1
}
// three chord tones rolling against four beats, and an echo two steps later
.function arp(ins, chord, delay) {
        .var s = ""
        .for (var i = 0; i < 16; i++) .eval s = s + (i > 0 ? " " : "") + chord.get(mod(mod(i + 16 - delay, 16), 3))
        .return pattern(ins, s)
}
.var FM = List().add("F4","C5","G#4")
.var DB = List().add("F4","C5","G#4")           // with the bass on C#: C# major 7
.var AB = List().add("D#4","C5","G#4")
.var EB = List().add("D#4","A#4","G4")
.var BB = List().add("F4","C#5","A#4")
.var CM = List().add("E4","C5","G4")            // the E natural pulls back to F

.var __ = pattern(0, ". . . . . . . . . . . . . . . .")
// SID 1: kick and bass (written in F, moved to the chord by the root table)
.var KB = pattern(BASS, "k . F1 F1 k . F1 F2 k . F1 F1 k . F2 F1")
.var KF = pattern(BASS, "k . F1 F1 k . F1 F2 k . F1 F1 F1 F2 F1 F2")
.var K4 = pattern(BASS, "k . . . k . . . k . . . k . . .")
.var K8 = pattern(BASS, "k . . . k . . . k . . . k . k .")
.var BR = pattern(BASS, "- . . . . . . . . . . . . . . .")
.var OFF = pattern(BASS, "z . . . . . . . F1 . . . . . . .")
// SID 1: drums
.var TY = pattern(0, ". t t t t t t t t t t t t t t t")
.var H1 = pattern(0, "h . o . h . o . h . o . h . o h")
.var H2 = pattern(0, "h . o h c . o . h h o h c . o h")
.var HF = pattern(0, "h . o h c . o . h h o h c c h c")
.var BD = pattern(0, "c . . . c . . . c . c . c c c c")
.var HO = pattern(0, "x . . . . . o . . . o . . . o .")
.var CR = pattern(0, "- . . . . . . . x . . . . . c c")
.var X2 = pattern(0, "x . o h c . o . h h o h c . o h")
.var KW = pattern(BASS, "k . F1 F1 k . C2 F1 k . F1 F2 k . C2 F1")
.var LB = pattern(SUB, "F1 . . . . . . . . . . . . . . .")
.var CQ = pattern(0, "c . . . c . . . c . . . c . . .")
// SID 1: arpeggio, full and behind the theme, and its echo on SID 2
.var chords = List().add(FM, DB, AB, EB, BB, CM)
.var A = List()
.var B = List()
.var E = List()
.for (var i = 0; i < 6; i++) {
        .eval A.add(arp(ARP, chords.get(i), 0))
        .eval B.add(arp(ARP2, chords.get(i), 0))
        .eval E.add(arp(ECHO, chords.get(i), 2))
}
.var D1 = pattern(DRONE, "F1 . . . . . . . . . . . . . . .")
.var D2 = pattern(DRONE, ". . . . . . . . ~C2 . . . . . . .")
.var BU = pattern(ARP, "- . . . . . . . C4 F4 G4 G#4 C5 F5 G5 C6")
// SID 2: pad
.var P1 = pattern(PAD, "G#3 . . . . . . . . . . . . . . .")
.var P2 = pattern(PAD, "F3 . . . . . . . . . . . . . . .")
.var P3 = pattern(PAD, "G3 . . . . . . . . . . . . . . .")
.var P4 = pattern(PAD, "C4 . . . . . . . . . . . . . . .")
.var P5 = pattern(PAD, "A#3 . . . . . . . . . . . . . . .")
.var P6 = pattern(PAD, "E3 . . . . . . . . . . . . . . .")
.var PO = pattern(PAD, "- . . . . . . . C4 . . . . . . .")
.var L0 = pattern(LEAD, "- . . . . . . . F3 . ~C5 . . . . .")
// The theme: call, answer, call, climb. Every bar opens with the same 3-3-2 figure
.function theme(ins) {
        .var t = List()
        .eval t.add(pattern(ins, "C5 . . G#4 . . C5 . D#5 . . C#5 . . C5 ."))
        .eval t.add(pattern(ins, "C5 . . G#4 . . C5 . F5 . . D#5 . . C5 ."))
        .eval t.add(pattern(ins, "C5 . . G#4 . . C5 . D#5 . . C#5 . . C5 ."))
        .eval t.add(pattern(ins, "A#4 . . G4 . . A#4 . C5 . . A#4 . . G4 ."))
        .eval t.add(pattern(ins, "C5 . . G#4 . . C5 . G#5 . . F5 . . D#5 ."))
        .eval t.add(pattern(ins, "C#5 . . A#4 . . C#5 . F5 . . D#5 . . C#5 ."))
        .eval t.add(pattern(ins, "C5 . . G4 . . C5 . E5 . . . . . ~G5 ."))
        .return t
}
.var T = theme(LEAD)
.var S = theme(SOFT)
// second voice below the theme
.var H1_ = pattern(HARM, "G#4 . . F4 . . G#4 . C5 . . A#4 . . G#4 .")
.var H2_ = pattern(HARM, "G#4 . . F4 . . G#4 . C#5 . . C5 . . G#4 .")
.var H4_ = pattern(HARM, "G4 . . D#4 . . G4 . G#4 . . G4 . . D#4 .")
.var H6_ = pattern(HARM, "G#4 . . F4 . . G#4 . F5 . . C#5 . . C5 .")
.var H7_ = pattern(HARM, "A#4 . . F4 . . A#4 . C#5 . . C5 . . A#4 .")
.var H8_ = pattern(HARM, "G4 . . E4 . . G4 . C5 . . . . . E5 .")
.var H3_ = pattern(HARM, "G#4 . . D#4 . . G#4 . C5 . . A#4 . . G#4 .")
// the call alone, for the breakdown
.var Q1 = pattern(SOFT, "C5 . . G#4 . . C5 . D#5 . . . . . . .")
.var Q2 = pattern(SOFT, "A#4 . . G4 . . A#4 . D#5 . . . . . . .")

.for (var p = 0; p < pats.size(); p++) {
        pat: .byte patIns.get(p)
        .fill 16, stepValue(pats.get(p).get(i))
}
.label patData = * - pats.size() * 17
patLo:  .fill pats.size(), <(patData + i * 17)
patHi:  .fill pats.size(), >(patData + i * 17)

// ---------------------------------------------------------------- song, one entry per bar
// bars 0-4 follow the opening: cursor, typing, wobble x2, collapse and burst. Then:
//   5  groove     9  arpeggio     13  theme, softly     21  breakdown     25  theme, full     33  out
.function a(i) .return A.get(i)
.function b(i) .return B.get(i)
.function e(i) .return E.get(i)
.function t(i) .return T.get(i)
.function s(i) .return S.get(i)
order1: .byte __, __, K4, K8, OFF
        .byte KB, KW, KB, KF,  KB, KW, KB, KF
        .byte KB, KW, KB, KW, KB, KW, KB, KF
        .byte LB, LB, LB, LB
        .byte KB, KW, KB, KW, KB, KW, KB, KF
        .byte KB, KW, KB, KF
order2: .byte __, __, D1, D2, BU
        .byte __, __, __, __,  a(0), a(0), a(1), a(3)
        .byte b(0), b(1), b(2), b(3), b(0), b(1), b(4), b(5)
        .byte b(1), b(3), a(0), a(5)
        .byte b(0), b(1), b(2), b(3), b(0), b(1), b(4), b(5)
        .byte a(0), a(0), a(1), a(5)
order3: .byte __, TY, __, __, CR
        .byte X2, H1, H1, H1,  H2, H2, H2, HF
        .byte X2, H2, H2, H2, H2, H2, H2, HF
        .byte HO, __, CQ, BD
        .byte X2, H2, H2, HF, H2, H2, H2, HF
        .byte X2, H1, H1, HF
order4: .byte __, __, __, __, L0
        .byte P1, __, P2, P3,  P1, __, P2, P3
        .byte s(0), s(1), s(2), s(3), s(0), s(4), s(5), s(6)
        .byte Q1, Q2, Q1, s(6)
        .byte t(0), t(1), t(2), t(3), t(0), t(4), t(5), t(6)
        .byte P1, __, P2, P6
order5: .byte __, __, D1, D2, PO
        .byte KB, KW, KB, KF,  KB, KW, KB, KF
        .byte KB, KW, KB, KW, KB, KW, KB, KF
        .byte P2, P3, P1, P6
        .byte KB, KW, KB, KW, KB, KW, KB, KF
        .byte KB, KW, KB, KF
order6: .byte __, __, __, __, __
        .byte __, __, __, __,  e(0), e(0), e(1), e(3)
        .byte e(0), e(1), e(2), e(3), e(0), e(1), e(4), e(5)
        .byte e(1), e(3), e(0), e(5)
        .byte H1_, H2_, H3_, H4_, H1_, H6_, H7_, H8_
        .byte e(0), e(0), e(1), e(5)
// voice 2 on a mono machine
mono2:  .byte __, __, D1, D2, BU
        .byte __, __, __, __,  a(0), a(0), a(1), a(3)
        .byte s(0), s(1), s(2), s(3), s(0), s(4), s(5), s(6)
        .byte a(1), a(3), a(0), a(5)
        .byte t(0), t(1), t(2), t(3), t(0), t(4), t(5), t(6)
        .byte a(0), a(0), a(1), a(5)
// bass note of the chord above F:  F 0  C# 8  G# 3  D# 10  A# 5  C 7
root:   .byte 0, 0, 0, 0, 0
        .byte 0, 0, 8, 10,  0, 0, 8, 10
        .byte 0, 8, 3, 10, 0, 8, 5, 7
        .byte 8, 10, 0, 7
        .byte 0, 8, 3, 10, 0, 8, 5, 7
        .byte 0, 0, 8, 7
orderLo: .byte <order1, <order2, <order3, <order4, <order5, <order6, <mono2
orderHi: .byte >order1, >order2, >order3, >order4, >order5, >order6, >mono2
// filter cutoff at the start of each bar; it moves in a straight line to the next
.var c1 = List().add($08,$08,$06,$10,$20,  $08,$0a,$0c,$0e, $10,$14,$18,$1c,  $18,$1a,$1c,$1e,$20,$22,$24,$20,
        $0c,$12,$1a,$26,  $28,$2a,$2c,$2e,$30,$32,$34,$36,  $24,$1c,$14,$0c,  $08)
.var c2 = List().add($08,$08,$08,$12,$20,  $10,$12,$14,$16, $18,$1a,$1c,$1e,  $1c,$1e,$20,$22,$24,$26,$28,$24,
        $12,$18,$20,$30,  $34,$36,$38,$3a,$3c,$3e,$40,$42,  $28,$20,$18,$12,  $10)
// SID 2 sits behind SID 1 in the opening (low-pass + volume)
vol2:   .fill 4, $1a
        .fill SONG_END - 4, $1f
cut1:   .fill SONG_END, c1.get(i)
cut2:   .fill SONG_END, c2.get(i)
cut1Lo: .fill SONG_END, <((c1.get(i + 1) - c1.get(i)) * 16)
cut1Hi: .fill SONG_END, >((c1.get(i + 1) - c1.get(i)) * 16)
cut2Lo: .fill SONG_END, <((c2.get(i + 1) - c2.get(i)) * 16)
cut2Hi: .fill SONG_END, >((c2.get(i + 1) - c2.get(i)) * 16)
.print "music: " + (* - musicInit) + " bytes"

// ---------------------------------------------------------------- variables
.align $100
* = * "Music variables" virtual
freqLo: .fill 84, 0
freqHi: .fill 84, 0
mVars:
mBar:   .byte 0
mRow:   .byte 0
mReady: .byte 0
mTmp:   .byte 0
mTmp2:  .byte 0
mLfo:   .byte 0
mTri:   .byte 0
mVib:   .byte 0
mPwLo:  .byte 0
mPwHi:  .byte 0
mPluck: .byte 0
mCut1:  .word 0
mCut2:  .word 0
mNext:  .fill 6, 0
mInst:  .fill 6, 0
mTab:   .fill 6, 0
mWave:  .fill 6, 0
mFixed: .fill 6, 0
mGate:  .fill 6, 0
mMask:  .fill 6, 0
mWidth: .fill 6, 0
mDepth: .fill 6, 0
mAge:   .fill 6, 0
mGlide: .fill 6, 0
mLo:    .fill 6, 0
mHi:    .fill 6, 0
mToLo:  .fill 6, 0
mToHi:  .fill 6, 0
mVarsEnd:
