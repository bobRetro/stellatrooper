    processor 6502
    include vcs.h

    MAC BANK_SWITCH
.Bank SET {1}
    ldx #.Bank
    sta $1ff8,x
    ENDM

MAXSPRITE               = $05
MAXMISSLE               = $02
SCREEN_HEIGHT           = $4c
SCREEN_WIDTH            = $a0
JOY_DELAY_TIME          = $02
FIRE_DELAY_TIME         = $1a

; Sprite AI states (spriteAction)
GET_NEW_OBJECT          = $00
FIND_HOLE               = $01
TROOPER_HIT             = $02
MAN_FALLING             = $03
TROOPER_FALLING         = $04
HELICOPTER_RIDE         = $05
PLANE_INIT              = $06
PLANE                   = $07
BOMB                    = $08
GROUNDKILL              = $09
DIVER                   = $0A
KILL_ALL_BUT_ME         = $0B
TROOPER_ATTACK          = $0C
TROOPER_JUMP            = $0D
HELI_FALLING            = $0E

; Sprite shape indices (shapes)
HELICOPTER_GR           = $00
PLANE_GR                = $01
BOMB_GR                 = $02
PARATROOPER_GR          = $03
MAN_NO_CHUTE_GR         = $04
MAN_HEAD_FIRST_GR       = $05
HELI_BLOWUP_GR          = $06
EXPL0_GR                = $09
EXPL1_GR                = $0A
EXPL2_GR                = $0B
EXPL3_GR                = $0C

; Game state machine (gameState)
STATE_TITLE             = $00
STATE_PLAY              = $01
STATE_DYING             = $02
STATE_GAMEOVER          = $03
STATE_LEVEL             = $04
STATE_BONUS             = $05

; Sound effect IDs ordered by priority (sfx0Type)
SFX_NONE                = $00
SFX_FIRE                = $01
SFX_HIT                 = $02
SFX_EXPLOSION           = $03
SFX_LAND                = $04
SFX_WAVE                = $05
SFX_GAMEOVER            = $06
SFX_BONUS               = $07

    SEG.U variables
    org $80

hpos                    ds.b #MAXSPRITE + 1 ; horizontal position of sprites
m1hpos                  ds.b #MAXMISSLE + 1 ; horizontal position of missles
vpos                    ds.b #MAXSPRITE + 1 ; vertical position of sprites
m1vpos                  ds.b #MAXMISSLE + 1 ; vertical position of missles
sprvmot                 ds.b #MAXSPRITE + 1 ; vertical motion for sprites
m1vmot                  ds.b #MAXMISSLE + 1 ; vertical motion for missles
sprhmot                 ds.b #MAXSPRITE + 1 ; horizontal motion for sprite
m1hmot                  ds.b #MAXMISSLE + 1 ; horizontal motion for missles
sizes                   ds.b #MAXSPRITE + 1 ; list of sprite sizes
sprtmot                 ds.b #MAXSPRITE + 1 ; list of sprite motion values
flglst                  ds.b #MAXSPRITE + 1 ; flags used for conflicts

nxtsprt                 ds.b #MAXSPRITE + 1 ; list sprites to draw this frame
sprtlst                 ds.b #MAXSPRITE + 1 ; persistent sorted sprite indices
shapes                  ds.b #MAXSPRITE + 1 ; list of sprite shapes
spriteAction            ds.b #MAXSPRITE + 1 ; various status variables for sprites
spriteVar               ds.b #MAXSPRITE + 1 ; 1 temp var for each sprite
p1hpos                  ds.b 1         ; horizontal position of player 1
frameCounter            ds.b 1
nxtsize                 ds.b 1
nxtheight               ds.b 1
nxtmot                  ds.b 1
p1pos                   ds.b 1
joyTimer                ds.b 1
rand1                   ds.b 1
rand2                   ds.b 1
planeCount              ds.b 1

tempvar                 ds.b 1
tempvar2                ds.b 1         ; another temp variable

missleFrame             ds.b 1
fire_timer              ds.b 1
explosion_timer         ds.b 1
foxholes                ds.b 1         ; bits 5-3 = left side, bits 2-0 = right side, bit 7 = base destroyed

score1                  ds.b 1
score2                  ds.b 1
score3                  ds.b 1

gameState               ds.b 1         ; 0=title, 1=play, 2=dying, 3=gameover
waveNumber              ds.b 1         ; current difficulty wave
waveKills               ds.b 1         ; kills toward next wave
gameOverTimer           ds.b 1         ; delay/debounce timer for title & game over
sfx0Type                ds.b 1         ; active channel 0 SFX type
sfx0Timer               ds.b 1         ; remaining frames for channel 0 SFX
shotPenaltyTimer        ds.b 1         ; 2-frame ticks for 5-sec shot-limit penalty (150 = 5s)
maxShots                ds.b 1         ; allowed simultaneous shots (3 normal, 2 blue, 1 red)

; Variables used in kernel, but can be overwriten outside of it
    SEG.U seg2
    org $f0

spritePointer           ds.b 1         ; pointer to current sprite
currentSprite           ds.b 1
vline                   ds.b 1         ; current vertical line being drawn
countP0                 ds.b 1         ; number of lines left to draw for player 0
countP1                 ds.b 1         ; number of lines left to draw for player 1
vposM1                  ds.b 1

P0_shapeLowByte         ds.b 1
P0_shapeHiByte          ds.b 1
P1_shapeLowByte         ds.b 1
P1_shapeHiByte          ds.b 1
colorlo                 ds.b 1
colorhi                 ds.b 1

    SEG code
    org $0000
    rorg $d000

startGame
    BANK_SWITCH 0
    sei
    cld
    ldx #$ff                           ; initialize stack pointer at top of ZP RAM
    txs
    lda #$0
    tax
loop_001
    sta $0,x                           ; clear TIA and RAM ($01-$ff)
    dex
    bne loop_001
    lda #$dd
    ldx #MAXSPRITE + #MAXMISSLE + 1
sg_clrspr
    sta vpos,x                         ; mark all sprites and missiles inactive
    dex
    bpl sg_clrspr
    lda #$20
    sta hpos                           ; initial X pos for title helicopter
    lda #$06
    sta p1pos                          ; center cannon angle
    lda #$4f
    sta p1hpos
    lda #SCREEN_HEIGHT - $13
    sta countP1
    lda #<shape0
    sta P0_shapeLowByte
    lda #<ship1
    sta P1_shapeLowByte
    lda #<colors
    sta colorlo
    lda #$01
    sta CTRLPF                         ; set background control register (reflect)
    lda #$82
    sta COLUBK                         ; dark blue sky background
    lda #$05
    sta COLUPF                         ; set playfield to gray
    lda #$9c
    sta COLUP1                         ; set cannon color
    lda #STATE_TITLE
    sta gameState
    lda #$14
    sta gameOverTimer
    lda #$ff
    sta explosion_timer
    lda #$03
    sta maxShots

; Beginning of a frame (262 NTSC lines: 3 VSYNC + 37 VBLANK + 192 Active + 30 Overscan)
frameStart
    inc frameCounter                   ; increment the frame counter
    lda #>shape0
    sta P0_shapeHiByte
    lda #>ship1
    sta P1_shapeHiByte
    lda #>colors
    sta colorhi
    lda #$0
    sta PF1                            ; clear the playfield
    sta spritePointer                  ; clear the sprite pointer variable
    sta countP0                        ; set lines to draw for p0 to 0
    sta GRP0                           ; clear player 0's graphic register
    lda #$56
    sta COLUP0                         ; set right side color
    lda #$02
    sta WSYNC                          ; finish overscan line 30
    sta VBLANK                         ; start vertical blanking
    sta VSYNC                          ; start vertical retrace (VSYNC line 1)
    sta WSYNC                          ; VSYNC line 2
    sta WSYNC                          ; VSYNC line 3
    lda #$00
    sta WSYNC                          ; end VSYNC, start VBLANK line 1
    sta VSYNC
    lda #44                            ; 44 -> 37 VBLANK scanlines
    sta TIM64T                         ; set timer for appropriate length
    lda gameState
    cmp #STATE_PLAY
    bne skip_firebutton
    jsr firebutton
skip_firebutton

    lda SWCHB                          ; read the console switch register
    and #$01                           ; check for reset switch
    bne noReset
    jsr startNewGame

noReset
    lda gameState
    beq skip_vblank_sprites            ; skip multiplexer on title screen
    jsr sortSprites
    jsr pri0
    jsr res0
    jsr zrtsprt
    jsr calcpos
    ldx nxtsprt
    stx currentSprite
    lda sizes,x
    sta nxtsize
    lda sprtmot,x
    sta nxtmot
    ldy shapes,x
    ldx shapeList,y
    stx P0_shapeLowByte
    stx colorlo
    ldx shapeheight,y
    stx nxtheight
skip_vblank_sprites

Loop2
    ldy INTIM
    bne Loop2                          ; waste time
    sty WSYNC                          ; wait for horizontal sync (Active Line 1)
    ldy #$00
    sty VBLANK                         ; end vertical blanking
    lda gameState
    bne not_title_state
    jmp titleScreen
not_title_state
    cmp #STATE_GAMEOVER
    bne not_gameover_state
    jmp gameOverBanner
not_gameover_state
    cmp #STATE_LEVEL
    bne not_level_state
    jmp levelBanner
not_level_state
    cmp #STATE_BONUS
    bne not_bonus_state
    jmp bonusScreen
not_bonus_state
    sty WSYNC
    sta HMOVE
    ldy p1pos
    lda p1hposlist,y
    sta p1hpos
    lda p1vposlist,y
    sta countP1
    lda p1shlo,y
    sta P1_shapeLowByte
    lda #>ship0
    sta P1_shapeHiByte
    sta WSYNC

joystick
    lda foxholes                       ; If the base has been destroyed (or dying)
    bpl joy_chk_swcha
    jmp joyNotMoved                    ; Skip joystick
joy_chk_swcha
    lda SWCHA
    tax
    inx
    bne joyMoved
    ldx #$0
    stx joyTimer
    beq joyNotMoved
joyMoved
    inc rand1
    ldy #$0
    dec joyTimer
    bpl joyNotMoved
    ldx maxShots
    ldy joy_delay_tbl-1,x
    sty joyTimer
    ldy #$0                            ; restore Y = 0 for REFP1
    ldx p1pos
    rol
joyCheckRight
    bcs joyCheckLeft
    cpx #$c
    beq joyNotMoved
    cpx #$6
    bmi noRefP1a
    ldy #$8
noRefP1a
    sty REFP1
    inx
    bne updatePosP1
joyCheckLeft
    rol
    bcs joyNotMoved
    cpx #$0
    beq joyNotMoved
    cpx #$7
    bmi noRefP1b
    ldy #$8
noRefP1b
    sty REFP1
    dex
updatePosP1
    stx p1pos
joyNotMoved
    sta WSYNC
    lda #SCREEN_HEIGHT                 ; number of lines to draw on screen
    sta vline
setup_p1_m1
    lda p1hpos
    sta WSYNC
    jsr calcPosP1
    sta HMP1
    sta WSYNC

resetLoopP1
    dey
    bpl resetLoopP1
    sta RESP1
    sta WSYNC

; Smart missile multiplexing: skip inactive slots so 1 shot = 60Hz, 2 = 30Hz
    ldy #$02
    ldx missleFrame
find_active_m1
    lda m1vpos,x
    bpl found_active_m1
    dex
    bpl m1_wrap_ok
    ldx #MAXMISSLE
m1_wrap_ok
    dey
    bpl find_active_m1
    lda #$dd
    sta vposM1
    lda #$00
    beq missleFrameOK
found_active_m1
    sta vposM1
    lda m1hpos,x
    dex
    bpl m1_next_ok
    ldx #MAXMISSLE
m1_next_ok
    stx missleFrame

missleFrameOK
    sta WSYNC                          ; fresh scanline before calcPosP1
    jsr calcPosP1
    sta HMM1
    sta WSYNC

resetLoopM1
    dey
    bpl resetLoopM1
    sta RESM1
    sta WSYNC
    sta HMOVE
    sta WSYNC
    ldx vline
    lda #$0
    sta HMP1
    sta HMM1
    sta GRP1
    jmp loop_003

; Trigger channel 0 SFX with priority check (preserves Y)
; A = sfx0Type, X = duration in frames
trigger_sfx0
    cmp sfx0Type
    bcc tsfx_check_zero
    bcs tsfx_set
tsfx_check_zero
    pha
    lda sfx0Timer
    bne tsfx_skip
    pla
tsfx_set
    sta sfx0Type
    stx sfx0Timer
    rts
tsfx_skip
    pla
    rts

; Main 2-line display kernel (aligned on one 256-byte page to prevent
; branch page-cross penalties):
; 1A (loop_003/loop_004): enable M1, draw base PF2 & P1 GRP1, check P0 start
; 2A (rl4/rl1): set NUSIZ0, position P0 on right/left, update vline & M1
; 1B/2B (drawingSprite/nxt/nxt2/nxt3): draw P0 & color, preload next sprite

loop_003 ALIGN 256
    STY WSYNC                          ;line 1 of draw loop
    sta ENAM1                          ;3
loop_004
    cpx #$14                           ;2 vline should be in X
    bpl noBase                         ;2/3 don't draw base if > than line $14
    lda base,x                         ;4 get base data
    sta PF2                            ;3 put in PF2
noBase
    ldy countP1                        ;3 see if it's time to draw Player 1
    bmi noP1                           ;2/3 if scanline < p1, skip this section
    cpy #$8                            ;2 if scanline in p1, draw it
    bpl noP1                           ;2/3 otherwise skip draw routine
    lda (P1_shapeLowByte),y            ;5 get p1 shape data for scanline
    sta GRP1                           ;3 put in Graphics register

noP1
    dec countP1                        ;5 update countP1
    ldx currentSprite                  ;3 current sprite number in x reg
    ldy countP0                        ;3 #of lines left to draw p0 in y reg
    bne drawingSprite                  ;2/3 if not 0 then a sprite is already being drawn
    lda vline                          ;3 current scanline in a reg
    cmp vpos,x                         ;4 equal to current sprite's vpos?
    bne nosprite                       ;2/3 no, don't start a new sprite
    lda nxtheight                      ;3 yes, get height of new sprite
    sta countP0                        ;3 put in sprite vline counter
    ldx nxtsize                        ;3 size value for sprite in x reg
    lda nxtmot                         ;3 motion value for sprite in a reg
    sta HMP0                           ;3 set motion reg for player 0
    and #$f                            ;2 clear 4 high bits to get rough motion value
    sta WSYNC                          ;3 line 2 start
    sty GRP0                           ;3 y must be 0 to get to this point, so use it!
    stx NUSIZ0                         ;3 set size reg for player 0
    tay                                ;2 move rough motion value to y reg
    cpy #$5                            ;2 y >= 5? Salvage delay cycles on right side (rl4)
    bpl rl4                            ;2/3 yes, go to rl4
    jmp rl1                            ;3

rl4                                    ; 27 cycles between here and reset loop
    dec vline                          ;5 update scanline count
    beq pagend                         ;2/3 if done drawing page then goto pagend
    sec                                ;2 set carry
    sbc #$5                            ;2 subtract 5 from p0 rough position
    tay                                ;2 new p0 rough position in y reg
    ldx.w vline                        ;4 word access to use 4 cycles!
    cpx vposM1                         ;3 at missle vline?
    beq rl3a                           ;2/3 yes, enable the missle
    lda #$0                            ;2 no, disable the missle
    jmp rl2                            ;3 skip past missle enable

rl3a
    lda #$2                            ;2 load 2 in a reg
    nop                                ;2 evens out branch timing
rl2
    dey                                ;2 decrease rough position value in y reg
    bpl rl2                            ;2/3 loop until y is negative
    stx RESP0                          ;3 reset player 0
    stx WSYNC                          ;3 wait for beginning of next scan line
    stx HMOVE                          ;3 move player 0
    sta ENAM1                          ;3 load missle enable reg with a reg
    jmp loop_004                       ;3 go back to first scanline of line pair

nosprite
    jmp nosprite2                      ;3

drawingSprite                          ; line 1 of an active P0 sprite
    dey                                ;2 decrease scanlines left to draw for this sprite
    bne nxt2                           ;2/3 if not last line, go to nxt2
    ldx spritePointer                  ;3 index of list of sprites to draw
    inx                                ;2 advance to next sprite
    cpx #MAXSPRITE+1                   ;2 Did we go too far?
    bne nxt                            ;2/3
    ldx #$0                            ;2 wrap back to index 0
nxt
    stx spritePointer                  ;3 save pointer to sprite list
    sty countP0                        ;3 y = 0, shuts off sprite draw routine
    lda (P0_shapeLowByte),y            ;5 get bit pattern for last line of P0
    sta WSYNC                          ;line 2 wait for next scanline
    sta GRP0                           ;3 put bit pattern in player 0
    lda (colorlo),y                    ;5 get color for last line of player 0
    sta COLUP0                         ;3 put color value in player 0 color reg

; Pre-load values for the next sprite
    ldy nxtsprt,x                      ;4 get sprite number of next sprite
    sty currentSprite                  ;3 save in currentSprite
    lda sizes,y                        ;4 get size of next sprite
    sta nxtsize                        ;3 save in nxtsize
    lda sprtmot,y                      ;4 get motion value of sprite
    sta nxtmot                         ;3 save in nxtmot
    ldx shapes,y                       ;4 put shape number in x reg
    ldy shapeList,x                    ;4 get lobyte of shape address
    sty P0_shapeLowByte                ;3 save in ZP draw pointer
    sty colorlo                        ;3 save in ZP color pointer
    ldy shapeheight,x                  ;4 get number of lines for this sprite
    sty nxtheight                      ;3 save in nxtheight
nxt3
    dec vline                          ;5 update scanline count
    beq pagend                         ;2/3 if done with screen go to pagend
    lda #$2                            ;2 preload missle enable value
    ldx vline                          ;3 put scanline count in x reg
    cpx vposM1                         ;3 compare scanline to missle vpos
    beq msl1                           ;2/3 if = skip clearing missle enable
    lda #$0                            ;2 clear missle enable value
msl1
    stx WSYNC                          ;3 beginning of line 1 of kernel pair
    sta ENAM1                          ;3 enable/disable missle
    jmp loop_004                       ;3 jump back to beginning of kernel pair

pagend
    jmp overscan

nxt2
    lda sprhmot,x                      ;4 get horizontal motion/direction
    ror                                ;2
    ror                                ;2
    tax                                ;2
    lda (P0_shapeLowByte),y            ;5 get bit pattern for next line
    stx WSYNC                          ;line 2 wait for next scanline
    sta GRP0                           ;3 put bit pattern in player 0
    txa                                ;2 rotate bit 7 into bit 3 for REFP0
    ror                                ;2
    ror                                ;2
    sta REFP0                          ;3 set reflection inside HBLANK before pixels clock out
    lda (colorlo),y                    ;5 get color for next line of player 0
    cpy #$06                           ;2 top line?
    bne nxt2_col_ok                    ;2/3
    ldx colorlo                        ;3 helicopter (colorlo == #<color0 == 0)?
    bne nxt2_col_ok                    ;2/3
    lda frameCounter                   ;3
    and #$02                           ;2 0 or 2
    asl                                ;2 0 or 4
    asl                                ;2 0 or 8
    eor #$0b                           ;2 $0b (light) or $03 (dark)
nxt2_col_ok
    sta COLUP0                         ;3 put color value in player 0 color reg
    sty countP0                        ;3 update scanlines left
    jmp nxt3                           ;3

rl1
    dey
    bpl rl1
    sta RESP0
    dec vline
    beq pagend
    lda #$2
    ldx vline                          ;3
    cpx vposM1                         ;3
    beq rl1b                           ;2/3
    lda #$0
rl1b
    stx WSYNC
    stx HMOVE
    sta ENAM1
    jmp loop_004

nosprite2
    tay                                ;2
    tax                                ;2
    lda #$0                            ;2
    sta WSYNC                          ;line 2
    sta GRP0                           ;3
    dec vline                          ;5
    lda vline                          ;3
    cmp #$0                            ;2
    beq pagend                         ;2/3
    lda #$2                            ;2
    ldx vline                          ;3
    cpx vposM1                         ;3
    beq msl2                           ;2/3
    lda #$0                            ;2
msl2
    jmp loop_003                       ;3

calcpos
    ldx #MAXSPRITE
calcloop
    lda hpos,x
    TAY                                ;2
    INY                                ;2
    TYA                                ;2
    AND #$0F                           ;2
    STA tempvar                        ;3
    TYA                                ;2
    LSR                                ;2
    LSR                                ;2
    LSR                                ;2
    LSR                                ;2
    TAY                                ;2
    CLC                                ;2
    ADC tempvar                        ;3
    CMP #$0F                           ;2
    BCC nextpos                        ;2
    SBC #$0F                           ;2
    INY                                ;2
nextpos
    EOR #$07                           ;2
    ASL                                ;2
    ASL                                ;2
    ASL                                ;2
    ASL                                ;2
    sty tempvar
    ora tempvar
    sta sprtmot,x
    dex
    bpl calcloop
    RTS                                ;6

calcPosP1
    TAY                                ;2
    INY                                ;2
    TYA                                ;2
    AND #$0F                           ;2
    STA tempvar                        ;3
    TYA                                ;2
    LSR                                ;2
    LSR                                ;2
    LSR                                ;2
    LSR                                ;2
    TAY                                ;2
    CLC                                ;2
    ADC tempvar                        ;3
    CMP #$0F                           ;2
    BCC nextpos1                       ;2
    SBC #$0F                           ;2
    INY                                ;2
nextpos1
    EOR #$07                           ;2
    ASL                                ;2
    ASL                                ;2
    ASL                                ;2
    ASL                                ;2
    iny
    iny
    iny
    rts

; Insertion sort on persistent sprtlst (descending vpos; inactive < 0 at end)
sortSprites
    ldx #$01                           ; i = 1..MAXSPRITE
ss_outer
    ldy sprtlst,x                      ; key_spr = sprtlst[i]
    lda vpos,y                         ; key_vpos = vpos[key_spr]
    bmi ss_next                        ; inactive sprites stay at end
    sta tempvar                        ; save key_vpos
    sty nxtsize                        ; save key_spr
    stx tempvar2                       ; save outer index i
ss_inner
    dex                                ; j = i - 1 .. 0
    bmi ss_insert                      ; reached front -> insert at 0
    ldy sprtlst,x                      ; elem = sprtlst[j]
    lda vpos,y                         ; elem_vpos = vpos[elem]
    bmi ss_shift                       ; inactive elem -> shift right
    cmp tempvar                        ; elem_vpos >= key_vpos?
    bcs ss_insert                      ; yes -> insertion point found
ss_shift
    sty sprtlst+1,x                    ; sprtlst[j+1] = elem
    jmp ss_inner
ss_insert
    lda nxtsize                        ; restore key_spr
    sta sprtlst+1,x                    ; sprtlst[j+1] = key_spr
    ldx tempvar2                       ; restore outer index i
ss_next
    inx
    cpx #MAXSPRITE+1
    bne ss_outer
    rts

zrtsprt
    ldx #$0
    ldy #$0
zrtloop
    stx tempvar                        ; save sorted index
    lda sprtlst,x
    tax                                ; X = sprite ID
    lda vpos,x
    bmi zrt_inact                      ; skip inactive sprites
    lda flglst,x
    and #$40
    bne zrt1
    txa
    sta nxtsprt,y
    lda flglst,x
    ora #$80
    sta flglst,x
    iny
zrt1
    lda flglst,x
    and #$8f
    sta flglst,x
    jmp zrt_next
zrt_inact
    lda #$00                           ; clear stale flags on inactive sprite
    sta flglst,x
zrt_next
    ldx tempvar
    inx
    cpx #MAXSPRITE+1
    bne zrtloop
    cpy #MAXSPRITE+1
    beq zrt2
    tya
    bne zrt_pad
    lda sprtlst                        ; 0 drawn -> pad with inactive sprtlst[0]
    jmp zrt3
zrt_pad
    lda nxtsprt                        ; pad unused slots with topmost drawn sprite
zrt3
    sta nxtsprt,y
    iny
    cpy #MAXSPRITE+1
    bne zrt3
zrt2
    sty tempvar
    rts

pri0
    lda #SCREEN_HEIGHT+$10
    sta tempvar
    ldx #$0                            ; initialize sorted list pointer
pri1
    ldy sprtlst,x                      ; Get sprite #
    lda vpos,y                         ; Get sprite y's vpos
    bmi pri_done                       ; inactive (sorted at end) -> done
    cmp tempvar                        ; Compare to current line
    bpl pri2                           ; If there is a conflict go to pri2
    stx tempvar2
    ldx shapes,y
    sec                                ; Subtract height of sprite
    sbc shapeheight,x
    sta tempvar                        ; Save as next possible vpos
    ldx tempvar2
    inx
    cpx #MAXSPRITE+1
    bne pri1
pri_done
    rts
pri2
    stx tempvar2                       ; save list pointer in tempvar2
    ldx shapes,y
    sec                                ; Subtract height of sprite
    sbc shapeheight,x
    cmp tempvar
    bpl pri2a
    sta tempvar                        ; Save as next possible vpos
pri2a
    lda flglst,y                       ; mark conflict on sprite ID y
    ora #$20                           ; Set "conflict" flag
    sta flglst,y
    ldx tempvar2                       ; restore list pointer
    inx
    cpx #MAXSPRITE+1
    bne pri1
    rts

res0
    lda #$0
    sta tempvar                        ; 1 + sprite ID of first conflict (0 = none)
    sta tempvar2                       ; previous sprite chosen indicator
    ldx #MAXSPRITE
res1
; for each sprite in sorted order, see if conflict flag is set
    ldy sprtlst,x                      ; Y = sprite ID
    lda vpos,y
    bmi res5                           ; skip inactive sprites
    lda flglst,y                       ; get sprite flags
    and #$20                           ; check bit 5
    bne res2                           ; if conflict go to res2
; No conflict, or beginning of a conflict group:
; ensure a sprite was chosen from the LAST conflict group.
    ldy tempvar2                       ; was the last sprite drawn last frame?
    cpy #$1
    bne res1a                          ; nope, don't set this one to be drawn
    ldy sprtlst,x                      ; yes, so this sprite gets a turn!
    lda flglst,y
    and #$bf                           ; clear the don't draw flag
    sta flglst,y
    jmp res6
res1a
; If last sprite had a conflict (tempvar != 0), end of conflict group.
; Pick first sprite in group if none chosen yet.
    ldy tempvar                        ; was there a conflict before?
    beq res5                           ; nope get outta here
    ldy sprtlst,x                      ; get sprite ID
    lda flglst,y
    ora #$40
    sta flglst,y                       ; set the "don't draw" flag
    ldy tempvar2                       ; we're at the last conflicting sprite
    bmi res6                           ; if a sprite has been chosen, get out
    ldy tempvar                        ; get 1 + first sprite w/conflict
    lda flglst-1,y
    and #$bf                           ; clear the "don't draw" flag
    sta flglst-1,y
    jmp res6
res2
    lda flglst,y                       ; get sprite flags
    ora #$40
    sta flglst,y                       ; set "don't draw" flag
    lda tempvar                        ; check to see if first conflict
    bne res3                           ; nope, go to res3
    tya
    clc
    adc #$01
    sta tempvar                        ; save 1 + first conflicting sprite ID
res3
    lda flglst,y
    and #$80                           ; was it drawn?
    beq res4                           ; nope, go to res4
    lda #$1
    sta tempvar2                       ; found 1 drawn, next non-drawn is o.k.
    bne res5
res4
    lda tempvar2                       ; see if sprite drawn last frame for this group was found
    cmp #$1
    bne res5                           ; no, not found, so don't draw this one
; Previous sprite in group was drawn last frame -> draw this one this frame!
    lda flglst,y                       ; get sprite flags
    and #$bf                           ; clear "don't draw" flag
    sta flglst,y
    lda #$81                           ; Indicate a sprite has been chosen
    sta tempvar2                       ; for this group with a negative number.
    bne res5                           ; continue with loop
res6
    lda #$0
    sta tempvar
    sta tempvar2
res5
    dex
    bpl res1
    ldx #MAXSPRITE
res7
    lda flglst,x
    and #$4f
    sta flglst,x
    dex
    bpl res7
invalidSprite
    rts

mvsprt
    lda vpos,x
    bmi invalidSprite
    lda sprhmot,x
    bmi neghmov
    tay
    lda mvbit,y
    and tempvar2
    beq nohmov
    lda hpos,x
    clc
    ror
    cmp #$50
    bmi nothrlimit
    cpx #MAXSPRITE+1
    bmi not_a_missle
is_a_missle
    ldy #$dd
    sty vpos,x
    rts
not_a_missle
    tya
    eor #$80
    sta sprhmot,x
nothrlimit
    inc hpos,x
    jmp nohmov
neghmov
    and #$7f
    tay
    lda mvbit,y
    and tempvar2
    beq nohmov
    lda hpos,x
    clc
    ror
    bne nothllimit
    cpx #MAXSPRITE+1
    bpl is_a_missle
    tya
    and #$7f
    sta sprhmot,x
nothllimit
    dec hpos,x
nohmov
    lda sprvmot,x
    bmi negvmov
    tay
    lda mvbit,y
    and tempvar2
    beq novmov
    lda vpos,x
    clc
    ror
    cmp #$26
    bmi notvrlimit
    cpx #MAXSPRITE+1
    bmi vnot_a_missle
vis_a_missle
    ldy #$f0
    sty vpos,x
    rts
vnot_a_missle
    tya
    eor #$80
    sta sprvmot,x
notvrlimit
    inc vpos,x
    jmp novmov
negvmov
    and #$7f
    tay
    lda mvbit,y
    and tempvar2
    beq novmov
    lda vpos,x
    clc
    ror
    bne notvllimit
    cpx #MAXSPRITE+1
    bpl vis_a_missle
    tya
    and #$7f
    sta sprvmot,x
notvllimit
    dec vpos,x
novmov
    rts

; Start of foxhole drawing (29 scanlines -> Active Lines 164..192)
overscan
    sta WSYNC
    lda #$24                           ;2 ground orange/brown background
    STA COLUBK                         ;3
    lda #$0                            ;2
    sta GRP0                           ;3
    sta GRP1                           ;3
    sta PF2                            ;3
    sta ENAM1                          ;3
    lda #$c0                           ;2 foxhole wall patterns
    sta PF0                            ;3
    lda #$33                           ;2
    sta PF1                            ;3

    sta WSYNC
    lda foxholes                       ;3 position right-side foxhole troops (P1)
    and #$7                            ;3
    tax                                ;2
    lda fhsiz,x                        ;4
    sta NUSIZ1                         ;3
    lda fh2pos,x                       ;4
    sta HMP1                           ;3
    and #$f                            ;3
    tay                                ;2
    lda #$0                            ;2
    sta REFP0                          ;3
fh2loop
    dey                                ;2
    bpl fh2loop                        ;2/3
    nop                                ;2
    nop                                ;2
    nop                                ;2
    lda.w foxholes                     ;4 position left-side foxhole troops (P0)
    lsr                                ;2
    lsr                                ;2
    lsr                                ;2
    and #$7                            ;3
    tax                                ;2
    sta RESP1                          ;3

    sta WSYNC
    lda #$8                            ;2
    sta.w REFP1                        ;4
    lda fh1pos,x                       ;4
    sta HMP0                           ;3
    and #$f                            ;2
    tay                                ;2
fh1loop
    dey                                ;2
    bpl fh1loop                        ;3
    sta RESP0                          ;3
    lda fhsiz,x                        ;4
    sta NUSIZ0                         ;3

    sta WSYNC
    sta HMOVE                          ;3
    ldy #$6                            ;2
    jmp skipSync                       ;3

fhLine5 ALIGN 256
    cpy #$5                            ;2
    bne fhLine4                        ;2/3
; set up score digit 3
    lda score2                         ;3
    lsr                                ;2
    lsr                                ;2
    lsr                                ;2
    lsr                                ;2
    tax                                ;2
    lda digit,x                        ;4
    sta $f4                            ;3
; set up score digit 2
    lda score1                         ;3
    and #$0f                           ;3
    tax                                ;2
    lda digit,x                        ;4
    sta $f2                            ;3
; set up score digit 5
    lda score3                         ;3
    lsr                                ;2
    lsr                                ;2
    lsr                                ;2
    lsr                                ;2
    tax                                ;2
    lda digit,x                        ;4
    sta $f8                            ;3
    jmp fhLine0                        ;3

fhLine4
    cpy #$4                            ;2
    bne fhLine3                        ;2/3
; set up score digit 1
    lda score1                         ;3
    lsr                                ;2
    lsr                                ;2
    lsr                                ;2
    lsr                                ;2
    tax                                ;2
    lda digit,x                        ;4
    sta $f0                            ;3
; set up score digit 6
    lda score3                         ;3
    and #$0f                           ;3
    tax                                ;2
    lda digit,x                        ;4
    sta $fa                            ;3
    jmp fhLine0                        ;3

fhLine3
    cpy #$3
    bne fhLine0
; set up score digit 4
    lda score2                         ;3
    and #$0f                           ;3
    tax                                ;2
    lda digit,x                        ;4
    sta $f6                            ;3

fhLine0
    sta WSYNC
skipSync
    ldx shape4,y                       ;4
    lda foxholes                       ;3
    and #$38                           ;2
    beq nomanf1                        ;2/3
    stx GRP0                           ;3
nomanf1
    lda color3,y                       ;4
    sta COLUP0                         ;3
    sta COLUP1                         ;3
    lda foxholes                       ;3
    and #$7                            ;2
    beq nomanf2                        ;2/3
    txa                                ;2
nomanf2
    sta GRP1                           ;3
    cpy #$0                            ;2
    bne nomanf3                        ;2/3
    lda #>d0                           ;2
    sta $f1                            ;3
    sta $f3                            ;3
    sta $f5                            ;3
    sta $f7                            ;3
    sta $f9                            ;3
    sta $fb                            ;3
    lda #$7                            ;2
    sta tempvar                        ;3
    lda #$0                            ;2
nomanf3
    sta WSYNC                          ; double up the man
    sta GRP1                           ;3
    dey                                ;2
    bmi testit                         ;2/3
    jmp fhLine5                        ;3
testit
    sta HMCLR                          ;3
    lda #$0                            ;2
    sta GRP0                           ;3
    sta GRP1                           ;3
    sta PF0                            ;3
    sta PF1                            ;3
    sta PF2                            ;3

; Draw the 6-digit score (48-pixel sprite routine)
drawScore
    sta COLUP1                         ;3 black digits on $24 ground
    sta COLUP0                         ;3
    sta REFP0                          ;3 no reflection
; must be ~37 cycles into scanline
    sta RESP0                          ;3 reset player 0
    sta RESP1                          ;3 reset player 1
    sta REFP1                          ;3
    lda #$03                           ;2 set both players to 3 copies
    sta NUSIZ0                         ;3 1x magnification
    sta NUSIZ1                         ;3
    lda #$01                           ;2 set vertical delay on for both players
    sta VDELP0                         ;3
    sta VDELP1                         ;3
    lda #$f0                           ;2 shift player 0 right 1 pixel
    sta HMP0                           ;3
    sta WSYNC
    sta HMOVE                          ; move player 0
drloop2
    ldy tempvar
    lda ($F0),y                        ; get player0 copy1 data
    sta GRP0
    sta WSYNC
    lda ($F2),y                        ; get player1 copy1 data
    sta GRP1
    lda ($F4),y                        ; get player0 copy2 data
    sta GRP0
    lda ($F6),y                        ; get player1 copy2 data
    sta tempvar2
    lda ($F8),y                        ; get player0 copy3 data
    tax
    lda ($FA),y                        ; get player1 copy3 data
    tay
    lda tempvar2
    sta GRP1
    stx GRP0
    sty GRP1
    sta GRP0
    dec tempvar
    bpl drloop2                        ; loop until done
    lda #$00                           ; clear player graphics & VDEL latches
    sta GRP1
    sta GRP0
    sta GRP1
    sta NUSIZ0
    sta NUSIZ1
    sta VDELP0
    sta VDELP1

drawScoreEnd
    ldx p1pos
    cpx #$6
    bmi noref
    lda #$8
noref
    sta REFP1
    sta WSYNC                          ; Line 190
    lda #$9c                           ; default solid blue (3 shots)
    ldx shotPenaltyTimer
    beq dse_col_ok
    lda frameCounter
    and #$08
    beq dse_blink_color
    lda #$00                           ; blink off phase
    beq dse_col_ok
dse_blink_color
    lda maxShots
    cmp #$01
    beq dse_red
    lda #$9c                           ; 2 shots: blink blue
    bne dse_col_ok
dse_red
    lda #$44                           ; 1 shot: blink red
dse_col_ok
    sta COLUP1
    sta WSYNC                          ; Line 191
    sta WSYNC                          ; Line 192 -> Overscan Line 1 starts after this
    lda #$02
    sta VBLANK                         ; blank video cleanly during overscan
    lda #35                            ; 35 -> exits during Overscan Line 29
    sta TIM64T

    lda gameState
    cmp #STATE_TITLE
    bne not_ovs_title
    jmp ovs_title
not_ovs_title
    cmp #STATE_DYING
    bne not_ovs_dying
    jmp ovs_dying
not_ovs_dying
    cmp #STATE_GAMEOVER
    bne not_ovs_gameover
    jmp ovs_gameover
not_ovs_gameover
    cmp #STATE_LEVEL
    bne not_ovs_level
    jmp ovs_level
not_ovs_level
    cmp #STATE_BONUS
    bne not_ovs_bonus
    jmp ovs_bonus
not_ovs_bonus

; STATE_PLAY overscan logic
    lda shotPenaltyTimer
    beq no_pen_dec
    lda frameCounter
    and #$01
    bne no_pen_dec
    dec shotPenaltyTimer
    bne no_pen_dec
    lda #$03                           ; 5 seconds elapsed -> restore full 3 shots
    sta maxShots
no_pen_dec
    jsr changed_bits
    ldx #MAXSPRITE + MAXMISSLE + 1
mvlp
    jsr mvsprt
    dex
    bpl mvlp

    lda frameCounter
    and #$3
    cmp #$1
    bne evenframe
    jmp oddframe
evenframe
    cmp #$2
    beq frame2_coll                    ; run 30Hz collision on frames 0 & 2
    bcc do_coll_exp
    jmp ovs
do_coll_exp
    jsr call_coll_b1
    jsr explosion
ovs_done
    jmp ovs

frame2_coll
    jsr call_coll_b1
    jmp ovs

ovs_title
    lda frameCounter
    and #$01
    bne ovs_title_nomv
    inc hpos                           ; scroll title helicopter across $18..$7f
    lda hpos
    cmp #$80
    bcc ovs_title_nomv
    lda #$18
    sta hpos
ovs_title_nomv
    lda gameOverTimer
    beq ovs_check_fire
    dec gameOverTimer
    jmp ovs
ovs_check_fire
    lda INPT4
    bpl ocf_start
    jmp ovs
ocf_start
    jsr startNewGame
    jmp ovs

ovs_dying
    jsr changed_bits
    ldx #MAXSPRITE + MAXMISSLE + 1
dying_mvlp
    jsr mvsprt
    dex
    bpl dying_mvlp
    lda frameCounter
    and #$03
    bne dying_no_exp
    jsr explosion
dying_no_exp
    dec gameOverTimer
    beq dying_finish
    jmp ovs
dying_finish
; Clear any high sprites above GameOver banner cutoff before switching state
    ldx #MAXSPRITE
dying_clr_hi
    lda vpos,x
    bmi dying_clr_next
    cmp #$38
    bcc dying_clr_next
    lda #$dd
    sta vpos,x
    lda #GET_NEW_OBJECT
    sta spriteAction,x
dying_clr_next
    dex
    bpl dying_clr_hi
    lda #STATE_GAMEOVER
    sta gameState
    lda #$20
    sta gameOverTimer
    jmp ovs

ovs_gameover
    lda gameOverTimer
    beq ovs_check_fire
    dec gameOverTimer
    jmp ovs

ovs_level
    jsr explosion
    dec gameOverTimer
    bne ovs
    lda #STATE_PLAY
    sta gameState
    jmp ovs

ovs_bonus
    jsr explosion
    dec gameOverTimer
    bne ovs
ovs_b_next
    ldx waveKills
    cpx #$06
    bcs ovs_b_done
    inc waveKills
    lda bonus_bits,x
    and foxholes
    bne ovs_b_next                     ; occupied -> skip immediately
    lda #$00
    ldx #$01                           ; 100 pt bonus for this empty slot
    jsr incscore
    lda #SFX_BONUS
    ldx #$0a
    jsr trigger_sfx0
    lda #30
    sta gameOverTimer
    jmp ovs
ovs_b_done
    lda #$00
    sta waveKills
    lda #STATE_LEVEL
    sta gameState
    lda #90
    sta gameOverTimer
    lda #SFX_WAVE
    ldx #$30
    jsr trigger_sfx0

ovs
    jsr call_sfx_b1                    ; update 2-channel TIA audio every frame
ovs_wait
    lda INTIM
    bne ovs_wait
    lda #$82
    sta COLUBK
    jmp frameStart                     ; frameStart's sta WSYNC lands inside Overscan Line 30

decscore
    sta tempvar
    sed
    lda score3
    sec
    sbc tempvar
    sta score3
    bcs ds_exit
    lda score2
    sec
    sbc #$1
    sta score2
    bcs ds_exit
    lda score1
    sec
    sbc #$1
    sta score1
    bcs ds_exit
    lda #$0
    sta score1
    sta score2
    sta score3
ds_exit
    cld
    rts

firebutton
    lda INPT4                          ;3
    ora foxholes
    bpl fire_pushed                    ;2/3
    ldx #$0                            ;2
    stx fire_timer                     ;2
    beq fire_not_pushed                ;2/3
fire_pushed
    dec fire_timer                     ;5
    bpl fire_delay                     ;2/3
    ldx #FIRE_DELAY_TIME               ;2
    stx fire_timer                     ;2
    ldy #$00                           ; Y = active missiles on screen
    lda #$ff
    sta tempvar                        ; tempvar = first free missile slot found
    ldx #MAXMISSLE
find_missle
    lda m1vpos,x
    bmi fm_slot_free
    iny
    bpl fm_next_slot
fm_slot_free
    stx tempvar
fm_next_slot
    dex
    bpl find_missle
    cpy maxShots                       ; active >= maxShots?
    bcs fire_delay                     ; yes -> wait until a shot clears
    ldx tempvar
    bmi fire_delay
found_missle
    ldy p1pos
    lda m1vposlist,y
    sta m1vpos,x
    lda m1hposlist,y
    sta m1hpos,x
    lda m1hmotlist,y
    sta m1hmot,x
    lda m1vmotlist,y
    sta m1vmot,x
    lda #$25                           ; 25 points per shot (BCD)
    jsr decscore
    lda #SFX_FIRE
    ldx #$0a
    jsr trigger_sfx0
fire_delay
    cld
fire_not_pushed
    rts

explosion
    ldx explosion_timer
    bmi no_explosion
    dex
    stx explosion_timer
    bpl next_explosion
    lda #$dd
    sta vpos+MAXSPRITE
    lda #$0
    sta sizes+MAXSPRITE
    rts
next_explosion
    lda explosion_anim,x
    sta shapes+MAXSPRITE
no_explosion
    rts
explosion_anim
    .byte EXPL0_GR,EXPL0_GR,EXPL1_GR,EXPL1_GR
    .byte EXPL2_GR,EXPL2_GR,EXPL3_GR,EXPL3_GR
joy_delay_tbl .byte JOY_DELAY_TIME+4,JOY_DELAY_TIME+2,JOY_DELAY_TIME

changed_bits
    ldx frameCounter
    dex
    txa
    eor frameCounter
    sta tempvar2
    rts

; Initializes wave sprites without wiping active player missiles
spawn_wave
    ldx #MAXSPRITE
il0                                    ; initialize sorted list & flicker flags
    txa
    sta sprtlst,x
    lda #$00
    sta flglst,x
    dex
    bpl il0
    ldx #MAXSPRITE
sw_clr
    lda #$dd
    sta vpos,x
    lda #$00
    sta spriteAction,x
    dex
    bpl sw_clr
    ldx #$01
isprtlp                                ; sets up helicopters
    lda isprvpos,x
    sta vpos,x
    lda isprhpos,x
    sta hpos,x
    lda isprvmot,x
    sta sprvmot,x
    lda waveNumber
    cmp #$02
    bcc sw_slow_heli
    lda isprhmot_fast,x
    bne sw_set_hmot
sw_slow_heli
    lda isprhmot,x
sw_set_hmot
    sta sprhmot,x
    lda istatus,x
    sta spriteAction,x
    lda ishapes,x
    sta shapes,x
    lda isizes,x
    sta sizes,x
    lda #$00
    sta spriteVar,x
    dex
    bpl isprtlp
    lda #$00
    sta planeCount
    rts

init
    ldx #MAXSPRITE + #MAXMISSLE + 1
    lda #$dd
il1                                    ; sets all sprites & missiles to not be drawn
    sta vpos,x
    dex
    bpl il1
    jmp spawn_wave

drawBonusScreen
    ldx waveKills
    bne dbs_show
    ldx #162
    jmp lb_pad2
dbs_show
    ldx #143
dbs_pad
    sta WSYNC
    dex
    bne dbs_pad
    sta WSYNC                          ; fresh scanline for calcPosP1
    ldx waveKills
    dex
    lda bonus_fh_x,x
    jsr calcPosP1
    sta HMP0
    sta WSYNC
dbs_pos
    dey
    bpl dbs_pos
    sta RESP0
    sta WSYNC
    sta HMOVE
    lda #$00
    sta NUSIZ0
    cpx #$03                           ; right-side slots (3..5) reflect like P1 in overscan
    bcc dbs_noref
    lda #$08
dbs_noref
    sta REFP0
    ldy #$06
dbs_draw
    lda shape4,y
    sta GRP0
    lda color3,y
    sta COLUP0
    sta WSYNC
    sta WSYNC
    dey
    bpl dbs_draw
    lda #$00
    sta GRP0
    sta WSYNC
    sta WSYNC
    jmp overscan
bonus_fh_x .byte $0b,$1b,$2b,$73,$83,$93
bonus_bits .byte $20,$10,$08,$04,$02,$01

; Keep p1shlo, ship0..ship7, d0..d9, digit, and incscore on one 256-byte page (191 bytes)
p1shlo ALIGN 256
    .byte #<ship1,#<ship2,#<ship3,#<ship4,#<ship5,#<ship6,#<ship7
    .byte #<ship6,#<ship5,#<ship4,#<ship3,#<ship2,#<ship1,#<ship0
ship1 .byte $00,$ff,$ff
ship0 .byte $00,$00,$00,$00,$00,$00,$00,$00
ship2 .byte $00,$07,$1f,$f8,$e0,$00,$00,$00,$00
ship3 .byte $00,$03,$0f,$0c,$30,$f0,$c0,$00,$00
ship4 .byte $00,$03,$07,$0e,$1c,$38,$70,$20,$00
ship5 .byte $00,$03,$03,$06,$06,$18,$18,$30,$30
ship6 .byte $00,$03,$03,$03,$06,$06,$0c,$0c,$0c
ship7 .byte $00,$18,$18,$18,$18,$18,$18,$18,$18
d0 .byte $38,$44,$44,$44,$44,$44,$44,$38
d1 .byte $10,$10,$10,$10,$10,$10,$30,$10
d2 .byte $7c,$40,$40,$30,$08,$04,$44,$38
d3 .byte $38,$44,$44,$04,$18,$04,$44,$38
d4 .byte $04,$04,$7e,$44,$24,$14,$0c,$04
d5 .byte $38,$44,$44,$04,$78,$40,$40,$7c
d6 .byte $38,$44,$44,$78,$40,$40,$44,$38
d7 .byte $20,$20,$10,$10,$08,$08,$04,$78
d8 .byte $38,$44,$44,$44,$38,$44,$44,$38
d9 .byte $38,$44,$04,$3c,$44,$44,$44,$38
digit .byte #<d0,#<d1,#<d2,#<d3,#<d4,#<d5,#<d6,#<d7,#<d8,#<d9
ch_L .byte $fe,$c0,$c0,$c0,$c0,$c0,$c0,$c0

incscore
; a = lo byte of score increase, x = hi byte of score increase
    sed
    clc
    adc score3
    bcc is_2
    inx
is_2
    sta score3
    txa
    clc
    adc score2
    bcc is_exit
    inc score1
is_exit
    sta score2
    cld
    rts

; Keep shape0..shapend + textFont + bannerStrings on one 256-byte page (249 bytes total)
shape0 ALIGN 256                       ; helicopter
    .byte $1e,$04,$3f,$7f,$9e,$04,$1f
shape1                                 ; plane
    .byte $30,$38,$9c,$ff,$d8,$b0
shape2                                 ; bomb
    .byte $80,$40,$fe,$7f,$fe,$40,$80
shape3                                 ; parachutist w/parachute
shape4
    .byte $42,$24,$18,$7e,$99,$3c,$38
shape4_top                             ; parachute
    .byte $18,$24,$52,$ff,$7e,$3c,$18
shape5                                 ; upside down man
    .byte $18,$3c,$99,$7e,$18,$24,$42
shape6                                 ; helicopter wreck
    .byte $c0,$2c,$fc,$b6,$79,$68,$ce
shape7
shape8
shape19                                ; explosion 1
    .byte $5a,$5a,$81,$81,$00,$00,$81,$81,$81,$81,$00,$00,$81,$81,$51,$5a
shape1a                                ; explosion 2
    .byte $3c,$3c,$42,$42,$42,$42,$42,$42,$42,$42,$3c,$3c,$00,$00
shape1b                                ; explosion 3
    .byte $18,$18,$24,$24,$24,$24,$18,$18,$00,$00,$00,$00
shape1c                                ; explosion 4
    .byte $18,$18,$18,$18,$00,$00,$00,$00,$00,$00
shapend .byte $00

textFont
ch_space .byte $00,$00,$00,$00,$00,$00,$00,$00
ch_dash .byte $00,$00,$00,$7e,$7e,$00,$00,$00
ch_A .byte $c6,$c6,$c6,$fe,$c6,$c6,$6c,$38
ch_E .byte $fe,$c0,$c0,$c0,$f8,$c0,$c0,$fe
ch_F .byte $c0,$c0,$c0,$c0,$f8,$c0,$c0,$fe
ch_G .byte $7c,$c6,$c6,$ce,$c0,$c0,$c6,$7c
ch_I .byte $7c,$10,$10,$10,$10,$10,$10,$7c
ch_M .byte $c6,$c6,$c6,$c6,$d6,$fe,$ee,$c6
ch_O .byte $7c,$c6,$c6,$c6,$c6,$c6,$c6,$7c
ch_P .byte $c0,$c0,$c0,$c0,$fc,$c6,$c6,$fc
ch_R .byte $c6,$c6,$cc,$d8,$fc,$c6,$c6,$fc
ch_S .byte $7c,$c6,$06,$06,$7c,$c0,$c6,$7c
ch_T .byte $10,$10,$10,$10,$10,$10,$10,$fe
ch_V .byte $38,$6c,$c6,$c6,$c6,$c6,$c6,$c6

bannerStrings
str_para .byte #<ch_P,#<ch_A,#<ch_R,#<ch_A,#<ch_dash,#<ch_space ; X=0
str_trpr .byte #<ch_T,#<ch_R,#<ch_O,#<ch_O,#<ch_P,#<ch_R ; X=6
str_press .byte #<ch_P,#<ch_R,#<ch_E,#<ch_S,#<ch_S,#<ch_space ; X=12
str_fire .byte #<ch_space,#<ch_F,#<ch_I,#<ch_R,#<ch_E,#<ch_space ; X=18
str_game .byte #<ch_space,#<ch_G,#<ch_A,#<ch_M,#<ch_E,#<ch_space ; X=24
str_over .byte #<ch_space,#<ch_O,#<ch_V,#<ch_E,#<ch_R,#<ch_space ; X=30

colors ALIGN 256                       ; colors must be on same byte of page as shape
color0 .byte $67,$64,$13,$15,$17,$19,$0b
color1 .byte $34,$35,$36,$3f,$38,$39
color2 .byte $34,$35,$36,$3f,$38,$39,$3a
color3 .byte $8b,$8a,$63,$64,$0e,$0e,$08
color4 .byte $0f,$0f,$0f,$0f,$0f,$0f,$0f
color5 .byte $67,$66,$13,$14,$15,$16,$0e
color6 .byte $67,$f6,$13,$f6,$17,$19,$0b
color19
    .byte $5a,$5a,$81,$81,$21,$43,$81,$81,$81,$81,$53,$62,$81,$81,$51,$5a
    .byte $3c,$3c,$42,$42,$42,$42,$42,$42,$42,$42,$3c,$3c,$4a,$86
    .byte $18,$18,$24,$24,$24,$24,$18,$18,$00,$00,$00,$00
    .byte $18,$18,$18,$18,$00,$00,$00,$00,$00,$00

; Draw a 6-character 48-pixel text row (12 scanlines).
; A = color, X = offset into bannerStrings. Overwrites $f0-$fb.
draw48Row
    sta WSYNC                          ; Line 1: set colors and low-byte pointers
    sta COLUP0
    sta COLUP1
    lda bannerStrings,x
    sta $f0
    lda bannerStrings+1,x
    sta $f2
    lda bannerStrings+2,x
    sta $f4
    lda bannerStrings+3,x
    sta $f6
    lda bannerStrings+4,x
    sta $f8
    lda bannerStrings+5,x
    sta $fa
    lda #>textFont
    sta $f1
    sta $f3
    sta $f5
    sta $f7
    sta $f9
    sta $fb
d48_line2
    sta WSYNC                          ; Line 2: strobe RESP0/1 and finish high-byte pointers
    sta HMCLR
    lda #$03
    sta NUSIZ0
    sta NUSIZ1
    lda #$01
    sta VDELP0
    sta VDELP1
    lda #$00
    sta REFP0
    sta REFP1
    lda #$10                           ; shift P0 1px left (clear Copy 1 before cycle 44)
    sta HMP0
    lda #$07
    sta tempvar
    sta RESP0
    sta RESP1
    lda #$20                           ; shift P1 2px left to stay adjacent to P0
    sta HMP1
    sta WSYNC                          ; Line 3
    sta HMOVE
d48_loop
    ldy tempvar
    lda ($F0),y
    sta GRP0
    sta WSYNC                          ; Lines 4..11
    lda ($F2),y
    sta GRP1
    lda ($F4),y
    sta GRP0
    lda ($F6),y
    sta tempvar2
    lda ($F8),y
    tax
    lda ($FA),y
    tay
    lda tempvar2
    sta GRP1
    stx GRP0
    sty GRP1
    sta GRP0
    dec tempvar
    bpl d48_loop
    lda #$00                           ; clear both GRP and both VDEL old latches
    sta GRP1
    sta GRP0
    sta GRP1
    sta NUSIZ0
    sta NUSIZ1
    sta VDELP0
    sta VDELP1
    sta HMCLR
    sta WSYNC                          ; Line 12
    rts

titleScreen
    lda #$00
    sta GRP0
    sta GRP1
    sta PF0
    sta PF1
    sta PF2
    sta ENAM1
    ldx #7
ts_pad1
    sta WSYNC
    dex
    bne ts_pad1
    ldx #$00                           ; "PARA- "
    lda #$9c
    jsr draw48Row
    ldx #3
ts_pad2
    sta WSYNC
    dex
    bne ts_pad2
    ldx #$06                           ; "TROOPR"
    lda #$1e
    jsr draw48Row
    ldx #10
ts_pad3
    sta WSYNC
    dex
    bne ts_pad3
    sta WSYNC                          ; fresh scanline for calcPosP1
    lda hpos                           ; position animated helicopter
    jsr calcPosP1
    sta HMP0
    sta WSYNC
ts_heli_pos
    dey
    bpl ts_heli_pos
    sta RESP0
    sta WSYNC
    sta HMOVE
    lda #$05
    sta NUSIZ0
    lda #$00
    sta REFP0
    ldy #$06
ts_heli_draw
    lda shape0,y
    sta GRP0
    lda color0,y
    cpy #$06                           ; top rotor blade line
    bne ts_heli_col_ok
    lda frameCounter
    and #$02                           ; alternate every 2 frames
    beq ts_heli_col_norm
    lda #$04                           ; dark gray blade phase
    bne ts_heli_col_ok
ts_heli_col_norm
    lda color0,y
ts_heli_col_ok
    sta COLUP0
    sta WSYNC
    sta WSYNC
    dey
    bpl ts_heli_draw
    sta WSYNC
    lda #$00
    sta GRP0
    sta NUSIZ0
    ldx #10
ts_pad4
    sta WSYNC
    dex
    bne ts_pad4
    lda frameCounter                   ; pulse "PRESS FIRE" between red and white
    and #$10
    beq ts_pulse_hi
    lda #$44
    bne ts_pulse_go
ts_pulse_hi
    lda #$0e
ts_pulse_go
    sta nxtsize                        ; safe during titleScreen (draw48Row uses tempvar2)
    ldx #12                            ; "PRESS "
    jsr draw48Row
    sta WSYNC
    sta WSYNC
    sta WSYNC
    ldx #18                            ; " FIRE "
    lda nxtsize
    jsr draw48Row
    ldx #4
ts_pad5
    sta WSYNC
    dex
    bne ts_pad5
    lda #$4f                           ; center cannon P1
    jsr calcPosP1
    sta HMP1
    sta WSYNC
ts_p1_pos
    dey
    bpl ts_p1_pos
    sta RESP1
    sta WSYNC
    sta HMOVE
    lda #$9c
    sta COLUP1
    lda #$00
    sta REFP1
    sta WSYNC
    sta HMP1
    ldx #$1a                           ; draw centered ship7 cannon above 2-line bunker base
ts_bunker_loop
    sta WSYNC
    cpx #$14                           ; above bunker base ($1a..$14)?
    bcs ts_no_base
    lda base,x
    sta PF2
ts_no_base
    cpx #$13                           ; cannon rows ($1a..$13 -> ship7[7..0])
    bcc ts_no_cannon
    lda ship7-$13,x
    sta GRP1
ts_no_cannon
    sta WSYNC                          ; 2nd scanline to match 2-line kernel height
    dex
    bne ts_bunker_loop
    jmp overscan

gameOverBanner
    ldx #24                            ; "GAME  "
    lda #$44
    jsr draw48Row
    sta WSYNC
    ldx #30                            ; " OVER "
    lda #$44
    jsr draw48Row
    sta WSYNC
    lda frameCounter
    and #$10
    beq go_pulse_hi
    lda #$44
    bne go_pulse_go
go_pulse_hi
    lda #$0e
go_pulse_go
    ldx #18                            ; " FIRE "
    jsr draw48Row
    sta WSYNC
; Line 40: restore P0 kernel state clobbered by draw48Row ($f0-$fb)
    lda #$00
    sta spritePointer
    sta countP0
    lda #>shape0
    sta P0_shapeHiByte
    lda #>colors
    sta colorhi
    ldx nxtsprt
    stx currentSprite
    ldy shapes,x
    lda shapeList,y
    sta P0_shapeLowByte
    sta colorlo
    sta WSYNC
; Line 41: restore P1 kernel state and kernel line count
    lda #$9c
    sta COLUP1
    lda #$56
    sta COLUP0
    lda #$00
    sta REFP0
    ldy p1pos
    lda p1hposlist,y
    sta p1hpos
    lda p1vposlist,y
    sta countP1
    lda p1shlo,y
    sta P1_shapeLowByte
    lda #>ship0
    sta P1_shapeHiByte
    ldx #$00
    cpy #$06
    bmi go_noref
    ldx #$08
go_noref
    stx REFP1
    lda #SCREEN_HEIGHT - 20
    sta vline
    jmp setup_p1_m1

draw48Level
    sta WSYNC
    lda #$1e                           ; yellow text
    sta COLUP0
    sta COLUP1
    lda #<ch_L
    sta $f0
    lda #<ship0                        ; 8 zero bytes (space)
    sta $f2
    sta $f4
    lda #>d0
    sta $f1
    sta $f3
    sta $f5
    sta $f7
    sta $f9
    sta $fb
    jmp d48_line2

    org $0e80
    rorg $de80
oddframe
    BANK_SWITCH 1
    jsr b1_objectStart
    BANK_SWITCH 0
    jmp ovs
call_sfx_b1
    BANK_SWITCH 1
    jsr update_sfx_b1
    BANK_SWITCH 0
    rts
call_coll_b1
    BANK_SWITCH 1
    jsr collision_b1
    BANK_SWITCH 0
    rts

levelBanner
    lda #$00
    sta GRP0
    sta GRP1
    sta PF0
    sta PF1
    sta PF2
    sta ENAM1
    ldx waveNumber
    inx                                ; display 1-based level (001..255)
    ldy #$00
lb_hun
    cpx #100
    bcc lb_hun_done
    txa
    sbc #100
    tax
    iny
    bne lb_hun
lb_hun_done
    lda digit,y
    sta $f6
    ldy #$00
lb_ten
    cpx #10
    bcc lb_ten_done
    txa
    sbc #10
    tax
    iny
    bne lb_ten
lb_ten_done
    lda digit,y
    sta $f8
    lda digit,x
    sta $fa
    ldx #68
lb_pad1
    sta WSYNC
    dex
    bne lb_pad1
    jsr draw48Level
    ldx #80
lb_pad2
    sta WSYNC
    dex
    bne lb_pad2
    jmp overscan

bonusScreen
    jmp drawBonusScreen

    org $0f00
    rorg $df00
p1hposlist .byte $3c,$3e,$41,$44,$47,$4a,$4f,$54,$57,$5a,$5d,$60,$62
p1vposlist
    .byte #SCREEN_HEIGHT - $0d,#SCREEN_HEIGHT - $0e,#SCREEN_HEIGHT - $0f
    .byte #SCREEN_HEIGHT - $10,#SCREEN_HEIGHT - $11,#SCREEN_HEIGHT - $12
    .byte #SCREEN_HEIGHT - $13,#SCREEN_HEIGHT - $12,#SCREEN_HEIGHT - $11
    .byte #SCREEN_HEIGHT - $10,#SCREEN_HEIGHT - $0f,#SCREEN_HEIGHT - $0e
    .byte #SCREEN_HEIGHT - $0d
m1hposlist .byte $3f,$42,$42,$46,$4b,$4f,$54,$56,$5a,$5f,$63,$63,$66
m1vposlist .byte $0f,$11,$15,$16,$17,$17,$18,$17,$17,$16,$15,$11,$0f
m1hmotlist .byte $81,$81,$81,$81,$82,$83,$80,$03,$02,$01,$01,$01,$01
m1vmotlist .byte $00,$03,$02,$01,$01,$01,$01,$01,$01,$01,$02,$03,$00
shapeList
    .byte #<shape0,#<shape1,#<shape2,#<shape3,#<shape4,#<shape5,#<shape6,#<shape7,#<shape8
    .byte #<shape19,#<shape1a,#<shape1b,#<shape1c
shapeheight
    .byte #(<shape1-<shape0),#(<shape2-<shape1),#(<shape3-<shape2)
    .byte #(<shape5-<shape4),#(<shape5-<shape4_top),#(<shape6-<shape5)
    .byte #(<shape7-<shape6),#(<shape8-<shape7),#(<shape19-<shape8)
    .byte #(<shape1a-<shape19),#(<shape1b-<shape1a),#(<shape1c-<shape1b),#(<shapend-<shape1c)
fh1pos .byte $f2,$f2,$01,$01,$10,$10,$10,$10
fh2pos .byte $a2,$a2,$b1,$b1,$c0,$c0,$c0,$c0
fhsiz .byte $00,$00,$00,$01,$00,$02,$01,$03
width .byte $08,$08,$08,$08,$08,$10,$08,$20
base
    ds $0c,#$f4
    .byte $f0,$f0,$f0,$e0,$e0,$c0,$c0,$80
basend
mvbit
zero .byte $00
bitpos .byte $01,$02,$04,$08,$10,$20,$40,$80
ishapes .byte HELICOPTER_GR,HELICOPTER_GR
isizes .byte $05,$05
isprvpos .byte $30,$44
isprhpos .byte $07,$94
isprvmot .byte $04,$84
isprhmot .byte $02,$82
isprhmot_fast .byte $01,$82
istatus .byte HELICOPTER_RIDE,HELICOPTER_RIDE

startNewGame
    lda #$00
    sta score1
    sta score2
    sta score3
    sta foxholes
    sta waveNumber
    sta waveKills
    sta REFP1
    sta sfx0Type
    sta sfx0Timer
    sta shotPenaltyTimer
    lda #$03
    sta maxShots
    lda #$06
    sta p1pos
    lda #$ff
    sta explosion_timer
    lda #$10
    sta fire_timer
    lda #$4f
    sta p1hpos
    lda #SCREEN_HEIGHT - $13
    sta countP1
    lda #STATE_LEVEL
    sta gameState
    lda #90
    sta gameOverTimer
    jsr init
    lda #SFX_WAVE
    ldx #$30
    jsr trigger_sfx0
    rts

    org $0ffa
    .byte <startGame,>startGame,<startGame,>startGame,<startGame,>startGame

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Bank 1
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

    org $1000
    rorg $d000
b1_startGame
    BANK_SWITCH 0

get_new_object                         ; STATUS = 0
    lda foxholes
    bpl gno_ok
    rts
gno_ok
    lda waveKills
    cmp #12
    bcc gno_wave_ok
    rts
gno_wave_ok
    lda waveNumber
    cmp #$07
    bcc gno_w_ok
    lda #$07
gno_w_ok
    sta tempvar2                       ; clamped wave 0..7
    ldx rand1
    lda oddframe,x
    sta tempvar
    tya
    clc
    adc tempvar
    ldx tempvar2
    and wave_spawn_mask,x
    cmp #$06
    beq gno_try2
    jmp no_new_object
gno_try2
    ldx rand1
    lda rand2
    eor startGame,x
    and #$10
    beq gno_choose
    jmp no_new_object
gno_choose                             ; spawn plane or helicopter
    lda rand2
    and #$07
    cmp #$03
    bcs gno_spawn_heli
    ldx tempvar2
    lda planeCount
    cmp wave_max_planes,x
    bcs gno_spawn_heli
    lda #PLANE_INIT
    sta spriteAction,y
    bne no_new_object
gno_spawn_heli
    ldx rand1
    lda oddframe,x
    and #$0f
    clc
    adc #$30
    sta vpos,y
    lda rand1
    and #$80
    ora #$04                           ; gentle vertical bob ($04 up or $84 down)
    sta sprvmot,y
    lda #$00
    sta spriteVar,y
    lda #$05
    sta sizes,y
    lda #HELICOPTER_GR
    sta shapes,y
    ldx tempvar2
    lda wave_heli_speed,x
    bit rand2
    bpl gno_heli_left
    ora #$80
    sta sprhmot,y
    lda #$94
    bne gno_heli_pos
gno_heli_left
    sta sprhmot,y
    lda #$07
gno_heli_pos
    sta hpos,y
    lda #HELICOPTER_RIDE
    sta spriteAction,y
no_new_object
    ldx tempvar
    rts

wave_spawn_mask .byte $3f,$3f,$37,$1f,$17,$0f,$0f,$07
wave_max_planes .byte $01,$02,$02,$02,$03,$03,$03,$03
wave_heli_speed .byte $02,$02,$02,$01,$01,$01,$01,$01
wave_drop_time .byte $15,$13,$12,$10,$0e,$0c,$0a,$09

find_hole                              ; STATUS = 1
    lda foxholes
    bpl ha0
    lda #$0
    sta sprhmot,y
    rts
ha0
    ldx spriteVar,y
    bne fh_right_full
hole_avail
    and #$38
    cmp #$38
    bne contgame
    jmp endgame
fh_right_full
    lda #$7
    and foxholes
    cmp #$7
    bne contgame
    jmp endgame
contgame
    lda hpos,y
    cmp fhrdat+14,x                    ; did we reach the right side?
    bmi fh_check_left                  ; nope
    lda #$82
    sta sprhmot,y
    bne fh_exit
fh_check_left                          ; did we reach the left side?
    cmp fhrdat,x
    bpl fh_check_hole_1
    lda #$2
    sta sprhmot,y
    bne fh_exit
fh_check_hole_1
    cmp fhrdat+12,x
    beq fh_at_hole_1
    cmp fhrdat+10,x
    bne fh_check_hole_2                ; actually hole 5
fh_at_hole_1
    lda fh_bit,x
    bit foxholes
    beq fh_clear_sprite
    bne fh_exit
fh_check_hole_2
    cmp fhrdat+8,x
    beq fh_at_hole_2
    cmp fhrdat+6,x
    bne fh_check_hole_3                ; actually hole 6
fh_at_hole_2
    lda fh_bit+2,x
    bit foxholes
    beq fh_clear_sprite
    bne fh_exit
fh_check_hole_3
    cmp fhrdat+4,x
    beq fh_at_hole_3
    cmp fhrdat+2,x
    bne fh_exit
fh_at_hole_3
    lda fh_bit+4,x
    bit foxholes
    beq fh_clear_sprite
    bne fh_exit
fh_clear_sprite
    eor foxholes
    sta foxholes
    lda #SFX_LAND
    ldx #$0c
    jsr set_sfx0_b1
    lda #GET_NEW_OBJECT
    sta spriteAction,y
    lda #$dd
    sta vpos,y
fh_exit
    rts
endgame
    lda foxholes                       ; added check in case 2 guys land at same time
    bpl eg2
    lda #GET_NEW_OBJECT
    sta spriteAction,y
    lda #$dd
    sta vpos,y
    rts
eg2
    lda #KILL_ALL_BUT_ME
    sta spriteAction,y
    lda #$0
    sta sprhmot,y
    lda #MAXSPRITE
    sta spriteVar,y
    lda foxholes
    ora #$80
    sta foxholes
    rts
fhrdat .byte $05,$68,$0c,$6f,$0d,$70,$1c,$7f,$1d,$80,$2c,$8f,$2d,$90,$35,$98
fh_bit .byte $08,$01,$10,$02,$20,$04

trooper_hit                            ; STATUS = 2
    lda #MAN_FALLING
    sta spriteAction,y
    ldx spriteVar,y
    lda m1vpos,x
    clc
    adc #$8
    cmp vpos,y
    bmi not_parachute
    lda vpos,y
    sec
    sbc #$8
    sta vpos,y
    ldx #MAN_NO_CHUTE_GR
    cmp #$18                           ; height of where troopers live/die
    bpl toohigh
    lda #$82
    sta sprvmot,y
    bne heightchk
toohigh
    lda #$81
    ldx #MAN_HEAD_FIRST_GR
heightchk
    sta sprvmot,y
    txa
    sta shapes,y
    lda #SFX_HIT
    ldx #$0a
    jsr set_sfx0_b1
    jsr inc_wave_kills_b1
    ldx #$02
    lda #$50
    jmp incscore_b2
not_parachute
    lda #$dd
    sta m1vpos,x
    jmp man_explode

man_falling                            ; STATUS = 3
    lda vpos,y
    cmp #$8                            ; did the man hit the ground?
    bpl no_hit_ground
    lda sprvmot,y
    cmp #$82                           ; if motion value is #$82, the man lives
    bne man_kills
    lda #$0                            ; set up man standing on ground
    sta sprvmot,y
    lda #$8
    sta vpos,y
mf_find_hole
    ldx #FIND_HOLE
    lda hpos,y
    cmp #$68
    bpl mf_right
    cmp #$48
    bpl me2                            ; man falls within walls - no points
    ldx #$0
mf_right
    stx spriteVar,y
    lda #$2
    sta sprhmot,y
    lda #FIND_HOLE
    sta spriteAction,y                 ; #$01 status is a man looking for a hole!
no_hit_ground
    rts
man_kills
    ldx #$9                            ; groundkill
    lda hpos,y
    sta spriteVar,y
    bne man_exp_2
man_explode
    jsr inc_wave_kills_b1
    ldx #$01
    lda #$00
    jsr incscore_b2
me2
    lda #SFX_EXPLOSION
    ldx #$18
    jsr set_sfx0_b1
    ldx #GET_NEW_OBJECT
man_exp_2
    stx spriteAction,y
    lda vpos,y
    sta vpos+MAXSPRITE
    lda hpos,y
    sta hpos+MAXSPRITE
    lda #$0
    sta sprhmot+MAXSPRITE
    lda #$2
    sta sprvmot+MAXSPRITE
    lda #$8
    sta explosion_timer
    lda #$dd
    sta vpos,y
    lda sizes,y
    sta sizes+MAXSPRITE
    rts

trooper_falling                        ; STATUS = 4
    lda vpos,y
    cmp #$f                            ; did the man hit the ground?
    bpl trooper_ok
    lda #$0
    sta sprvmot,y
    lda #$8
    sta vpos,y
    lda #MAN_NO_CHUTE_GR
    sta shapes,y
    jmp mf_find_hole
trooper_ok
    rts

helicopter_ride                        ; STATUS = 5
    inc rand2
    lda vpos,y
    bpl hr_check_low
    rts
hr_check_low
    cmp #$30
    bpl hr_check_hi
    lda sprvmot,y
    and #$7f                           ; bounce up
    sta sprvmot,y
    jmp h_not_2_low
hr_check_hi
    cmp #$48
    bmi h_not_2_low
    lda sprvmot,y
    ora #$80                           ; bounce down
    sta sprvmot,y
h_not_2_low
    jsr checkHpos
    bcc hr_on_screen
    rts
hr_on_screen
    ldx spriteVar,y
    inx
    stx spriteVar,y
    lda waveNumber
    cmp #$07
    bcc hr_w_ok
    lda #$07
hr_w_ok
    tax
    lda spriteVar,y
    cmp wave_drop_time,x
    bcs timeToDrop
    rts
timeToDrop
    lda #$00
    sta spriteVar,y
    lda waveKills
    cmp #12
    bcs exit_heli_ride
    lda waveNumber
    cmp #$02
    bcs hr_fast_drop
    lda rand1
    adc rand2
    adc vpos,y
    and #$10
    bne exit_heli_ride
    beq new_trooper
hr_fast_drop
    lda rand1
    adc rand2
    adc vpos,y
    and #$18
    beq exit_heli_ride
new_trooper
    jsr get_free_sprite
    txa
    bpl new_trooper_2
    rts
new_trooper_2
    lda #DIVER
    sta spriteAction,x
    lda #$2
    sta spriteVar,x
    lda #MAN_HEAD_FIRST_GR
    sta shapes,x
    lda #$0
    sta sizes,x
    sta sprhmot,x
    lda hpos,y
    sta hpos,x
    cmp #$30
    bmi tr_not_mid
    cmp #$70
    bpl tr_not_mid
    sbc #$4b
    and #$80
    ora #$04
    sta sprhmot,x
tr_not_mid
    lda vpos,y
    sta vpos,x
    lda #$81
    sta sprvmot,x
exit_heli_ride
    rts

get_free_sprite
    ldx foxholes
    bmi gfs_found
    ldx #MAXSPRITE-1
gfs_loop
    lda spriteAction,x
    beq gfs_found
    dex
    bpl gfs_loop
gfs_found
    rts

plane_init                             ; STATUS = 6
    lda waveKills
    cmp #12
    bcc pi_wave_ok
    lda #GET_NEW_OBJECT
    sta spriteAction,y
    rts
pi_wave_ok
    lda waveNumber
    cmp #$07
    bcc pi_w_ok
    lda #$07
pi_w_ok
    tax
    lda planeCount
    cmp wave_max_planes,x
    bmi pi_ok
    rts
pi_ok
    inc planeCount
    ldx rand1
    lda oddframe,x
    and #$f
    clc
    adc SCREEN_HEIGHT-#$10
    sta vpos,y
    ror
    ror
    ror
    and #$7
    tax
    lda plane_speed,x
    ldx waveNumber
    cpx #$03
    bcc pi_spd_ok
    lda #$01                           ; wave 3+ planes fly at max speed
pi_spd_ok
    sta tempvar
    ldx #$08
    stx spriteVar,y                    ; set temp flag
    lda #PLANE_GR
    sta shapes,y
    lda rand2
    bpl plane_right
    lda tempvar
    ora #$80
    sta tempvar
    ldx #$96
    bne plane_set_pos
plane_right
    ldx #$06
plane_set_pos
    lda tempvar
    sta sprhmot,y
    stx hpos,y
    lda rand2
    and #$80                           ; random vertical direction (up/down)
    ora #$06                           ; slight vertical drift (1 line / 32 frames)
    sta sprvmot,y
    lda #$5
    sta sizes,y
    lda #PLANE
    sta spriteAction,y
    rts

checkHpos
    inc rand1
    lda hpos,y
    bpl checkLeftHpos
    cmp #$96
    bpl clearSprite
    clc
    rts
checkLeftHpos
    cmp #$6
    bmi clearSprite
    clc
    rts

clearSprite
    lda spriteAction,y
    cmp #PLANE
    bne cs_b1_not_plane
    lda planeCount
    beq cs_b1_not_plane
    dec planeCount
cs_b1_not_plane
    ldx #GET_NEW_OBJECT
    stx spriteAction,y
    dex
    stx vpos,y
    txa
    sec
    rts

plane_speed .byte $02,$02,$01,$01,$01,$01,$01,$01

plane                                  ; STATUS = 7
    lda vpos,y
    bpl pl_check_low
    rts
pl_check_low
    cmp #$34
    bpl pl_check_hi
    lda sprvmot,y
    and #$7f                           ; bounce up
    sta sprvmot,y
    jmp pl_chk_hpos
pl_check_hi
    cmp #$4a
    bmi pl_chk_hpos
    lda sprvmot,y
    ora #$80                           ; bounce down
    sta sprvmot,y
pl_chk_hpos
    jsr checkHpos
    cmp #$60
    bpl exit_plane
    cmp #$40
    bmi exit_plane
    lda spriteVar,y
    beq exit_plane
    lda waveKills
    cmp #12
    bcs exit_plane
    lda rand2
    and #$1c
    cmp #$08
    bne exit_plane
    jsr get_free_sprite
    txa
    bmi exit_plane
    lda #BOMB_GR
    sta shapes,x
    lda waveNumber
    beq plane_1bomb
    cmp #$03
    bcc plane_2bomb
    lda rand2
    ror
    and #$03
    jmp plane_set_bomb_sz
plane_2bomb
    lda rand2
    ror
    and #$01
    jmp plane_set_bomb_sz
plane_1bomb
    lda #$00
plane_set_bomb_sz
    sta sizes,x
    lda #$0
    sta spriteVar,y
    lda sprhmot,y
    and #$80
    sta sprhmot,x
    lda #$82
    sta sprvmot,x
    lda #BOMB
    sta spriteAction,x
    lda hpos,y
    sta hpos,x
    lda vpos,y
    sta vpos,x
exit_plane
    rts

bomb                                   ; STATUS = 8
    lda vpos,y
    cmp #$8                            ; hit ground?
    bpl bz1                            ; no, check turret band
    jmp me2
bz1
    cmp #$16                           ; hit top of gun tower?
    bmi bz1a
    rts                                ; no, exit
bz1a
; Check all active bomb copies against turret X span [$3c..$58]
    lda hpos,y
    cmp #$3c
    bcc bomb_chk_c2
    cmp #$59
    bcs bomb_chk_c2
    jmp hit_turret
bomb_chk_c2
    lda sizes,y
    and #$01
    beq bomb_chk_c3
    lda hpos,y
    clc
    adc #$10
    cmp #$3c
    bcc bomb_chk_c3
    cmp #$59
    bcs bomb_chk_c3
    jmp hit_turret
bomb_chk_c3
    lda sizes,y
    and #$02
    beq bomb_miss
    lda hpos,y
    clc
    adc #$20
    cmp #$3c
    bcc bomb_miss
    cmp #$59
    bcs bomb_miss
    jmp hit_turret
bomb_miss
    rts

groundkill                             ; STATUS = 9
    lda #GET_NEW_OBJECT
    sta spriteAction,y
    lda spriteVar,y
    cmp #$60
    bpl dk_right
    cmp #$7
    bmi no_kill
    ldx #$df
    cmp #$f
    bmi do_kill
    cmp #$17
    bmi no_kill
    ldx #$ef
    cmp #$1f
    bmi do_kill
    cmp #$27
    bmi no_kill
    ldx #$f7
    cmp #$2f
    bmi do_kill
    bpl no_kill
dk_right
    ldx #$fb
    cmp #$6f
    bmi no_kill
    cmp #$77
    bmi do_kill
    ldx #$fd
    cmp #$7f
    bmi no_kill
    cmp #$87
    bmi do_kill
    ldx #$fe
    cmp #$8f
    bmi do_kill
    cmp #$97
    bpl no_kill
do_kill
    txa
    and foxholes
    sta foxholes
no_kill
    rts

diver                                  ; STATUS = A
    ldx spriteVar,y
    dex
    stx spriteVar,y
    bpl exit_diver
    lda #TROOPER_FALLING
    sta spriteAction,y
    lda #$84
    sta sprvmot,y
    lda #PARATROOPER_GR
    sta shapes,y
exit_diver
    rts

killAllButMe                           ; STATUS = B
    ldx spriteVar,y
    sty tempvar
    lda explosion_timer
    bpl still_blowing_up
    dex
blowUpLoop
    cpx tempvar
    beq blowUpLoopEnd
    lda spriteAction,x
    bne blowUpNext
blowUpLoopEnd
    dex
    bpl blowUpLoop
    lda #TROOPER_ATTACK
    sta spriteAction
    lda #GET_NEW_OBJECT
    sta spriteAction,y
    sta spriteVar
    sta sizes
    sta sprvmot
    sta sprhmot
    lda vpos,y
    sta vpos
    lda hpos,y
    sta hpos
    lda #$dd
    sta vpos,y
    lda #MAN_NO_CHUTE_GR
    sta shapes
    rts
blowUpNext
    lda #GET_NEW_OBJECT
    sta spriteAction,x
    lda vpos,x
    sta vpos+MAXSPRITE
    lda hpos,x
    sta hpos+MAXSPRITE
    lda #$dd
    sta vpos,x
    lda sizes,x
    sta sizes+MAXSPRITE
    lda #$0
    sta sprhmot+MAXSPRITE
    lda #$2
    sta sprvmot+MAXSPRITE
    lda #$8
    sta explosion_timer
    lda #SFX_EXPLOSION
    ldx #$18
    jsr set_sfx0_b1
still_blowing_up
    rts

trooper_attack                         ; STATUS = C (endgame shoulder-climb sequence)
    ldx spriteVar
    bne ta_1
    ldx #$0
    lda hpos
    cmp #$48
    bpl ta_right
    ldx #$1
ta_right
    stx spriteVar+2                    ; if 0 then right, 1 then left
    lda ta_speed,x
    sta sprhmot
    ldx spriteVar
    ldy spriteVar+2
    bne ta_j1
    lda ta_pos_r,x
    cmp hpos
    bpl next_ta
    ldy #$0
    rts
ta_j1
    lda ta_pos,x
    cmp hpos
    bmi next_ta
    ldy #$0
    rts
next_ta
    sta hpos
    lda sprhmot
    and #$80
    sta sprhmot
    lda #$4
    sta spriteVar+1
    inc spriteVar
    ldy #$0
    rts
ta_1
    cpx #$1
    bne ta_2
    dec spriteVar+1
    bmi draw_ta_1
    rts
draw_ta_1
    ldx spriteVar+2
    bne ta_j2
    ldx spriteVar
    lda ta_pos_r,x
    bne ta_j3
ta_j2
    ldx spriteVar
    lda ta_pos,x
ta_j3
    sta hpos+1
    lda vpos
    sta vpos+1
    lda #MAN_NO_CHUTE_GR
    sta shapes+1
    lda #$0
    sta sprvmot+1
    lda sprhmot+1
    and #$80
    sta sprhmot+1
    lda #GET_NEW_OBJECT
    sta spriteAction+1
    sta sizes+1
    ldx spriteVar+2
    bne ta_j4
    lda #$04
    bne ta_j5
ta_j4
    lda #$08
ta_j5
    eor foxholes
    sta foxholes
    inc spriteVar
    lda #$4
    sta spriteVar+1
    rts
ta_2
    cpx #$2
    bne ta_3
    lda spriteVar+1
    bmi ta_j6
    dec spriteVar+1
    rts
ta_j6
    ldx spriteVar+2
    bne ta_j7
    lda #$84
    sta hpos+2
    lda #$83
    sta sprhmot+2
    lda #$fd
    bne ta_j8
ta_j7
    lda #$1d
    sta hpos+2
    lda #$03
    sta sprhmot+2
    lda #$ef
ta_j8
    and foxholes
    sta foxholes
    lda #$0
    sta sprvmot+2
    sta sizes+2
    lda #MAN_NO_CHUTE_GR
    sta shapes+2
    lda vpos
    sta vpos+2
    lda #TROOPER_ATTACK
    sta spriteAction+2
    inc spriteVar
    rts
ta_3
    ldx spriteVar+2
    bne ta_j9
    lda #$7b
    cmp hpos+2
    bpl ta_j10
    rts
ta_j9
    lda #$23
    cmp hpos+2
    bmi ta_j10
    rts
ta_j10
    sta hpos+2
    lda sprhmot+2
    and #$80
    sta sprhmot+2
    lda #TROOPER_JUMP
    sta spriteAction+2
    lda #$7
    sta spriteVar+1
    lda #$0
    sta spriteVar+3
    lda #GET_NEW_OBJECT
    sta spriteAction
    rts
ta_speed .byte $83,$03
ta_pos .byte $33,$2b,$23
ta_pos_r .byte $6b,$73,$7b

trooper_jump                           ; STATUS = D
    ldx #$1
    lda sprhmot+2
    bpl tj_j1
    dex
    dex
tj_j1
    stx tempvar
    lda spriteVar+3
    bne tj2
tj0
    ldx spriteVar+1
    bpl tj_j2
    inc spriteVar+3
    lda #$7
    sta spriteVar+1
    rts
tj_j2
    dec spriteVar+1
    lda tj_ydata,x
    clc
    adc vpos+2
    sta vpos+2
tj_mvx
    lda tempvar
    clc
    adc hpos+2
    sta hpos+2
    rts
tj2
    cmp #$1
    bne tj3
tj2a
    jsr tj_mvx
    dec spriteVar+1
    bmi tj_j3
    rts
tj_j3
    inc spriteVar+3
    rts
tj3
    cmp #$2
    bne tj4
    lda hpos+2
    sta hpos+3
    lda vpos+2
    sta vpos+3
    lda #$0
    sta sprvmot+3
    lda sprhmot+3
    and #$80
    sta sprhmot+3
    lda #GET_NEW_OBJECT
    sta spriteAction+3
    sta sizes+3
    lda #MAN_NO_CHUTE_GR
    sta shapes+3
    lda vpos
    sta vpos+2
    lda spriteVar+2
    bne tj_j4
    lda #$94
    sta hpos+2
    lda #$fe
    bne tj_j5
tj_j4
    lda #$0b
    sta hpos+2
    lda #$df
tj_j5
    and foxholes
    sta foxholes
    inc spriteVar+3
    lda #$17
    sta spriteVar+1
    rts
tj4
    cmp #$3
    bne tj5
    jsr tj2a
    lda spriteVar+1
    bpl tj_j6
    inc spriteVar+3
    lda #$7
    sta spriteVar+1
tj_j6
    rts
tj5
    cmp #$9
    beq tj6
    lda spriteVar+3
    cmp #$7
    bne tj_j7
    jsr tj_mvx
    jsr tj_mvx
tj_j7
    cmp #$8
    beq tj_j8
    jsr tj0
    rts
tj_j8
    lda #$1b
    sta vpos+2
    sta vpos+MAXSPRITE
    lda #$4f
    sta hpos+2
    lda p1hpos
    sec
    sbc #$8
    sta hpos+MAXSPRITE
    ldx #$7
    stx sizes+MAXSPRITE
    inx
    stx explosion_timer
    lda #SFX_GAMEOVER
    ldx #$28
    jsr set_sfx0_b1
    inc spriteVar+3
    rts
tj6
    lda #$0d
    sta p1pos
    lda #GET_NEW_OBJECT
    sta spriteAction+2
    lda #$00
    sta shotPenaltyTimer
    lda #$03
    sta maxShots
    lda #STATE_DYING
    sta gameState
    lda #$3c
    sta gameOverTimer
    rts
tj_ydata .byte $fe,$fe,$ff,$02,$03,$04,$02,$01

heli_falling                           ; STATUS = E
    lda #HELI_BLOWUP_GR
    sta shapes,y
    lda #$81
    sta sprvmot,y
    lda hpos,y
    cmp #$60
    bmi hf_2
    cmp #$a0
    bpl hf_3
    bmi hf_4
hf_2
    cmp #$8
    bmi hf_3
hf_4
    lda vpos,y
    cmp #$8
    bpl hf_1
    lda #SFX_EXPLOSION
    ldx #$18
    jsr set_sfx0_b1
    jmp man_kills
hf_1
    cmp #$16
    bpl hf_5
    lda hpos,y
    cmp #$5c
    bpl hf_5
    cmp #$38
    bmi hf_5
    jmp hit_turret
hf_5
    rts
hf_3
    lda #$0
    sta spriteAction,y
    lda #$dd
    sta vpos,y
    rts

; Bomb or falling helicopter hit turret: decrement maxShots (min 1) for 5s
hit_turret
    lda maxShots
    cmp #$02
    bcc ht_min_shots
    dec maxShots
ht_min_shots
    lda #150                           ; 150 * 2 frames = 5 seconds
    sta shotPenaltyTimer
    lda vpos,y
    sta vpos+MAXSPRITE
    lda hpos,y
    sta hpos+MAXSPRITE
    lda sizes,y
    sta sizes+MAXSPRITE
    lda #$08
    sta explosion_timer
    lda #$00
    sta sprhmot+MAXSPRITE
    sta sprvmot+MAXSPRITE
    lda #$dd
    sta vpos,y
    lda #GET_NEW_OBJECT
    sta spriteAction,y
    lda #SFX_EXPLOSION
    ldx #$18
    jsr set_sfx0_b1
    rts

set_sfx0_b1
    cmp sfx0Type
    bcc ssb1_chk_zero
    bcs ssb1_set
ssb1_chk_zero
    pha
    lda sfx0Timer
    bne ssb1_skip
    pla
ssb1_set
    sta sfx0Type
    stx sfx0Timer
    rts
ssb1_skip
    pla
    rts

inc_wave_kills_b1
    lda waveKills
    cmp #12
    bcs iwkb1_done
    inc waveKills
iwkb1_done
    rts

; Collision detection & multi-copy splitting executed in Bank 1 via call_coll_b1
collision_b1
    ldy #MAXSPRITE-1
coll_outer_loop
    ldx sizes,y
    lda width_b1,x
    sta tempvar
    lda vpos,y
    bpl sprite_exists
    jmp nxt_spr_coll
sprite_exists
    ldx shapes,y
    lda shapeheight_b1,x
    sta nxtheight
    ldx #MAXMISSLE
coll_inner_loop
    lda #$0
    sta tempvar2
    lda m1vpos,x
    bmi coll_inner_end
    cmp vpos,y
    bpl coll_inner_end
    clc
    adc nxtheight
    cmp vpos,y
    bmi coll_inner_end
    lda hpos,y
    cmp m1hpos,x
    bpl coll_check_c2
    clc
    adc tempvar
    cmp m1hpos,x
    bpl collision_found
coll_check_c2
    lda sizes,y
    cmp #$4
    bcs coll_inner_end
    inc tempvar2
    ror
    bcc coll_check_c3
    lda hpos,y
    clc
    adc #$10
    cmp m1hpos,x
    bpl coll_check_c3
    clc
    adc tempvar
    cmp m1hpos,x
    bpl collision_found
    lda sizes,y
    ror
coll_check_c3
    ror
    bcc coll_inner_end
    inc tempvar2
    lda hpos,y
    clc
    adc #$20
    cmp m1hpos,x
    bpl coll_inner_end
    clc
    adc tempvar
    cmp m1hpos,x
    bpl collision_found
coll_inner_end
    dex
    bpl coll_inner_loop
nxt_spr_coll
    dey
    bmi no_collision
    jmp coll_outer_loop
no_collision
    rts

collision_found
    lda shapes,y
    cmp #PARATROOPER_GR
    bne not_trooper
    lda #TROOPER_HIT
    sta spriteAction,y
    stx spriteVar,y
    lda #SFX_HIT
    ldx #$0a
    jsr set_sfx0_b1
    rts
not_trooper
    cmp #HELICOPTER_GR
    bne not_heli
is_heli
    lda #HELI_FALLING
    sta spriteAction,y
    stx spriteVar,y
    lda #$dd
    sta m1vpos,x
    sty tempvar
    lda #$00
    ldx #$05                           ; 500 points for shooting a helicopter
    jsr incscore_b2
    jsr inc_wave_kills_b1
    lda #SFX_EXPLOSION
    ldx #$18
    jsr set_sfx0_b1
    ldy tempvar
    rts
not_heli
    lda tempvar2
    asl
    asl
    asl
    asl
    clc
    adc hpos,y
    sta hpos+MAXSPRITE
    lda vpos,y
    bpl coll_vpos_ok
    jmp nxt_spr_coll
coll_vpos_ok
    sta vpos+MAXSPRITE
    lda #$dd
    sta m1vpos,x
    lda #$00
    sta m1hmot,x
    sta m1vmot,x
    sta sprhmot+MAXSPRITE
    lda #$82
    sta sprvmot+MAXSPRITE
    lda #$8
    sta explosion_timer
    lda #SFX_EXPLOSION
    ldx #$18
    jsr set_sfx0_b1
deal_w_coll
    sty tempvar
    lda spriteAction,y
    tay
    lda status_points_lo_b1,y
    ldx status_points_hi_b1,y
    jsr incscore_b2
    ldy tempvar
    lda sizes,y
    cmp #$4
    bcs clear_sprite
    lda tempvar2
    bne notcopy0
    lda sizes,y
    beq clear_sprite
    cmp #$3
    bne deal_1
    lda #$1
    sta sizes,y
    lda hpos,y
    clc
    adc #$10
    sta hpos,y
    jmp done_dealing
deal_1
    cmp #$2
    bne deal_2
    lda #$0
    sta sizes,y
    lda hpos,y
    clc
    adc #$20
    sta hpos,y
    jmp done_dealing
deal_2
    lda #$0
    sta sizes,y
    lda hpos,y
    clc
    adc #$10
    sta hpos,y
    jmp done_dealing
notcopy0
    lda sizes,y
    sec
    sbc tempvar2
    sta sizes,y
    jmp done_dealing
clear_sprite
    lda spriteAction,y
    cmp #PLANE
    bne cs_not_plane
    lda planeCount
    beq cs_not_plane
    dec planeCount
cs_not_plane
    lda shapes,y
    cmp #BOMB_GR
    beq cs_no_kill_count
    sty tempvar
    jsr inc_wave_kills_b1
    ldy tempvar
cs_no_kill_count
    lda #$dd
    sta vpos,y
    lda #GET_NEW_OBJECT
    sta spriteAction,y
    sta sprvmot,y
    sta sprhmot,y
    rts
done_dealing
    rts

width_b1 .byte $08,$08,$08,$08,$08,$10,$08,$20
shapeheight_b1
    .byte #(<shape1-<shape0),#(<shape2-<shape1),#(<shape3-<shape2)
    .byte #(<shape5-<shape4),#(<shape5-<shape4_top),#(<shape6-<shape5)
    .byte #(<shape7-<shape6),#(<shape8-<shape7),#(<shape19-<shape8)
    .byte #(<shape1a-<shape19),#(<shape1b-<shape1a),#(<shape1c-<shape1b),#(<shapend-<shape1c)
status_points_hi_b1 .byte $00,$03,$00,$04,$00,$05,$00,$07,$01,$10,$04,$00,$00,$00,$00,$00
status_points_lo_b1 .byte $00,$50,$00,$00,$00,$00,$00,$50,$50,$00,$00,$00,$00,$00,$00,$00

; 2-channel TIA sound engine (AUD0 = SFX, AUD1 = ambient enemy audio)
update_sfx_b1
    ldx sfx0Timer
    beq sfx0_off
    dec sfx0Timer
    lda sfx0Type
    cmp #SFX_FIRE
    beq sfx_do_fire
    cmp #SFX_HIT
    beq sfx_do_hit
    cmp #SFX_EXPLOSION
    beq sfx_do_explosion
    cmp #SFX_LAND
    beq sfx_do_land
    cmp #SFX_WAVE
    beq sfx_do_wave
    cmp #SFX_GAMEOVER
    bne sfx_chk_bonus
    jmp sfx_do_gameover
sfx_chk_bonus
    cmp #SFX_BONUS
    bne sfx0_off
    jmp sfx_do_bonus
sfx0_off
    lda #$00
    sta sfx0Type
    sta AUDV0
    jmp sfx1_update
    jmp sfx1_update
sfx_do_fire
    lda #$0c
    sta AUDC0
    lda #20
    sec
    sbc sfx0Timer
    sta AUDF0
    stx AUDV0
    jmp sfx1_update
sfx_do_hit
    lda #$08
    sta AUDC0
    lda #14
    sta AUDF0
    stx AUDV0
    jmp sfx1_update
sfx_do_explosion
    lda #$08
    sta AUDC0
    txa
    lsr
    sta tempvar
    lda #31
    sec
    sbc tempvar
    sta AUDF0
    lda tempvar
    clc
    adc #$03
    cmp #$0f
    bcc sfx_exp_vok
    lda #$0f
sfx_exp_vok
    sta AUDV0
    jmp sfx1_update
    jmp sfx1_update
sfx_do_land
    lda #$0c
    sta AUDC0
    lda #18
    cpx #$06
    bcs sfx_land_f
    lda #24
sfx_land_f
    sta AUDF0
    lda #$08
    sta AUDV0
    jmp sfx1_update
    jmp sfx1_update
sfx_do_wave
    lda #$0c
    sta AUDC0
    lda sfx0Timer
    and #$0f                           ; 3 pulses of 16 frames (48 frames total)
    sta tempvar
    lda #26
    sec
    sbc tempvar
    sta AUDF0
    lda tempvar
    cmp #$04                           ; 4-frame gap between pulses
    bcc sfx_wave_mute
    lda #$08
    bne sfx_wave_vol
sfx_wave_mute
    lda #$00
sfx_wave_vol
    sta AUDV0
    jmp sfx1_update
    jmp sfx1_update
sfx_do_gameover
    lda #$08
    sta AUDC0
    lda #29
    sta AUDF0
    txa
    lsr
    lsr
    cmp #$0f
    bcc sfx_go_vok
    lda #$0f
sfx_go_vok
    sta AUDV0
    jmp sfx1_update
sfx_do_bonus
    lda #$0c
    sta AUDC0
    txa
    lsr
    lsr
    lsr
    clc
    adc #14
    sta AUDF0
    lda #$08
    sta AUDV0
    jmp sfx1_update
bitpos_b1 .byte $01,$02,$04,$08,$10,$20
sfx1_update
    lda gameState
    cmp #STATE_PLAY
    beq sfx1_active
    jmp sfx1_off
sfx1_active
    ldx #MAXSPRITE-1
    lda #$00
    sta tempvar
sfx1_scan
    lda vpos,x
    bmi sfx1_next
    lda spriteAction,x
    cmp #BOMB
    bne sfx1_chk_heli
    lda tempvar
    ora #$04
    sta tempvar
    bne sfx1_next
sfx1_chk_heli
    cmp #HELICOPTER_RIDE
    bne sfx1_chk_plane
    lda tempvar
    ora #$02
    sta tempvar
    bne sfx1_next
sfx1_chk_plane
    cmp #PLANE
    bne sfx1_next
    lda tempvar
    ora #$01
    sta tempvar
sfx1_next
    dex
    bpl sfx1_scan
    lda tempvar
    and #$04
    beq sfx1_try_heli
    lda #$04                           ; falling bomb whistle
    sta AUDC1
    lda frameCounter
    and #$0f
    clc
    adc #$08
    sta AUDF1
    lda #$03
    sta AUDV1
    rts
sfx1_try_heli
    lda tempvar
    and #$02
    beq sfx1_try_plane
    lda #$08                           ; helicopter rotor chop
    sta AUDC1
    lda #29
    sta AUDF1
    lda frameCounter
    and #$04
    bne sfx1_heli_vol
    lda #$01
sfx1_heli_vol
    sta AUDV1
    rts
sfx1_try_plane
    lda tempvar
    and #$01
    beq sfx1_off
    lda #$03                           ; plane jet drone
    sta AUDC1
    lda #22
    sta AUDF1
    lda #$02
    sta AUDV1
    rts
sfx1_off
    lda #$00
    sta AUDV1
    rts

; If all slots are empty or only paratroopers, spawn a helicopter or plane
b1_check_empty_sky
    lda foxholes
    bmi b1_ces_done
    lda #$ff
    sta tempvar                        ; first free slot
    ldx #MAXSPRITE-1
b1_ces_loop
    lda vpos,x
    bpl b1_ces_active
    stx tempvar
    bpl b1_ces_next
b1_ces_active
    lda spriteAction,x
    cmp #HELICOPTER_RIDE
    bcc b1_ces_next
    cmp #BOMB+1
    bcc b1_ces_done                    ; heli/plane/bomb active -> do nothing
b1_ces_next
    dex
    bpl b1_ces_loop
    ldx tempvar
    bmi b1_ces_done                    ; no free slot
    lda rand1
    eor frameCounter
    and #$01
    bne b1_ces_plane
    lda #$3c
    sta vpos,x
    lda #$07
    sta hpos,x
    lda #$04
    sta sprvmot,x
    lda #$02
    sta sprhmot,x
    lda #$05
    sta sizes,x
    lda #HELICOPTER_GR
    sta shapes,x
    lda #HELICOPTER_RIDE
    sta spriteAction,x
    rts
b1_ces_plane
    lda #PLANE_INIT
    sta spriteAction,x
    lda #$00
    sta vpos,x
b1_ces_done
    rts

launch_routines
    inc rand1
    dec rand2
    jmp (P1_shapeLowByte)

routine_lo
    .byte #<get_new_object,#<find_hole,#<trooper_hit,#<man_falling,#<trooper_falling
    .byte #<helicopter_ride,#<plane_init,#<plane,#<bomb,#<groundkill
    .byte #<diver,#<killAllButMe,#<trooper_attack,#<trooper_jump,#<heli_falling
routine_hi
    .byte #>get_new_object,#>find_hole,#>trooper_hit,#>man_falling,#>trooper_falling
    .byte #>helicopter_ride,#>plane_init,#>plane,#>bomb,#>groundkill
    .byte #>diver,#>killAllButMe,#>trooper_attack,#>trooper_jump,#>heli_falling

incscore_b2
; a = lo byte of score increase, x = hi byte of score increase
    sed
    clc
    adc score3
    bcc is_2_2
    inx
is_2_2
    sta score3
    txa
    clc
    adc score2
    bcc is_exit_2
    inc score1
is_exit_2
    sta score2
    cld
    rts

    org $1e80
    rorg $de80
b1_oddframe
    BANK_SWITCH 1
    jsr b1_objectStart
    BANK_SWITCH 0
    jmp ovs
b1_call_sfx
    BANK_SWITCH 1
    jsr update_sfx_b1
    BANK_SWITCH 0
    rts
b1_call_coll
    BANK_SWITCH 1
    jsr collision_b1
    BANK_SWITCH 0
    rts
b1_objectStart
    ldy #MAXSPRITE-1
objectloop
    ldx spriteAction,y
    lda routine_lo,x
    sta P1_shapeLowByte
    lda routine_hi,x
    sta P1_shapeHiByte
    jsr launch_routines
    dey
    bpl objectloop
    lda waveKills
    cmp #12
    bcs b1_check_wave_end
    jmp b1_check_empty_sky
b1_check_wave_end
    lda foxholes
    bmi b1_wave_wait                   ; base overrun endgame active -> let it finish
    ldx #MAXSPRITE-1
b1_chk_troopers
    lda spriteAction,x
    beq b1_chk_next                    ; GET_NEW_OBJECT
    cmp #TROOPER_FALLING+1
    bcc b1_wave_wait                   ; FIND_HOLE(1)..TROOPER_FALLING(4)
    cmp #GROUNDKILL
    bcc b1_chk_next                    ; HELICOPTER_RIDE(5)..BOMB(8)
    cmp #TROOPER_JUMP+1
    bcc b1_wave_wait                   ; GROUNDKILL(9)..TROOPER_JUMP(D)
b1_chk_next
    dex
    bpl b1_chk_troopers
    lda #$00
    sta waveKills
    inc waveNumber
    lda #STATE_BONUS
    sta gameState
    lda #$01
    sta gameOverTimer
    ldx #MAXMISSLE
b1_we_clr_m
    lda #$dd
    sta m1vpos,x
    dex
    bpl b1_we_clr_m
    ldx #MAXSPRITE-1
b1_we_clr_s
    lda #$dd
    sta vpos,x
    lda #GET_NEW_OBJECT
    sta spriteAction,x
    dex
    bpl b1_we_clr_s
    lda #$00
    sta planeCount
    sta shotPenaltyTimer
    lda #$03
    sta maxShots
b1_wave_wait
    rts

    org $1ffa
    .byte <b1_startGame,>b1_startGame,<b1_startGame,>b1_startGame,<b1_startGame,>b1_startGame