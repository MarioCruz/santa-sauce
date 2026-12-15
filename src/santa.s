; santa.s - SANTA'S HOT SAUCE RUN: an animation for the Atari 8-bit.
;
; Christmas Eve. Santa's sleigh crosses the sky; he lands on a snowy roof
; and goes down the chimney.
; Inside, he comes out of the fireplace, walks past the Christmas tree
; and leaves three bottles of hot sauce on the table, next to a very
; pleased dog. Then back up the chimney, and the sleigh flies off. It
; closes on the Barbaro Mojo logo, and starts again.
; Nothing to control: it plays by itself, like a video.
; The music is "Jingle Bells" (James Lord Pierpont, 1857; public domain).
;
; Build:  make        (-> build/santa.xex and build/santa.atr)
; Run:    make run    (atari800)
;
; How the picture is made:
;   - Two pictures are kept in memory, the roof and the room, each 22
;     rows of 4-colour character graphics (ANTIC mode 4) drawn with our
;     own characters. Each has its own display list; changing scene is
;     pointing the video chip at the other list. One line of big text
;     sits above both.
;   - A display list interrupt on every row sets the background colour
;     of the next row: the sky's gradient outside; wall and floor inside.
;   - Snow: every snowflake character is the same two shapes. Moving one
;     dot down inside those shapes makes every flake on screen fall,
;     including the ones in the room's window.
;   - Santa is three sprites on top of each other: red, white and skin.
;     On the roof the scenery is drawn in front of sprites, so the
;     chimney hides the part of him that is inside it. In the room
;     sprites are in front, and the part of him still up the chimney is
;     simply not drawn.
;   - The dog is the fourth sprite. Its tail wags all the time.
;   - The sleigh is Santa's three sprites showing a different shape, and
;     the reindeer pulling it is the dog's sprite doing the same.
;   - Santa's arm, when he reaches to the table, is two "missiles" (the
;     small extra sprites): one in his suit's red, one in white.
;   - The closing card is a third display list: a string of lights, text,
;     a strip of four-colour graphics (ANTIC mode E) holding the logo,
;     and a small snowy scene where Santa and the dog are sprites again.
;     The logo is src/barbaro-mojo.png converted by tools/logo2gr15.py:
;     black plus three brightnesses of one colour, which smooth its
;     edges; that colour changes a few times a second. Interrupts change
;     all the colours twice on the way down, so that the lights, the logo
;     and the scene each have their own.
; Sound: channel 1 effects and sleigh bells, 2 melody, 3 bass, 4 the dog.

        .export start

; --- OS shadows and vectors -------------------------------------------
RTCLOK  = $12           ; frame counter (+2 ticks every frame)
VDSLST  = $0200         ; display list interrupt vector
SDMCTL  = $022F         ; DMA control shadow
SDLSTL  = $0230         ; display list pointer shadow
GPRIOR  = $026F         ; priority shadow
PCOLR0  = $02C0         ; player colour shadows
PCOLR1  = $02C1
PCOLR2  = $02C2
PCOLR3  = $02C3
COLOR0  = $02C4         ; playfield colour shadows
COLOR1  = $02C5
COLOR2  = $02C6
COLOR3  = $02C7
COLOR4  = $02C8         ; background colour shadow
CHBAS   = $02F4         ; character set page shadow
ROMFONT = $E000         ; the OS character set
SETVBV  = $E45C
XITVBV  = $E462

; --- hardware ----------------------------------------------------------
HPOSP0  = $D000
HPOSP1  = $D001
HPOSP2  = $D002
HPOSP3  = $D003
HPOSM0  = $D004
HPOSM1  = $D005
SIZEP0  = $D008
SIZEP1  = $D009
SIZEP2  = $D00A
SIZEP3  = $D00B
SIZEM   = $D00C
COLPF0  = $D016
COLPF1  = $D017
COLPF2  = $D018
COLPF3  = $D019
COLBK   = $D01A
GRACTL  = $D01D
AUDF1   = $D200
AUDC1   = $D201
AUDF2   = $D202
AUDC2   = $D203
AUDF3   = $D204
AUDC3   = $D205
AUDF4   = $D206
AUDC4   = $D207
AUDCTL  = $D208
SKCTL   = $D20F
PMBASE  = $D407
WSYNC   = $D40A
NMIEN   = $D40E

; --- memory -------------------------------------------------------------
PM      = $3800         ; player/missile memory, 1K, double-line resolution
MISSILE = PM + $180     ; Santa's arm
PLAYER0 = PM + $200     ; Santa, red
PLAYER1 = PM + $280     ; Santa, white
PLAYER2 = PM + $300     ; Santa, skin
PLAYER3 = PM + $380     ; the dog; the reindeer
FONT    = $3C00         ; our copy of the character set, 1K
SCREEN  = $4000         ; screen memory, 2K:
BANNER  = SCREEN        ;   the text line, 20 characters
ROOF    = SCREEN + $20  ;   the roof picture, 22 rows of 40
ROOM    = SCREEN + $400 ;   the room picture, 22 rows of 40
LOGO    = SCREEN + $800 ; the logo strip, 48 rows of 40: just under 2K
LOGOROWS = 48
LIGHTS  = SCREEN + $1000 ; closing card: the string of lights, 40,
CARDPIC = LIGHTS + 40   ;   and the scene at the bottom, 8 rows of 40

ROWS    = 22

; --- the roof, in character rows and columns -----------------------------
SNOWROWS = 17           ; snow falls through rows 0..16
CHIMROW = 13            ; chimney: rows 13..16,
CHIMCOL = 17            ;   columns 17..22
CHIMW   = 6
ROOFROW = 17            ; the snowy top of the roof; shingles below

; --- the room -------------------------------------------------------------
;   columns  1..8   fireplace (its opening: columns 3..6, rows 13..18)
;           10..19  Christmas tree
;           25..30  table (its top is row 15; bottles stand on rows 12..14)
;           33..36  the dog
;   rows    19..21  floor
BOTROW  = 12
BOTTLES = 3

; --- sprite coordinates ---------------------------------------------------
; Sprite row = 24 + 4 * character row; sprite x = 48 + 4 * column.
SANTAH  = 24                    ; Santa's height, sprite rows
ROOFX   = 48 + 4*(CHIMCOL+1)    ; Santa on the roof: centred on the chimney,
ROOFUP  = 24 + 4*CHIMROW - SANTAH ;   standing on top of it,
ROOFIN  = 24 + 4*CHIMROW        ;   and hidden inside it
FIREX   = 48 + 4*3              ; Santa in the fireplace,
STOPX   = 48 + 4*24             ;   and at the far end of his walk
FLOORY  = 24 + 4*19 - SANTAH    ; standing on the floor
FIRETOP = 24 + 4*13             ; top of the fireplace opening
UPY     = FIRETOP - SANTAH      ; hidden up the chimney
DOGX    = 48 + 4*33
DOGH    = 12
DOGY    = 24 + 4*19 - DOGH
SLEIGHY = 32                    ; the sleigh's height as it arrives
SLEIGHX = 16                    ; it starts here, off the left edge,
SLEIGHGONE = 224                ;   and is gone here, off the right
ARMY    = FLOORY + 9            ; Santa's arm, when he stands on the floor

; --- colours ------------------------------------------------------------
WHITE   = $0E
RED     = $44           ; bricks, bottles, red text
SLATE   = $04           ; roof shingles, mortar
BROWN   = $F2           ; in the room: wood, and the dark of the fireplace
GREEN   = $C8           ; tree, bottle caps, green text
SUIT    = $44
SKIN    = $3C
TAN     = $2A           ; the dog
SALMON  = $3A           ; the closing card's text
CARDTIME = 330          ; frames the closing card stays up
HUESTEP = 10            ; frames between its changes of colour
BULBSTEP = 20           ; frames between changes of the lights

; --- the closing card's scene: sprite row = 80 + 4 * its character row ----
CARDSC  = 2*ROWS                ; its row colours come after the room's
CARDX   = 48 + 4*12             ; Santa,
CARDY   = 80 + 4*6 - SANTAH + 1 ;   standing in the snow,
CARDDOGX = 48 + 4*25            ; and the dog
CARDDOGY = 80 + 4*6 - DOGH + 1

        .zeropage
vars:
dliidx: .res 1          ; which row's colour comes next
scene:  .res 1          ; first row colour of this scene: 0 roof, ROWS room,
                        ;   CARDSC closing card
phase:  .res 1          ; where we are in the story
timer:  .res 1          ; frames left in this part of it
santax: .res 1          ; Santa's position (x 0: not on screen)
santay: .res 1
oldsy:  .res 1          ; where he was last drawn
clip:   .res 1          ; Santa is not drawn above this row (0: all of him)
shape:  .res 1          ; what his sprites show: 0 Santa, SANTAH the sleigh
sleigh: .res 1          ; non-zero while the sleigh is flying
arm:    .res 1          ; frames left of Santa's arm being out
given:  .res 1          ; bottles on the table
hue:    .res 1          ; closing card: the logo's colour ($10 ... $F0),
huet:   .res 1          ;   frames until it changes,
cardt:  .res 2          ;   frames until the card goes away
bulb:   .res 1          ;   which way round the lights' colours are (0-2),
bulbt:  .res 1          ;   frames until they change
dogy:   .res 1          ; the dog's height when it is not hopping
dogx:   .res 1          ; the dog's x (0 on the roof: not on screen)
doghop: .res 1          ; frames left of the dog's hopping
oldpy:  .res 1          ; where the dog was last drawn
snowa:  .res 1          ; which of 16 rows snowflake A's dot is on
snowb:  .res 1          ; and snowflake B's
snowt:  .res 1          ; counts frames for snowflake B's slower fall
tempo:  .res 1          ; music: frames per step
tick:   .res 1          ; frames until the next step
mpos:   .res 1          ; melody: position in the track,
mleft:  .res 1          ;   steps left of the current note,
mvol:   .res 1          ;   volume
bpos:   .res 1          ; bass: the same
bleft:  .res 1
bvol:   .res 1
sfxt:   .res 1          ; sound effect: frames left,
sfxf:   .res 1          ;   pitch now,
sfxd:   .res 1          ;   pitch change per frame
ptr:    .res 2
dst:    .res 2
tmp:    .res 1
tmp2:   .res 1
varsend:

        .code
; ---------------------------------------------------------------------
; Set everything up, then let vbi and dli run the show.
start:
        ldx #0                  ; copy the OS character set, and clear
@copy:  lda ROMFONT,x           ; the screen and the sprites
        sta FONT,x
        lda ROMFONT+$100,x
        sta FONT+$100,x
        lda ROMFONT+$200,x
        sta FONT+$200,x
        lda ROMFONT+$300,x
        sta FONT+$300,x
        lda #0
        sta SCREEN,x
        sta SCREEN+$100,x
        sta SCREEN+$200,x
        sta SCREEN+$300,x
        sta SCREEN+$400,x
        sta SCREEN+$500,x
        sta SCREEN+$600,x
        sta SCREEN+$700,x
        sta LIGHTS,x
        sta LIGHTS+$100,x
        sta PM,x
        sta PM+$100,x
        sta PM+$200,x
        sta PM+$300,x
        inx
        bne @copy

        ldx #varsend-vars-1     ; all variables start at zero
@zero:  sta vars,x
        dex
        bpl @zero

        lda #<glyphs            ; our own characters replace the OS's
        sta ptr                 ; graphics characters and lower case
        lda #>glyphs            ; (two whole pages are copied: more than
        sta ptr+1               ; we have, which does no harm)
        lda #<(FONT+$40*8)
        sta dst
        lda #>(FONT+$40*8)
        sta dst+1
        ldx #2
        jsr copypages

        jsr roofscene
        lda #<roomruns
        sta ptr
        lda #>roomruns
        sta ptr+1
        jsr drawruns
        lda #<cardruns
        sta ptr
        lda #>cardruns
        sta ptr+1
        jsr drawruns
        ldx #39                 ; the string of lights
@light: lda lights,x
        sta LIGHTS,x
        dex
        bpl @light

        lda #<logo              ; the logo strip goes to its own place in
        sta ptr                 ; screen memory (copied by the page, so a
        lda #>logo              ; little more than the strip is moved)
        sta ptr+1
        lda #<LOGO
        sta dst
        lda #>LOGO
        sta dst+1
        ldx #8
        jsr copypages

        lda #DOGY
        sta dogy
        sta oldpy
        lda #%00001111          ; the arm: missiles 0 and 1, two rows. It
        sta MISSILE+ARMY        ; is always there; its position decides
        sta MISSILE+ARMY+1      ; whether it is seen

        lda #0                  ; sound: plain setup, music from the top
        sta AUDCTL
        lda #3
        sta SKCTL
        lda #TEMPO
        sta tempo
        lda #1
        sta mleft
        sta bleft

        lda #>FONT
        sta CHBAS
        lda #SUIT
        sta PCOLR0
        lda #WHITE
        sta PCOLR1
        lda #SKIN
        sta PCOLR2
        lda #TAN
        sta PCOLR3

        lda #>PM
        sta PMBASE
        lda #$2E                ; normal playfield + player and missile DMA
        sta SDMCTL
        lda #3                  ; turn players and missiles on
        sta GRACTL
        lda #1                  ; all four sprites double width,
        sta SIZEP0
        sta SIZEP1
        sta SIZEP2
        sta SIZEP3
        lda #%00000101          ; and missiles 0 and 1
        sta SIZEM

        jsr toroof
        jsr launch
        lda #P_SKY
        sta phase
        ldx #MSGEVE
        jsr showmsg

        lda #<dli               ; row colour interrupts on
        sta VDSLST
        lda #>dli
        sta VDSLST+1
        ldy #<vbi               ; run vbi once per frame
        ldx #>vbi
        lda #7                  ; deferred vertical blank
        jsr SETVBV
        lda #$C0
        sta NMIEN

idle:   jmp idle                ; everything happens in vbi and dli

; ---------------------------------------------------------------------
; Display list interrupt, at the end of every row: set the background
; colour for the next row.
dli:    pha
        txa
        pha
        ldx dliidx
        lda rowcol,x
        sta WSYNC               ; wait for the end of this scan line
        sta COLBK
        inc dliidx
        pla
        tax
        pla
        rti

; The closing card's first two interrupts, both in blank lines. Each one
; names the next; after them, dli colours the rows of the scene.
; First, above the logo: its three shades, and the text under it.
logodli:
        pha
        lda hue
        ora #$04
        sta COLPF0
        lda hue
        ora #$08
        sta COLPF1
        lda hue
        ora #$0C
        sta COLPF2
        lda #SALMON
        sta COLPF3
        lda #<scenedli
        sta VDSLST
        lda #>scenedli
        sta VDSLST+1
        pla
        rti

; Second, above the scene: the colours of the room, on a night sky.
scenedli:
        pha
        lda #WHITE
        sta COLPF0
        lda #RED
        sta COLPF1
        lda #BROWN
        sta COLPF2
        lda #GREEN
        sta COLPF3
        lda #<dli
        sta VDSLST
        lda #>dli
        sta VDSLST+1
        pla
        jmp dli                 ; and the sky colour of its first row

; ---------------------------------------------------------------------
; Once per frame.
vbi:
        lda scene
        sta dliidx
        cmp #CARDSC
        bne @play
        lda #<logodli           ; the closing card starts with its own
        sta VDSLST              ; interrupts
        lda #>logodli
        sta VDSLST+1
@play:
        jsr music
        jsr sfx
        jsr snow
        jsr story
        jsr dogstep
        jsr drawsanta
        lda santax
        sta HPOSP0
        sta HPOSP1
        sta HPOSP2
        lda dogx
        sta HPOSP3
        lda arm                 ; the arm: beside Santa, or off screen
        beq armpos
        dec arm
        clc
        lda santax
        adc #16
        sta HPOSM0              ; red sleeve
        adc #4
armpos: sta HPOSM1              ; white glove
        ldx arm
        bne vbidone
        stx HPOSM0
        stx HPOSM1
vbidone:
        jmp XITVBV

; Start the sleigh off the left edge. Sprites go in front of the scenery,
; so that it passes in front of the moon.
launch:
        lda #SANTAH
        sta shape
        lda #SLEIGHX
        sta santax
        lda #SLEIGHY
        sta santay
        lda #1
        sta sleigh
        sta GPRIOR
        rts

; Move the sleigh a pixel right, the reindeer ahead of it, with a bell
; every 16 pixels. Returns "equal" when it has left the screen, and puts
; the sprites back to Santa and the dog.
sleighfly:
        inc santax
        clc
        lda santax
        adc #16
        sta dogx
        lda santax
        and #15
        bne @quiet
        ldx #SFXBELL
        jsr playsfx
@quiet: lda santax
        cmp #SLEIGHGONE
        bne @going
        lda #4
        sta GPRIOR
        lda #0
        sta santax
        sta dogx
        sta sleigh
        sta shape
@going: rts

; Show the roof: scenery in front of sprites, no dog. Also puts back
; the colours the closing card changed.
toroof:
        lda #<roofdl
        sta SDLSTL
        lda #>roofdl
        sta SDLSTL+1
        lda rowcol              ; the text line sits on the top sky colour
        sta COLOR4
        lda #WHITE
        sta COLOR0
        lda #RED
        sta COLOR1
        lda #GREEN
        sta COLOR3
        lda #4
        sta GPRIOR
        lda #SLATE
        sta COLOR2
        lda #0
        sta scene
        sta dogx
        sta clip
        rts

; Show the room: sprites in front of scenery.
toroom:
        lda #<roomdl
        sta SDLSTL
        lda #>roomdl
        sta SDLSTL+1
        lda #1
        sta GPRIOR
        lda #BROWN
        sta COLOR2
        lda #ROWS
        sta scene
        lda #DOGX
        sta dogx
        lda #DOGY
        sta dogy
        rts

; Show the closing card, with Santa and the dog in its scene.
tocard:
        lda #<carddl
        sta SDLSTL
        lda #>carddl
        sta SDLSTL+1
        lda #CARDSC
        sta scene
        lda #0
        sta COLOR4
        sta clip
        sta shape
        lda #1                  ; sprites in front
        sta GPRIOR
        lda #WHITE
        sta COLOR0
        lda #CARDX
        sta santax
        lda #CARDY
        sta santay
        lda #CARDDOGX
        sta dogx
        lda #CARDDOGY
        sta dogy
        lda #HOPS               ; the dog says happy holidays too
        sta doghop
        lda #BULBSTEP
        sta bulbt

; The colours of the lights and of the big letters: red, gold and green,
; moved along by bulb.
bulbcolour:
        ldx bulb
        lda bulbs,x
        sta COLOR1
        lda bulbs+1,x
        sta COLOR2
        lda bulbs+2,x
        sta COLOR3
        rts

; ---------------------------------------------------------------------
; The story. Each phase is a small routine, called once per frame.
story:
        lda phase
        asl a
        tax
        lda phases+1,x
        pha
        lda phases,x
        pha
        rts                     ; "returns" into the phase's routine

; The sleigh crosses the sky, bobbing a little.
sky:    jsr sleighfly
        beq @gone
        lda santax
        lsr a
        lsr a
        lsr a
        and #7
        tax
        clc
        lda wave,x
        adc #SLEIGHY
        sta santay
        rts
@gone:  lda #30
        sta timer
        lda #P_LAND
        sta phase
        rts

; A moment of empty sky, then Santa drops in from above.
land:   dec timer
        bne @wait
        lda #ROOFX
        sta santax
        lda #0
        sta santay
        ldx #MSGHO
        jsr showmsg
        ldx #SFXDROP
        jsr playsfx
        lda #P_DROP
        sta phase
@wait:  rts

drop:   inc santay              ; down onto the chimney
        inc santay
        lda santay
        cmp #ROOFUP
        bne @wait
        lda #50
        sta timer
        lda #P_HO
        sta phase
@wait:  rts

ho:     dec timer               ; a moment standing on the chimney
        bne @wait
        ldx #SFXSINK
        jsr playsfx
        lda #P_DOWN
        sta phase
@wait:  rts

down:   lda RTCLOK+2            ; into the chimney, a row every other frame
        and #1
        bne @wait
        inc santay
        lda santay
        cmp #ROOFIN
        bne @wait
        jsr toroom              ; ... and into the room, above the fireplace
        lda #FIREX
        sta santax
        lda #UPY
        sta santay
        lda #FIRETOP
        sta clip
        ldx #MSGDOWN
        jsr showmsg
        lda #P_ARRIVE
        sta phase
@wait:  rts

arrive: lda RTCLOK+2            ; down into the fireplace, feet first
        and #1
        bne @wait
        inc santay
        lda santay
        cmp #FLOORY
        bne @wait
        lda #0
        sta clip
        ldx #MSGHOT
        jsr showmsg
        lda #P_WALK
        sta phase
@wait:  rts

walk:   inc santax              ; across the room to the table
        jsr bob
        lda santax
        cmp #STOPX
        bne @wait
        lda #FLOORY
        sta santay
        lda #0
        sta given
        lda #40
        sta timer
        lda #P_GIVE
        sta phase
@wait:  rts

give:   dec timer               ; a bottle onto the table, three times:
        beq @place              ; the farthest spot first
        lda timer
        cmp #12                 ; the arm goes out a little before
        bne @wait
        lda #30
        sta arm
        rts
@place: ldx given
        ldy spots,x
        lda #$4D                ; six characters: two wide, three tall
        sta ROOM+BOTROW*40,y
        lda #$4E
        sta ROOM+BOTROW*40+1,y
        lda #$4F
        sta ROOM+BOTROW*40+40,y
        lda #$50
        sta ROOM+BOTROW*40+41,y
        lda #$5F
        sta ROOM+BOTROW*40+80,y
        lda #$60
        sta ROOM+BOTROW*40+81,y
        ldx #SFXLAND
        jsr playsfx
        lda #HOPS               ; the dog approves
        sta doghop
        lda #55
        sta timer
        inc given
        lda #P_STEP
        sta phase
        lda given
        cmp #BOTTLES
        bne @wait
        ldx #MSGXMAS
        jsr showmsg
        lda #170
        sta timer
        lda #P_ADMIRE
        sta phase
@wait:  rts

step:   lda arm                 ; arm back in, then a step back to stand
        bne @wait               ; by the next spot
        dec santax
        jsr bob
        ldx given
        lda santax
        cmp stops,x
        bne @wait
        lda #FLOORY
        sta santay
        lda #36
        sta timer
        lda #P_GIVE
        sta phase
@wait:  rts

admire: dec timer               ; everybody looks at the table
        beq @go
        lda timer
        cmp #85
        bne @wait
        lda #HOPS
        sta doghop
@wait:  rts
@go:    lda #P_BACK
        sta phase
        rts

back:   dec santax              ; back to the fireplace
        jsr bob
        lda santax
        cmp #FIREX
        bne @wait
        lda #FLOORY
        sta santay
        lda #FIRETOP
        sta clip
        ldx #SFXRISE
        jsr playsfx
        lda #P_UP
        sta phase
@wait:  rts

up:     lda RTCLOK+2            ; up the chimney
        and #1
        bne @wait
        dec santay
        lda santay
        cmp #UPY
        bne @wait
        jsr toroof              ; ... and out on the roof
        lda #ROOFX
        sta santax
        lda #ROOFIN
        sta santay
        ldx #MSGNIGHT
        jsr showmsg
        lda #P_OUT
        sta phase
@wait:  rts

out:    lda RTCLOK+2            ; out of the chimney
        and #1
        bne @wait
        dec santay
        lda santay
        cmp #ROOFUP
        bne @wait
        ldx #SFXAWAY
        jsr playsfx
        lda #P_AWAY
        sta phase
@wait:  rts

away:   dec santay              ; up into the night, to the sleigh
        dec santay
        bne @wait
        jsr launch
        lda #P_FLYOFF
        sta phase
@wait:  rts

flyoff: jsr sleighfly           ; the sleigh climbs away
        beq @gone
        sec
        lda santax
        sbc #SLEIGHX
        lsr a
        lsr a
        lsr a
        sta tmp
        sec
        lda #SLEIGHY+26
        sbc tmp
        sta santay
        rts
@gone:  lda #40
        sta timer
        lda #P_END
        sta phase
        rts

end:    dec timer               ; empty sky, then the closing card
        bne @wait
        lda #$20                ; its first colour: orange
        sta hue
        lda #HUESTEP
        sta huet
        lda #<CARDTIME
        sta cardt
        lda #>CARDTIME
        sta cardt+1
        jsr tocard
        lda #P_CARD
        sta phase
@wait:  rts

card:   dec huet                ; the logo's colour moves on
        bne @time
        lda #HUESTEP
        sta huet
        clc
        lda hue
        adc #$10
        bne @hue                ; skip $00: that is grey
        lda #$10
@hue:   sta hue
@time:  dec bulbt               ; the lights twinkle
        bne @bob
        lda #BULBSTEP
        sta bulbt
        dec bulb
        bpl @bulb
        lda #2
        sta bulb
@bulb:  jsr bulbcolour
@bob:   lda RTCLOK+2            ; Santa bounces a little
        and #16
        cmp #16                 ; (carry: set in every other 16 frames)
        lda #CARDY
        sbc #0
        sta santay
        lda cardt+1             ; another bark half way
        bne @count
        lda cardt
        cmp #CARDTIME/2
        bne @count
        lda #HOPS
        sta doghop
@count: lda cardt               ; count the card down
        bne @low
        dec cardt+1
@low:   dec cardt
        lda cardt
        ora cardt+1
        bne @wait
        ldx #BOTTLES-1          ; then clear the table and start again
@spot:  ldy spots,x
        lda #0
        sta ROOM+BOTROW*40,y
        sta ROOM+BOTROW*40+1,y
        sta ROOM+BOTROW*40+40,y
        sta ROOM+BOTROW*40+41,y
        sta ROOM+BOTROW*40+80,y
        sta ROOM+BOTROW*40+81,y
        dex
        bpl @spot
        jsr toroof
        jsr launch
        ldx #MSGEVE
        jsr showmsg
        lda #P_SKY
        sta phase
@wait:  rts

; Walking: Santa is a row higher on every other step of four pixels.
bob:    lda santax
        lsr a
        lsr a
        and #1
        sta tmp
        lda #FLOORY
        sec
        sbc tmp
        sta santay
        rts

; ---------------------------------------------------------------------
; Draw Santa's three layers (or the sleigh's) at santay, wiping where
; they were. Rows above clip are left empty.
drawsanta:
        ldx oldsy
        ldy #SANTAH
        lda #0
@wipe:  sta PLAYER0,x
        sta PLAYER1,x
        sta PLAYER2,x
        inx
        dey
        bne @wipe
        ldx santay
        stx oldsy
        ldy shape               ; Santa's rows, or the sleigh's after them
        lda #SANTAH
        sta tmp
@row:   lda santared,y
        sta PLAYER0,x
        lda santawhite,y
        sta PLAYER1,x
        lda santaskin,y
        sta PLAYER2,x
        inx
        iny
        dec tmp
        bne @row
        ldx santay
        lda #0
@clip:  cpx clip
        bcs @done
        sta PLAYER0,x
        sta PLAYER1,x
        sta PLAYER2,x
        inx
        bne @clip
@done:  rts

; The dog (or, with the sleigh, the reindeer in the same sprite): its
; tail wags all the time. While doghop counts down it hops,
; and barks at the start of the hopping (channel 4: a low, buzzy tone in
; two pitches).
dogstep:
        ldx doghop
        beq @move
        dec doghop
        lda #0
        cpx #HOPS-5
        bcc @sound              ; only the first six frames bark
        lda #$38
        cpx #HOPS-2
        bcs @pitch
        lda #$50
@pitch: sta AUDF4
        lda #$C8
@sound: sta AUDC4
@move:  ldy #2*DOGH              ; the reindeer flies level with the sleigh
        lda santay
        ldx sleigh
        bne @draw
        ldx doghop
        ldy #0
        lda dogy                ; the dog: this frame's height
        sec
        sbc hoptab,x
@draw:  sty tmp2
        pha
        ldx oldpy
        ldy #DOGH
        lda #0
@wipe:  sta PLAYER3,x
        inx
        dey
        bne @wipe
        pla
        sta oldpy
        tax
        lda RTCLOK+2            ; first or second picture (tail up or
        and #8                  ; out; legs under or stretched), changing
        beq @up                 ; every eight frames
        lda #DOGH
@up:    clc
        adc tmp2
        tay
        lda #DOGH
        sta tmp
@row:   lda dog,y
        sta PLAYER3,x
        inx
        iny
        dec tmp
        bne @row
        rts

; Put one of the messages on the text line. X = its MSG number.
showmsg:
        ldy #0
@char:  lda messages,x
        sta BANNER,y
        inx
        iny
        cpy #20
        bne @char
        rts

; Falling snow. Snowflake A is characters $45 (upper half) and $46 (lower
; half), 16 rows in all with a dot two rows tall; B is $47 and $48. Moving
; the dot down a row moves every flake on the screen. A falls every other
; frame, B every third.
snow:
        lda RTCLOK+2
        and #1
        bne @b
        ldx snowa
        lda #0
        sta FONT+$45*8,x
        inx
        txa
        and #15
        sta snowa
        tax
        lda #%00010000          ; one white pixel
        sta FONT+$45*8,x
        inx
        txa
        and #15
        tax
        lda #%00010000
        sta FONT+$45*8,x

@b:     inc snowt
        lda snowt
        cmp #3
        bcc @done
        lda #0
        sta snowt
        ldx snowb
        sta FONT+$47*8,x
        inx
        txa
        and #15
        sta snowb
        tax
        lda #%00000100
        sta FONT+$47*8,x
        inx
        txa
        and #15
        tax
        lda #%00000100
        sta FONT+$47*8,x
@done:  rts

; ---------------------------------------------------------------------
; Build the roof picture: snow columns, stars, moon, roof and chimney.
roofscene:
        ldx #SNOWCOLS-1         ; snow: a column of flakes at each of these
@col:   clc
        lda snowcols,x
        adc #<ROOF
        sta ptr
        lda #>ROOF
        adc #0
        sta ptr+1
        txa
        and #1
        asl a                   ; even columns flake A ($45/$46),
        adc #$45                ; odd columns flake B ($47/$48)
        sta tmp
        ldy #0                  ; Y counts the rows
@flake: sty tmp2                ; upper and lower halves alternate down
        txa                     ; the column; which comes first changes
        lsr a                   ; from column to column, so the flakes
        clc                     ; are not all level
        adc tmp2
        and #1
        clc
        adc tmp
        ldy #0
        sta (ptr),y
        ldy tmp2
        clc
        lda ptr
        adc #40
        sta ptr
        bcc @same
        inc ptr+1
@same:  iny
        cpy #SNOWROWS
        bne @flake
        dex
        bpl @col

        ldx #STARS*2-2          ; stars
@star:  clc
        lda starat,x
        adc #<ROOF
        sta ptr
        lda starat+1,x
        adc #>ROOF
        sta ptr+1
        lda #$40
        ldy #0
        sta (ptr),y
        dex
        dex
        bpl @star

        lda #$41                ; the moon: 2 x 2 characters
        sta ROOF+1*40+34
        lda #$42
        sta ROOF+1*40+35
        lda #$43
        sta ROOF+2*40+34
        lda #$44
        sta ROOF+2*40+35

        ldx #39                 ; the roof: a snowy top row, then shingles
@roof:  lda #$4B
        sta ROOF+ROOFROW*40,x
        lda #$4C
        sta ROOF+(ROOFROW+1)*40,x
        sta ROOF+(ROOFROW+2)*40,x
        sta ROOF+(ROOFROW+3)*40,x
        sta ROOF+(ROOFROW+4)*40,x
        dex
        bpl @roof

        ldx #CHIMW-1            ; the chimney: a snow-capped top row, three
@chim:  lda #$4A                ; rows of brick, and two rows of solid roof
        sta ROOF+CHIMROW*40+CHIMCOL,x   ; under it: six rows, enough to
        lda #$49                        ; hide all of Santa
        sta ROOF+(CHIMROW+1)*40+CHIMCOL,x
        sta ROOF+(CHIMROW+2)*40+CHIMCOL,x
        sta ROOF+(CHIMROW+3)*40+CHIMCOL,x
        lda #$51
        sta ROOF+ROOFROW*40+CHIMCOL,x
        sta ROOF+(ROOFROW+1)*40+CHIMCOL,x
        dex
        bpl @chim
        rts

; Copy X pages of 256 bytes from ptr to dst.
copypages:
        ldy #0
@byte:  lda (ptr),y
        sta (dst),y
        iny
        bne @byte
        inc ptr+1
        inc dst+1
        dex
        bne @byte
        rts

; Draw a list of horizontal runs of one character. ptr = the list; each
; entry is screen address, character, count; a count of 0 ends it.
drawruns:
@next:  ldy #3
        lda (ptr),y
        beq @done
        tax
        ldy #0
        lda (ptr),y
        sta dst
        iny
        lda (ptr),y
        sta dst+1
        iny
        lda (ptr),y
        ldy #0
@put:   sta (dst),y
        iny
        dex
        bne @put
        clc
        lda ptr
        adc #4
        sta ptr
        bcc @next
        inc ptr+1
        bne @next
@done:  rts

; ---------------------------------------------------------------------
; Sound effects on channel 1: a tone that slides in pitch.
; X = one of the SFX numbers below.
playsfx:
        lda sfxtab,x
        sta sfxf
        lda sfxtab+1,x
        sta sfxd
        lda sfxtab+2,x
        sta AUDC1
        lda sfxtab+3,x
        sta sfxt
        rts

sfx:    lda sfxt
        beq @done
        lda sfxf
        sta AUDF1
        clc
        adc sfxd
        sta sfxf
        dec sfxt
        bne @done
        lda #0
        sta AUDC1
@done:  rts

; Music on channels 2 and 3. A track is a list of (pitch, steps) pairs;
; pitch 0 is a rest, steps 0 ends the track and it starts again. Both
; tracks are 128 steps long, so they stay together.
.macro  voice   track, pos, left, vol, audf, loud
        .local  next, play, rest
        dec left
        bne next                ; current note still sounding
        ldy pos
        lda track+1,y
        bne play
        ldy #0                  ; end of track: back to the top
        lda track+1,y
play:   sta left
        lda track,y
        sta audf
        beq rest
        lda #loud
rest:   sta vol
        iny
        iny
        sty pos
next:
.endmacro

music:  dec tick
        bpl menv
        ldx tempo
        dex
        stx tick
        voice melody, mpos, mleft, mvol, AUDF2, 7
        voice bass, bpos, bleft, bvol, AUDF3, 5

menv:   lda RTCLOK+2            ; notes fade a little as they sound, which
        and #3                  ; also separates repeated notes
        bne mout
        lda mvol
        cmp #3
        bcc mbass
        dec mvol
mbass:  lda bvol
        cmp #3
        bcc mout
        dec bvol

mout:   lda mvol
        beq mset
        ora #$A0                ; pure tone
mset:   sta AUDC2
        lda bvol
        beq bset
        ora #$A0
bset:   sta AUDC3
        rts

; ---------------------------------------------------------------------
        .rodata

; The story's phases, in order.
phases:
P_SKY    = (* - phases) / 2
        .word sky-1
P_LAND   = (* - phases) / 2
        .word land-1
P_DROP   = (* - phases) / 2
        .word drop-1
P_HO     = (* - phases) / 2
        .word ho-1
P_DOWN   = (* - phases) / 2
        .word down-1
P_ARRIVE = (* - phases) / 2
        .word arrive-1
P_WALK   = (* - phases) / 2
        .word walk-1
P_GIVE   = (* - phases) / 2
        .word give-1
P_STEP   = (* - phases) / 2
        .word step-1
P_ADMIRE = (* - phases) / 2
        .word admire-1
P_BACK   = (* - phases) / 2
        .word back-1
P_UP     = (* - phases) / 2
        .word up-1
P_OUT    = (* - phases) / 2
        .word out-1
P_AWAY   = (* - phases) / 2
        .word away-1
P_FLYOFF = (* - phases) / 2
        .word flyoff-1
P_END    = (* - phases) / 2
        .word end-1
P_CARD   = (* - phases) / 2
        .word card-1

; Pitches (the value for AUDF: lower is higher).
C3 = 243
D3 = 217
F3 = 182
G3 = 162
A3 = 144
C4 = 121
D4 = 108
E4 = 96
F4 = 91
G4 = 81
TEMPO = 9               ; frames per step; a quarter note is two steps

; "Jingle Bells", chorus, in C. One line per bar of eight steps.
melody: .byte E4,2, E4,2, E4,4
        .byte E4,2, E4,2, E4,4
        .byte E4,2, G4,2, C4,3, D4,1
        .byte E4,8
        .byte F4,2, F4,2, F4,3, F4,1
        .byte F4,2, E4,2, E4,2, E4,1, E4,1
        .byte E4,2, D4,2, D4,2, E4,2
        .byte D4,4, G4,4
        .byte E4,2, E4,2, E4,4
        .byte E4,2, E4,2, E4,4
        .byte E4,2, G4,2, C4,3, D4,1
        .byte E4,8
        .byte F4,2, F4,2, F4,3, F4,1
        .byte F4,2, E4,2, E4,2, E4,1, E4,1
        .byte G4,2, G4,2, F4,2, D4,2
        .byte C4,8
        .byte 0,0

.macro  bar     root, fifth
        .byte   root,2, fifth,2, root,2, fifth,2
.endmacro
bass:   bar C3, G3
        bar C3, G3
        bar C3, G3
        bar C3, G3
        bar F3, C4
        bar C3, G3
        bar D3, A3
        bar G3, D4
        bar C3, G3
        bar C3, G3
        bar C3, G3
        bar C3, G3
        bar F3, C4
        bar C3, G3
        bar G3, D4
        .byte C3,2, G3,2, C3,4
        .byte 0,0

; Sound effects: start pitch, change per frame, tone+volume, frames.
sfxtab:
SFXDROP = * - sfxtab
        .byte $20, $03, $A6, 26         ; falling whistle as Santa drops in
SFXSINK = * - sfxtab
        .byte $40, $03, $A6, 48         ; slow fall as he goes down the chimney
SFXRISE = * - sfxtab
        .byte $D0, $FD, $A6, 48         ; slow rise as he comes back up
SFXAWAY = * - sfxtab
        .byte $70, $FC, $A6, 26         ; rising whistle as he flies off
SFXLAND = * - sfxtab
        .byte $18, $00, $A8, 5          ; clink: a bottle on the table
SFXBELL = * - sfxtab
        .byte $0C, $00, $A4, 3          ; sleigh bell

; The bottles' left columns on the table, in the order they arrive, and
; where Santa stands for each: his arm reaches 20 pixels from his left.
spots:  .byte 29, 27, 25
stops:  .byte STOPX, STOPX-8, STOPX-16

; The sleigh's bobbing, by its position.
wave:   .byte 0, 0, 1, 2, 2, 2, 1, 0

; The dog's hopping: how far off the floor it is, by frames left.
hoptab: .byte 0
        .byte 0, 1, 2, 3, 3, 2, 1, 0
        .byte 0, 1, 2, 3, 3, 2, 1, 0
HOPS    = * - hoptab - 1

; The dog, sitting, facing the table: once with its tail up and once
; with its tail out.
dog:    .byte %00101000         ; ears
        .byte %00111000
        .byte %01011000         ; eye
        .byte %11111000         ; nose
        .byte %01111001         ; tail up
        .byte %00111001
        .byte %00111110         ; body
        .byte %00111110
        .byte %00111110
        .byte %00111110
        .byte %00101110         ; front leg
        .byte %01101110         ; paws
        .assert * - dog = DOGH, error, "dog height"
        .byte %00101000
        .byte %00111000
        .byte %01011000
        .byte %11111000
        .byte %01111000
        .byte %00111000
        .byte %00111111         ; tail out
        .byte %00111110
        .byte %00111110
        .byte %00111110
        .byte %00101110
        .byte %01101110
        .assert * - dog = 2*DOGH, error, "dog height"
; The reindeer, flying right: legs under, legs stretched.
        .byte %00000101         ; antlers
        .byte %00000111
        .byte %00000110         ; head
        .byte %00000111         ; nose
        .byte %00000110
        .byte %11111110         ; tail and body
        .byte %01111110
        .byte %01111100
        .byte %01000100         ; legs
        .byte %01000100
        .byte %00000000
        .byte %00000000
        .byte %00000101
        .byte %00000111
        .byte %00000110
        .byte %00000111
        .byte %00000110
        .byte %11111110
        .byte %01111110
        .byte %01111100
        .byte %10000010
        .byte %00000001
        .byte %00000000
        .byte %00000000
        .assert * - dog = 4*DOGH, error, "reindeer height"

; Santa, 8 pixels wide and 24 rows tall, in three layers. Each layer is
; followed by the same layer of the sleigh, also 24 rows.
santared:
        .byte %00000000
        .byte %00111000         ; hat
        .byte %01111100
        .byte %01111110
        .byte %00000000
        .byte %00000000
        .byte %00000000
        .byte %00000000
        .byte %00000000
        .byte %00000000
        .byte %00000000
        .byte %11000011         ; shoulders
        .byte %11100111
        .byte %11111111
        .byte %01111110
        .byte %11111111
        .byte %00000000         ; belt
        .byte %11111111
        .byte %11111111
        .byte %00000000
        .byte %01100110         ; legs
        .byte %00000000
        .byte %01100110         ; boots
        .byte %11100111
        ; the sleigh, red: Santa's hat, the sleigh's body
        .byte %00011000
        .byte %00111000
        .byte %00000000
        .byte %00000000
        .byte %00000000
        .byte %11000001
        .byte %11111111
        .byte %11111111
        .byte %01111110
        .res 15, 0
        .assert * - santared = 2*SANTAH, error, "red rows"
santawhite:
        .byte %00011000         ; pom-pom
        .byte %00000000
        .byte %00000000
        .byte %00000000
        .byte %11111111         ; hat trim
        .byte %00000000
        .byte %00000000
        .byte %00000000
        .byte %11000011         ; beard
        .byte %11111111
        .byte %01111110
        .byte %00111100
        .byte %00011000
        .byte %00000000
        .byte %10000001         ; cuffs
        .byte %00000000
        .byte %00011000         ; buckle
        .byte %00000000
        .byte %00000000
        .byte %11111111         ; coat hem
        .byte %00000000
        .byte %01100110         ; boot tops
        .byte %00000000
        .byte %00000000
        ; the sleigh, white: hat trim, beard, struts and runner
        .byte %00000000
        .byte %00000000
        .byte %00111100
        .byte %00000000
        .byte %00111100
        .byte %00011000
        .byte %00000000
        .byte %00000000
        .byte %00000000
        .byte %00100101
        .byte %11111110
        .res 13, 0
        .assert * - santawhite = 2*SANTAH, error, "white rows"
santaskin:
        .byte %00000000
        .byte %00000000
        .byte %00000000
        .byte %00000000
        .byte %00000000
        .byte %01111110         ; face
        .byte %01011010         ; eyes
        .byte %01111110
        .byte %00111100
        .res 15, 0
        ; the sleigh, skin: Santa's face
        .res 3, 0
        .byte %00111000
        .res 20, 0
        .assert * - santaskin = 2*SANTAH, error, "skin rows"

; Our scenery characters, for ANTIC mode 4: four pixels a row, each
; '.' background, 'w' white, 'r' red or 's' the third colour: slate on
; the roof, brown in the room. A character shown "inverse" ($80 added)
; has green in place of the third colour. Characters from $60 up take
; the place of lower-case letters, which we do not use.
.macro  pix4    s
_pv     .set 0
        .repeat 4, i
        .if .strat(s, i) = 'w'
_pv     .set _pv | (1 << (6 - 2*i))
        .elseif .strat(s, i) = 'r'
_pv     .set _pv | (2 << (6 - 2*i))
        .elseif .strat(s, i) = 's'
_pv     .set _pv | (3 << (6 - 2*i))
        .endif
        .endrepeat
        .byte _pv
.endmacro
.macro  same8   s               ; a character of eight identical rows
        .repeat 8
        pix4 s
        .endrepeat
.endmacro

glyphs:
        ; $40: star in the sky
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 ".w.."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        ; $41: moon, top left
        pix4 "...w"
        pix4 "..ww"
        pix4 ".www"
        pix4 ".www"
        pix4 "wwww"
        pix4 "www."
        pix4 "www."
        pix4 "www."
        ; $42: moon, top right
        pix4 "w..."
        pix4 "ww.."
        pix4 "w..."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        ; $43: moon, bottom left
        pix4 "www."
        pix4 "www."
        pix4 "wwww"
        pix4 ".www"
        pix4 ".www"
        pix4 "..ww"
        pix4 "...w"
        pix4 "...."
        ; $44: moon, bottom right
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "w..."
        pix4 "ww.."
        pix4 "www."
        pix4 "w..."
        ; $45-$48: snowflakes A and B, upper and lower halves. Empty
        ; here: the snow routine draws their dots.
        .res 32, 0
        ; $49: brick
        pix4 "rrrs"
        pix4 "rrrs"
        pix4 "rrrs"
        pix4 "ssss"
        pix4 "rsrr"
        pix4 "rsrr"
        pix4 "rsrr"
        pix4 "ssss"
        ; $4A: brick with a white top: chimney cap, mantelpiece
        pix4 "wwww"
        pix4 "wwww"
        pix4 "wwww"
        pix4 "ssss"
        pix4 "rsrr"
        pix4 "rsrr"
        pix4 "rsrr"
        pix4 "ssss"
        ; $4B: top of the roof, under snow
        pix4 "...."
        pix4 ".w.."
        pix4 "wwww"
        pix4 "wwww"
        pix4 "wwww"
        pix4 "wwww"
        pix4 "ssss"
        pix4 "ssss"
        ; $4C: shingles
        pix4 "sss."
        pix4 "sss."
        pix4 "sss."
        pix4 "...."
        pix4 "s.ss"
        pix4 "s.ss"
        pix4 "s.ss"
        pix4 "...."
        ; The bottle, two characters wide and three tall: black cap and
        ; neck, sauce at the shoulder, a black label with a light emblem
        ; and a red band, sauce again at the bottom. ('s' is the room's
        ; near-black brown.)
        ; $4D: bottle, top left
        pix4 "..ss"
        pix4 "..ss"
        pix4 "..ss"
        pix4 "..ss"
        pix4 "..ss"
        pix4 "..ss"
        pix4 "..rr"
        pix4 ".rrr"
        ; $4E: bottle, top right
        pix4 "s..."
        pix4 "s..."
        pix4 "s..."
        pix4 "s..."
        pix4 "s..."
        pix4 "s..."
        pix4 "r..."
        pix4 "rr.."
        ; $4F: bottle, middle left
        pix4 ".rrr"
        pix4 ".rrr"
        pix4 ".sss"
        pix4 ".sww"
        pix4 ".sww"
        pix4 ".sss"
        pix4 ".rrr"
        pix4 ".rrr"
        ; $50: bottle, middle right
        pix4 "rr.."
        pix4 "rr.."
        pix4 "ss.."
        pix4 "ws.."
        pix4 "ws.."
        pix4 "ss.."
        pix4 "rr.."
        pix4 "rr.."
        ; $51: solid. Roof under the chimney; in the room the fireplace
        ; opening and tree trunk, and (inverse) the tree.
        same8 "ssss"
        ; $52: window, top of the frame
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "wwww"
        pix4 "wwww"
        ; $53: window, left side
        same8 "...w"
        ; $54: window, right side
        same8 "w..."
        ; $55: window sill
        pix4 "wwww"
        pix4 "wwww"
        pix4 "wwww"
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        ; $56: tree, left edge (shown inverse)
        pix4 "...s"
        pix4 "...s"
        pix4 "..ss"
        pix4 "..ss"
        pix4 ".sss"
        pix4 ".sss"
        pix4 "ssss"
        pix4 "ssss"
        ; $57: tree, right edge
        pix4 "s..."
        pix4 "s..."
        pix4 "ss.."
        pix4 "ss.."
        pix4 "sss."
        pix4 "sss."
        pix4 "ssss"
        pix4 "ssss"
        ; $58: tree with a red bauble
        pix4 "ssss"
        pix4 "ssss"
        pix4 "srrs"
        pix4 "srrs"
        pix4 "srrs"
        pix4 "ssss"
        pix4 "ssss"
        pix4 "ssss"
        ; $59: tree with a white bauble
        pix4 "ssss"
        pix4 "ssss"
        pix4 "swws"
        pix4 "swws"
        pix4 "swws"
        pix4 "ssss"
        pix4 "ssss"
        pix4 "ssss"
        ; $5A: table top: white cloth on wood
        pix4 "wwww"
        pix4 "wwww"
        pix4 "wwww"
        pix4 "ssss"
        pix4 "ssss"
        pix4 "...."
        pix4 "...."
        pix4 "...."
        ; $5B: table leg
        same8 ".ss."
        ; $5C: floorboards
        pix4 "ssss"
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        ; $5D: the tree's star, left half
        pix4 "...w"
        pix4 "...w"
        pix4 "..ww"
        pix4 "wwww"
        pix4 "wwww"
        pix4 "..ww"
        pix4 "...w"
        pix4 "...w"
        ; $5E: the tree's star, right half
        pix4 "w..."
        pix4 "w..."
        pix4 "ww.."
        pix4 "wwww"
        pix4 "wwww"
        pix4 "ww.."
        pix4 "w..."
        pix4 "w..."
        ; $5F: bottle, bottom left
        pix4 ".sss"
        pix4 ".sww"
        pix4 ".sss"
        pix4 ".sss"
        pix4 ".rrr"
        pix4 ".rrr"
        pix4 ".rrr"
        pix4 ".rrr"
        ; $60: bottle, bottom right
        pix4 "ss.."
        pix4 "ws.."
        pix4 "ss.."
        pix4 "ss.."
        pix4 "rr.."
        pix4 "rr.."
        pix4 "rr.."
        pix4 "rr.."
        ; $61: string of lights: the wire between two bulbs
        pix4 ".ww."
        pix4 "w..w"
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        pix4 "...."
        ; $62: a bulb in the second colour
        pix4 "...."
        pix4 "wwww"
        pix4 ".ww."
        pix4 ".rr."
        pix4 "rrrr"
        pix4 "rrrr"
        pix4 "rrrr"
        pix4 ".rr."
        ; $63: a bulb in the third colour (inverse: the fourth)
        pix4 "...."
        pix4 "wwww"
        pix4 ".ww."
        pix4 ".ss."
        pix4 "ssss"
        pix4 "ssss"
        pix4 "ssss"
        pix4 ".ss."
        ; $64: top of the snow on the ground
        pix4 ".ww."
        .repeat 7
        pix4 "wwww"
        .endrepeat
        ; $65: snow
        same8 "wwww"
GLYPHS  = (* - glyphs) / 8
        .assert GLYPHS <= 64, error, "too many characters"

; Columns that snow falls down on the roof. They keep clear of Santa's
; way down to the chimney.
snowcols:
        .byte 1, 3, 7, 11, 15, 16, 24, 23, 29, 33, 37, 38
SNOWCOLS = * - snowcols

; Where the stars go: row * 40 + column.
.macro  star    row, col
        .word   (row)*40 + (col)
.endmacro
starat: star 0, 5
        star 1, 13
        star 2, 9
        star 3, 27
        star 4, 13
        star 5, 31
        star 6, 25
        star 8, 5
        star 9, 35
        star 10, 26
STARS   = (* - starat) / 2

; The room, as runs of one character: row, column, character, count.
.macro  runat   picture, row, col, char, count
        .word   picture + (row)*40 + (col)
        .byte   char, count
.endmacro
.macro  run     row, col, char, count
        runat ROOM, row, col, char, count
.endmacro
; One row of a tree, hw characters either side of column mid.
.macro  treeat  picture, row, mid, hw
        runat picture, row, mid-(hw), $D6, 1
        .if (hw) > 1
        runat picture, row, mid+1-(hw), $D1, 2*(hw)-2
        .endif
        runat picture, row, mid-1+(hw), $D7, 1
.endmacro
.macro  tree    row, hw
        treeat ROOM, row, 15, hw
.endmacro

roomruns:
        .repeat 11, i           ; chimney breast, up through the ceiling
        run i, 2, $49, 6
        .endrepeat
        run 11, 1, $4A, 8       ; mantelpiece
        run 12, 1, $49, 8
        .repeat 6, i            ; fireplace: brick sides, dark opening
        run 13+i, 1, $49, 2
        run 13+i, 3, $51, 4
        run 13+i, 7, $49, 2
        .endrepeat
        .repeat 3, i            ; floor
        run 19+i, 0, $5C, 40
        .endrepeat

        run 4, 14, $5D, 1       ; the tree: star,
        run 4, 15, $5E, 1
        tree 5, 1               ; four tiers,
        tree 6, 2
        tree 7, 3
        tree 8, 2
        tree 9, 3
        tree 10, 4
        tree 11, 3
        tree 12, 4
        tree 13, 5
        tree 14, 3
        tree 15, 4
        tree 16, 5
        run 7, 14, $D8, 1       ; baubles,
        run 9, 16, $D9, 1
        run 10, 13, $D8, 1
        run 12, 15, $D9, 1
        run 13, 12, $D8, 1
        run 13, 17, $D8, 1
        run 15, 13, $D9, 1
        run 16, 16, $D8, 1
        run 16, 11, $D9, 1
        run 17, 14, $51, 2      ; and trunk
        run 18, 14, $51, 2

        run 15, 25, $5A, 6      ; the table
        .repeat 3, i
        run 16+i, 25, $5B, 1
        run 16+i, 30, $5B, 1
        .endrepeat

        run 2, 27, $52, 9       ; the window, with snow outside
        run 8, 27, $55, 9
        .repeat 5, i
        run 3+i, 27, $53, 1
        run 3+i, 35, $54, 1
        run 3+i, 29, $45+(i & 1), 1
        run 3+i, 32, $48-(i & 1), 1
        run 3+i, 34, $46-(i & 1), 1
        .endrepeat
        .byte 0, 0, 0, 0        ; end

; The closing card's scene: two small trees, three bottles, and snow.
.macro  smalltree mid
        runat CARDPIC, 0, mid-1, $5D, 1
        runat CARDPIC, 0, mid, $5E, 1
        treeat CARDPIC, 1, mid, 1
        treeat CARDPIC, 2, mid, 2
        treeat CARDPIC, 3, mid, 3
        treeat CARDPIC, 4, mid, 4
        runat CARDPIC, 2, mid-1, $D8, 1
        runat CARDPIC, 3, mid, $D9, 1
        runat CARDPIC, 4, mid-2, $D8, 1
        runat CARDPIC, 4, mid+1, $D8, 1
        runat CARDPIC, 5, mid-1, $51, 2
.endmacro
cardruns:
        smalltree 5
        smalltree 35
        .repeat 3, i            ; bottles
        runat CARDPIC, 3, 17+2*i, $4D, 1
        runat CARDPIC, 3, 18+2*i, $4E, 1
        runat CARDPIC, 4, 17+2*i, $4F, 1
        runat CARDPIC, 4, 18+2*i, $50, 1
        runat CARDPIC, 5, 17+2*i, $5F, 1
        runat CARDPIC, 5, 18+2*i, $60, 1
        .endrepeat
        .repeat 6, i            ; falling snow
        runat CARDPIC, i, 0, $47+(i & 1), 1
        runat CARDPIC, i, 10, $45+(i & 1), 1
        runat CARDPIC, i, 24, $46-(i & 1), 1
        runat CARDPIC, i, 30, $48-(i & 1), 1
        .endrepeat
        .repeat 2, i
        runat CARDPIC, i, 14, $48-(i & 1), 1
        runat CARDPIC, i, 18, $46-(i & 1), 1
        runat CARDPIC, i, 21, $47+(i & 1), 1
        runat CARDPIC, i, 27, $45+(i & 1), 1
        .endrepeat
        runat CARDPIC, 6, 0, $64, 40    ; the ground
        runat CARDPIC, 7, 0, $65, 40
        .byte 0, 0, 0, 0        ; end

; The string of lights: wire and bulb in turn, the bulbs in three colours.
lights: .repeat 20, i
        .byte $61
        .if i .mod 3 = 0
        .byte $62
        .elseif i .mod 3 = 1
        .byte $63
        .else
        .byte $E3
        .endif
        .endrepeat
bulbs:  .byte $48, $1C, $CA, $48, $1C   ; red, gold, green, and round again

; Background colour of each row: first the roof's 22 rows (17 of sky, the
; snowy roof top, four of shingles, whose gaps show it), then the room's
; (19 of wall, 3 of floor).
rowcol: .byte $90, $90, $90, $90, $92, $92, $92, $92
        .byte $94, $94, $94, $94, $96, $96, $96, $96, $96
        .byte $96
        .byte $00, $00, $00, $00
        .assert * - rowcol = ROWS, error, "one colour per roof row"
        .res 19, $94
        .res 3, $F6
        .assert * - rowcol = 2*ROWS, error, "one colour per room row"
        .byte $90, $90, $92, $92, $94, $94 ; the closing card's scene,
        .byte WHITE, WHITE      ;   its snow, and on down to the screen's edge
        .assert * - rowcol = CARDSC + 8, error, "one colour per card row"

; Display lists, one per scene. $80 added to an instruction asks for an
; interrupt at the end of that row. 192 scan lines in all.
.macro  dlist   picture
        .local  top
top:    .byte $70,$70,$70       ; 24 blank lines (top of every screen)
        .byte $C7               ; the text line: mode 7 + its address
        .addr BANNER
        .byte $C4               ; the picture: rows of mode 4
        .addr picture
        .res  ROWS-2, $84
        .byte $04
        .byte $41               ; wait for vertical blank, jump to the top
        .addr top
.endmacro
roofdl: dlist ROOF
roomdl: dlist ROOM

; The closing card: lights, text, logo strip, two lines of text, scene.
; 192 scan lines here too.
carddl: .byte $70,$70,$70       ; 24 blank lines (top of every screen)
        .byte $44               ; the string of lights (mode 4) + its address
        .addr LIGHTS
        .byte $70               ; 8 blank lines
        .byte $47               ; big text (mode 7)
        .addr cardhappy
        .byte $50               ; 6 blank lines
        .byte $06               ; small text (mode 6), from the next 20 bytes
        .byte $D0               ; 6 blank lines, and logodli
        .byte $4E               ; the logo: rows of mode E
        .addr LOGO
        .res  LOGOROWS-1, $0E
        .byte $50
        .byte $46
        .addr cardwhat
        .byte $30               ; 4 blank lines
        .byte $06
        .byte $90               ; 2 blank lines, and scenedli
        .byte $C4               ; the scene: rows of mode 4
        .addr CARDPIC
        .res  6, $84
        .byte $04
        .byte $41
        .addr carddl
        ; The video chip cannot follow a display list across a 1K line.
        .assert roofdl / $400 = (roomdl - 1) / $400, lderror, "roofdl crosses a 1K line"
        .assert roomdl / $400 = (carddl - 1) / $400, lderror, "roomdl crosses a 1K line"
        .assert carddl / $400 = (* - 1) / $400, lderror, "carddl crosses a 1K line"

; Screen codes for the text modes 6 and 7: ASCII - 32, top two bits the
; colour: $00 white, $40 red, $C0 green. On the closing card, above the
; logo $40, $80 and $C0 are the lights' colours; below it $C0 is salmon
; and $80 the brightest of the logo's three shades.
.macro  scr     str, colour
        .repeat .strlen(str), i
        .byte   (.strat(str, i) - 32) | colour
        .endrepeat
.endmacro

messages:
MSGEVE  = * - messages
        scr "   CHRISTMAS EVE    ", $00
MSGHO   = * - messages
        scr "     HO HO HO!      ", $40
MSGDOWN = * - messages
        scr "  DOWN THE CHIMNEY  ", $00
MSGHOT  = * - messages
        scr " HOT SAUCE", $40
        scr " DELIVERY!", $C0
MSGXMAS = * - messages
        scr "  MERRY", $40
        scr " CHRISTMAS!  ", $C0
MSGNIGHT = * - messages
        scr "TO ALL A GOOD NIGHT!", $C0
        .assert * - messages = 6*20, error, "messages are 20 characters"

; The logo strip (the copy at start takes 8 whole pages from here).
logo:   .incbin "barbaro.gr15"
        .assert * - logo = LOGOROWS*40, error, "logo strip size"

; The closing card's four lines of text.
cardhappy:                      ; each letter the colour of a bulb
        scr "   H", $40
        scr "A", $80
        scr "P", $C0
        scr "P", $40
        scr "Y", $80
        scr " H", $C0
        scr "O", $40
        scr "L", $80
        scr "I", $C0
        scr "D", $40
        scr "A", $80
        scr "Y", $C0
        scr "S", $40
        scr "   ", $00
        scr "        FROM        ", $00
cardwhat:
        scr "  CUBAN HOT SAUCE   ", $C0
cardurl:                        ; in the logo's own changing colour
        scr "  BARBAROMOJO.COM   ", $80
        .assert * - cardhappy = 80, error, "card lines are 20 characters"
        .assert cardhappy / $1000 = (* - 1) / $1000, lderror, "card text crosses a 4K line"

        .assert * <= PM, lderror, "program runs into the sprite memory"
