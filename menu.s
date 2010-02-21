;; to do => implement linked directory entries (with 24-bit addressing)

;;; @file menu.s
;;; Menu program for the Vic-MeMo
;;; @author Marko Mäkelä (msmakela@nic.funet.fi)
;;; The PuCrunch decompressor is based on code by Pasi Ojala (albert@cs.tut.fi)

;;; This file can be compiled with xa
;;; (Cross-Assembler 65xx V2.1.4h 12dec1998 (c) 1989-98 by A.Fachat)

;;; Copyright © 2001,2003 Marko Mäkelä (msmakela@nic.funet.fi)
;;; Copyright © 1997-2000 Pasi Ojala (albert@cs.tut.fi)
;;;
;;;     This program is free software; you can redistribute it and/or modify
;;;     it under the terms of the GNU General Public License as published by
;;;     the Free Software Foundation; either version 2 of the License, or
;;;     (at your option) any later version.
;;;
;;;     This program is distributed in the hope that it will be useful,
;;;     but WITHOUT ANY WARRANTY; without even the implied warranty of
;;;     MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;;;     GNU General Public License for more details.
;;;
;;;     You should have received a copy of the GNU General Public License
;;;     along with this program; if not, write to the Free Software
;;;     Foundation, Inc., 675 Mass Ave, Cambridge, MA 02139, USA.

MAXDIRSIZE	= 370	; maximum number of menu entries
cBg		= 8	; background colour
cBgS		= $f7	; background for selected entry
cFg		= 1	; foreground colour
cFgS		= 6	; foreground for selected entry

LZPOS	= $9e		; 2 ZeroPage temporaries
table	= $200		; RLE table

menupos	= $9e		; menu position, 16 bits (menutxt=top)
mout	= $d1		; pointer for writing menu characters
mbits	= $f7		; bit store for menu characters
mpos	= $f8		; displayed menu entry, 16 bits
menuend	= $fa		; last menu entry, 16 bits
scrend	= $fc		; end of screen memory for menu entries, 16 bits
pagesiz	= $fe		; page size in bytes is MENULINES / 2 * DIRENTSIZE

bankreg	= $9800	; ROM bank switching register (A20..A13, default value $00)
cfgreg	= $9801	; configuration register (default value $40)
	;; b7 == 1 => I/O2 disabled until RESET
	;; b6 == 1 => ROM write protect (default)
	;; b5 == 1 => RAM at BLK5 (instead of ROM)
	;; b4 => 0=3k (RAM1-3), 1=8k (BLK1)
	;; b3 == 1 => master RAM enable
	;; b0 => A21
cfg0k	= $60			; select 0k RAM
cfg3k	= $68			; select 3k RAM
cfg8k	= $78			; select 8k+ RAM
cfgdef	= $40			; default configuration

	.word $a000
*	= $a000
	.word reset	; RESET vector
	.word reset	; NMI vector
	.byte $41,$30,$c3,$c2,$cd; cartridge signature a0CBM
	.word menutxt	; vector to end-of-menu pointer

;;; PuCrunch decruncher code starts
block_stack
prgtype	= $f7
bitstr	= $f8
esc	= $f9
*	= $fa
block_stack_

OUTPOS = *+1		; ZP
putch	sta $aaaa	; ** parameter
	inc OUTPOS	; ZP
	bne putch0
	inc OUTPOS+1	; ZP
	pha
OUTWARP = *+1
	lda #0
	eor OUTPOS+1
	bne putch00
	lda #$a0
	sta OUTPOS+1
putch00	pla
putch0	dex
	rts

newesc	ldy esc		; remember the old code (top bits for escaped byte)
escB0	ldx #2		; ** PARAMETER	0..8
	jsr getchkf	; get & save the new escape code
	sta esc
	tya		; pre-set the bits
	; Fall through and get the rest of the bits.
noesc	ldx #6		; ** PARAMETER	8..0
	jsr getchkf
	jsr putch	; output the escaped/normal byte
	; Fall through and check the escape bits again
main	ldy #0		; Reset to a defined state
	tya		; A = 0
escB1	ldx #2		; ** PARAMETER	0..8
	jsr getchkf	; X = 0
	cmp esc
	bne noesc
	; Fall through to packed code

	jsr getval	; X = 0
	sta LZPOS	; xstore - save the length for a later time
	lsr		; cmp #1	; LEN == 2 ? (A is never 0)
	bne lz77	; LEN != 2	-> LZ77
	;tya		; A = 0

	jsr getbit	; X = 0
	bcc lz77_2	; A=0 -> LZPOS+1
	; e..e01
	jsr getbit	; X = 0
	bcc newesc	; e..e010
	; e..e011
	iny		; Y is 1 bigger than MSB loops
	jsr getval	; Y is 1, get len, X = 0
	sta LZPOS	; xstore - Save length LSB
mg1	cmp #64		; ** PARAMETER 63-64 -> C clear, 64-64 -> C set..
	bcc chrcode	; short RLE, get bytecode

longrle	ldx #2		; ** PARAMETER	111111xxxxxx
	jsr getbits	; get 3/2/1 more bits to get a full byte, X = 0
	sta LZPOS	; xstore - Save length LSB

	jsr getval	; length MSB, X = 0
	tay		; Y is 1 bigger than MSB loops

chrcode	jsr getval	; Byte Code, X = 0
	tax		; this is executed most of the time anyway
	lda table-1,x	; Saves one jump if done here (loses one txa)

	cpx #32		; 31-32 -> C clear, 32-32 -> C set..
	bcc dorle0	; 1..31, we got the right byte from the table

	; Ranks 32..64 (11111°xxxxx), get byte..
	txa		; get back the value (5 valid bits)
	ldx #3
	jsr getbits	; get 3 more bits to get a full byte, X = 0

dorle0	ldx LZPOS	; xstore - get length LSB
	inx		; adjust for cpx#$ff;bne -> bne
dorle	jsr putch	;+dex
	bne dorle	; xstore 0..255 -> 1..256
	dey
	bne dorle	; Y was 1 bigger than wanted originally
mainbeq	beq main	; reverse condition -> jump always

eof	ldx #0
	stx bankreg
	lda #$fe
	and cfgreg
	sta cfgreg
	rts

lz77	jsr getval	; X = 0
mg21	cmp #127	; ** PARAMETER	Clears carry (is maximum value)
	beq eof

	sbc #0		; C is clear -> subtract 1  (1..126 -> 0..125)
elzpb	ldx #0		; ** PARAMETER (more bits to get)
	jsr getchkf	; clears Carry, X = 0

lz77_2	sta LZPOS+1	; offset MSB
	ldx #8
	jsr getbits	; clears Carry, X = 0
	; Note, it is already eored in the compressor..
	;eor #255	; offset LSB 2's complement -1 (i.e. -X = ~X+1)
	adc OUTPOS	; -offset -1 + curpos (C is clear)
	ldx LZPOS	; xstore = LZLEN (read before it's overwritten)

	sta LZPOS
	lda OUTPOS+1
	sbc LZPOS+1	; takes C into account
	sta LZPOS+1	; copy X+1 number of chars from LZPOS to OUTPOS
	;ldy #0		; Y was 0 originally, we don't change it

	inx		; adjust for cpx#$ff;bne -> bne
lzloop	lda (LZPOS),y	; using abs,y is 3 bytes longer, only 1 cycle/byte faster
	iny		; Y does not wrap because X=0..255 and Y initially 0
	jsr putch	;+dex
	bne lzloop	; X loops, (256,1..255)
	beq mainbeq

getbit	asl bitstr
	bne gbend
getnew	pha
INPOS = *+1
	lda $aaaa	; ** PARAMETER
	;; xxxxxxxx 101yyyyy yyyyyyyy
	inc INPOS
	bne getnew0
	inc INPOS+1
	bit INPOS+1
	bvc getnew0	; bit 14 of address clear => below $c000
	pha
	lda #$a0	; reset the address to $a000
	sta INPOS+1
	pla
	inc bankreg	; increment the bank
	bne getnew0
	inc cfgreg	; toggle A21
getnew0	rol		; Shift out the next bit and
			; shift in C=1 (last bit marker)
	sta bitstr	; bitstr initial value = $80 == empty
	pla
gbend	rts

; getval => Gets a 'static huffman coded' value
; ** Scratches X, returns the value in A **
getval	inx		; X <- 1
	txa		; set the top bit (value is 1..255)
gv0	jsr getbit
	bcc getchk	; got 0-bit
	inx
mg	cpx #7		; ** PARAMETER unary code maximum length + 1
	bne gv0
	beq getchk	; inverse condition -> jump always

; getbits => Gets X bits from the stream
; ** Scratches X, returns the value in A **
getbits	jsr getbit
	rol
getchk	dex
getchkf	bne getbits
	clc
	rts
; the entry point
decrunch
	stx bankreg
	sta cfgreg
	jmp main		; branch always
block_stack_end
*	= block_stack_end - block_stack_ + block_stack

block_temp
*	= table+31
block_temp_
	;; read a byte from the compressed stream
getbyt
INBANK = *+1
	lda #0
	sta bankreg
;	lda INBANK1
;	sta cfgreg
	jsr getnew
	lda #0
	sta bankreg
	lda #cfgdef
	sta cfgreg
	lda bitstr
	ror
	rts
block_temp_end
*	= block_temp_end - block_temp_ + block_temp
;;; PuCrunch decruncher code ends

;;; Trampoline code for starting the decompressed program
block_reset
*	= $f8
block_reset_
	lda #cfgdef	; this is a parameter
	sta cfgreg	; change the memory configuration
	jmp $fd22	; jump to the RESET routine (may be modified)
block_reset_end
*	= block_reset_end - block_reset_ + block_reset

;;; Constants for the menu interface, for both PAL and NTSC
FIRST_LINE	= 28	; first visible raster line
FIRST_COLUMN_P	= 5	; leftmost visible screen coordinate, PAL
LAST_COLUMN_P	= 65	; leftmost right border coordinate that is not visible
LINES_P		= 312	; number of scanlines
LINECYCLES_P	= 71	; number of bus cycles per scanline

FIRST_COLUMN_N	= 1	; leftmost visible screen coordinate, NTSC
LAST_COLUMN_N	= 55	; leftmost right border coordinate that is not visible
LINES_N		= 261	; number of scanlines
LINECYCLES_N	= 65	; number of bus cycles per scanline

VIA_RELOAD_TIME	= 2	; reloading a VIA timer takes 2 bus clock cycles
TIMER_VALUE_P	= LINES_P * LINECYCLES_P - VIA_RELOAD_TIME
TIMER_VALUE_N	= LINES_N * LINECYCLES_N - VIA_RELOAD_TIME

MENULINES_P	= 31	; number of menu entries on the screen, PAL
MENULINES_N	= 29	; number of menu entries on the screen, NTSC
RASTERLINE_P	= (FIRST_LINE + LINES_P) / 4 - 2 * MENULINES_P + 4 * (MENULINES_P / 2) - 5
SCREENTOP_P	= (FIRST_LINE + LINES_P) / 4 - 2 * MENULINES_P
SCREENLEFT_P	= (LAST_COLUMN_P + FIRST_COLUMN_P) / 2 - 16

SCREENTOP_N	= (FIRST_LINE + LINES_N) / 4 - 2 * MENULINES_N
SCREENLEFT_N	= (LAST_COLUMN_N + FIRST_COLUMN_N) / 2 - 16
RASTERLINE_N	= (FIRST_LINE + LINES_N) / 4 - 2 * MENULINES_N + 4 * (MENULINES_N / 2) - 5

MENUSTART	= $1e00	; start of menu in screen memory
DIRENTSIZE	= 13	; bytes per packed directory entry
MENUEND_P	= MENULINES_P * 16 + MENUSTART
MENUEND_N	= MENULINES_N * 16 + MENUSTART

bend	= $2d		; end of basic program text
membot	= $282		; start page of BASIC RAM
memtop	= $284		; end page of BASIC RAM
screen	= $288		; start page of text matrix
repeat	= $28a		; key repeat ($80=repeat all keys)

casbuf	= $33c		; start of tape buffer
casvect	= $b2		; pointer to start of tape buffer

warmstt	= $c7ae		; BASIC warm start
creset	= $fd32		; continue the normal reset routine

;;; The entry point to the cartridge
reset
	;; clean up the VIA chips and the processor
	sei
	lda #$7f
	sta $913d	; disable VIA interrupts
	sta $913e	; acknowledge VIA interrupts
	lda #0
	sta $900e	; mute the audio
	sta $9002	; blank the screen (zero columns)
	ldx #$a
resvia	sta $9132,x
	dex
	bpl resvia
	stx $9123	; data direction register A (keyboard column scan)
	;; clean the memory
	txs
	cld
	inx
resmem	inx
	sta 0,x
	sta $100,x
	sta $200,x
	sta $300,x
	bne resmem
	ldx #<casbuf
	ldy #>casbuf
	stx casvect		; initialize the tape buffer pointer
	sty casvect+1

	;; check whether a key is pressed
	ldx $9120
	inx
	beq resmenu
	cpx #$ff
	beq res3k	; 3 kilobytes
	cpx #$80
	beq res8k	; 8+ kilobytes
	jmp boot0k
res3k	jmp boot3k
res8k	jmp boot8k
resmenu	;; no key pressed => go to the menu
	stx $9123	; initialize the lines for normal keyboard input
	dex
	stx $9122	; X=0

	;; initialize the screen output
	lda #cBg
	sta $900f	; black border and background
	sta $9000	; non-interlaced screen mode
	lda #$f0
	sta $9005	; screen memory at $1e00, uppercase characters

	lda #cFg	; initialize the colour memory
	inx		; X=$ff
rescol	inx
	sta $9600,x
	sta $9700,x
	bne rescol

	;; detect PAL/NTSC
	.(
waitnz	lda $9004		; wait for non-zero raster line
	beq waitnz
waitlast			; wait for last raster line
	lda $9004
	beq gotlast		; the raster counter wrapped around
	tay			; remember the raster line
	bne waitlast		; branch always

gotlast	cpy #(LINES_P - 1) / 2	; now y contains the maximum raster value
	beq tvpal
	cpy #(LINES_N - 1) / 2
	bne unknown
	jmp tvntsc
	;; unsupported video chip => display an error pattern
unknown	stx $900f
	sty $900f
	bne unknown
	.)

	;; video initialization
tvinit	sta $9003	; MENULINES lines of 8 pixels high characters
	stx $9001	; top screen line
	sty $9000	; left screen column

	jsr $ff8a	; initialize the KERNAL jump vectors
	lda #>MENUSTART
	sta screen
	lda #$80
	sta repeat
	jsr $e536	; initialize the KERNAL screen and keyboard variables

	;; determine the last menu position (to do)
	.(
	ldx #<menutxt
	lda #>menutxt
	stx menupos
	sta menupos+1	; set the menu position at the top
	stx menuend
	sta menuend+1	; initially, set the menu end at the beginning
loop	lda #$ff
	ldy #10
	cmp (menuend),y		; are all three "next" bytes $ff?
	bne notlast
	iny
	cmp (menuend),y
	bne notlast
	iny
	cmp (menuend),y
	beq last		; yes, this is the last entry
notlast	lda menuend		; no, go to next menu
	adc #DIRENTSIZE-1
	sta menuend
	tax
	lda menuend+1
	adc #0
	sta menuend+1
	cpx #<menulst
	sbc #>menulst
	bcc loop		; loop until the end of the menu area

last	jsr display
	.)

	lda #$90
	sta $9002	; 16 characters per line, screen address $1e00
	lda #$40
	sta $912b	; enable Timer A free run on VIA 1
	rts

	;; PAL mode
tvpal	lda #MENULINES_P * 2
	ldx #SCREENTOP_P
	ldy #SCREENLEFT_P
	jsr tvinit

	lda #MENULINES_P / 2 * DIRENTSIZE
	sta pagesiz
	lda #<MENUEND_P
	sta scrend
	lda #>MENUEND_P
	sta scrend+1
	lda #<irqp		; set the raster IRQ routine pointer
	sta $314
	lda #>irqp
	sta $315

	.(
	ldx #16			; colourise the selection line
	lda #cFgS
colour	dex
	sta MENULINES_P / 2 * 16 + $9600,x
	bne colour
	.)
	;; synchronise with the screen
	.(
	ldx #RASTERLINE_P
init	cpx $9004
	beq init
	.)
	.(
coarse	cpx $9004
	bne coarse
	.)
	.(
	ldy #9
	bit $24
fine	lda $9003
	bit $24
	ldx #8
	nop
	nop
	nop
delay	dex
	bne delay
#if (*/256) - (delay/256)
#echo "error: page boundary crossed, timing affected"
#endif
	cmp $9003
	beq * + 2
	dey
	bne fine
#if (*/256) - (fine/256)
#echo "error: page boundary crossed, timing affected"
#endif
	.)

	lda #<TIMER_VALUE_P
	ldx #>TIMER_VALUE_P
	ldy #3
	dey
	bne * - 1
	beq tvstart

	;; NTSC mode
tvntsc	lda #MENULINES_N * 2
	ldx #SCREENTOP_N
	ldy #SCREENLEFT_N
	jsr tvinit

	lda #MENULINES_N / 2 * DIRENTSIZE
	sta pagesiz
	lda #<MENUEND_N
	sta scrend
	lda #>MENUEND_N
	sta scrend+1
	lda #<irqn		; set the raster IRQ routine pointer
	sta $314
	lda #>irqn
	sta $315

	.(
	ldx #16			; colourise the selection line
	lda #cFgS
colour	dex
	sta MENULINES_N / 2 * 16 + $9600,x
	bne colour
	.)
	;; synchronise with the screen
	.(
	ldx #RASTERLINE_N
init	cpx $9004
	beq init
	.)
	.(
coarse	cpx $9004
	bne coarse
	.)
	.(
	ldy #9
	bit $24
fine	ldx $9003
	txa
	bit $24
	bit $24
	ldx #8
delay	dex
	bne delay
#if (*/256) - (delay/256)
#echo "error: page boundary crossed, timing affected"
#endif
	cmp $9003
	beq * + 2
	dey
	bne fine
#if (*/256) - (fine/256)
#echo "error: page boundary crossed, timing affected"
#endif
	.)

	lda #<TIMER_VALUE_N
	ldx #>TIMER_VALUE_N

tvstart	sta $9126	; load the timer low byte latch
	stx $9125	; start Timer A

	lda #$c0
	sta $912e	; enable Timer A underflow interrupts
	cli

	;; main loop
update	jsr display
	.(
getchar	jsr $ffe4
	beq getchar
	tax
	cpx #$13
	bne nohome
	;; home => move to the beginning of the list
home	lda #<menutxt
	sta menupos
	lda #>menutxt
	sta menupos+1
	bne update	; branch always
nohome	cpx #$93
	bne noend
	;; clr => move to the end of the list
end	lda menuend
	sbc #DIRENTSIZE	; C=1
	sta menupos
	lda menuend+1
	sbc #0
	sta menupos+1
	bne update	; branch always
noend	lda menupos
	cpx #$11
	bne nodown
	;; down => move down by one entry
	adc #DIRENTSIZE-1	; C=1
down	sta menupos
	bcc dhi
	inc menupos+1
dhi	cmp menuend
	lda menupos+1
	sbc menuend+1
	bcc update
bcsend	bcs end		; branch always
nodown	cpx #$1d
	bne nonext
	;; right => next page
	clc
	adc pagesiz
	jmp down	; branch always
nonext	cpx #$91
	bne noup
	;; up => move up by one entry
	sbc #DIRENTSIZE		; C=1
up	sta menupos
	bcs uhi
	dec menupos+1
uhi	cmp #<menutxt
	lda menupos+1
	sbc #>menutxt
bcchome	bcc home
	bcs update	; branch always
noup	cpx #$9d
	bne noprev
	;; left => previous page
	sbc pagesiz
	jmp up
noprev	cpx #$0d
	bne nogo
	;; return => start the game
	jmp launch

nogo	ldy #0
	txa
	asl
	asl
	asl
	sta mpos	; 5 bits of character code
	cpx #$41
	bcc noch
	cpx #$5b
	bcc lch
	cpx #$c1
	bcc noch
	cpx #$db
	bcc uch
noch	cpx #$3
	beq boot0k	; stop => reset to unexpanded VIC-20
	cpx #$33
	beq boot3k	; 3 => reset to 3k expanded VIC-20
	cpx #$38
	beq boot8k	; 8 => reset to 8k+ expanded VIC-20
	jmp getchar
	;; lower-case character => move down until entry starts with char
	;; if at end, move to beginning
lch	ldx menupos
chd	txa		; go down
	clc
	adc #DIRENTSIZE
	sta menupos
	bcc nchd
	inc menupos+1
nchd	ldx menupos
	lda menupos+1
	cpx menuend
	sbc menuend+1
	bcs bcsend
chdc	lda (menupos),y		; compare against the character pressed
	and #$f8
	cmp mpos
	bne chd
	jmp update
	;; upper-case character => move up until entry starts with char
uch	ldx menupos
chu	txa		; go up
	sec
	sbc #DIRENTSIZE
	sta menupos
	bcs nchu
	dec menupos+1
nchu	ldx menupos
	lda menupos+1
	cpx #<menutxt
	sbc #>menutxt
	bcc bcchome
chuc	lda (menupos),y
	and #$f8
	cmp mpos
	bne chu
	jmp update
	.)

	;; select the memory configuration
	;; (also set b7 (I/O disable) in the final version)
	;; (I/O disable,) ROM write protect, BLK5 RAM
boot0k	ldy #cfg0k	; also RAM disable
	.byte $2c
boot3k	ldy #cfg3k	; also RAM enable, RAM[1-3] select
	.byte $2c
boot8k	ldy #cfg8k	; also RAM enable, BLK1 select
	jsr cpreset
	sty block_reset_+1
	lda #$1e	; A => screen at $1e00
	ldx #$10	; X => BASIC at $1000
	cpy #cfg0k	; cf. boot0k
	beq bexp0k
	cpy #cfg3k	; cf. boot3k
	beq bexp3k
	;; expanded 8k+
	txa		; A => screen at $1000
	ldx #$12	; X => BASIC at $1200
	ldy #$80	; Y => BASIC ends at $8000
	bne bptrset	; branch always
bexp3k	;; expanded 3k
	ldx #$04	; X => BASIC at $0400
bexp0k	tay		; Y => BASIC ends at $1e00
bptrset	sta screen
	stx membot
	sty memtop
	ldx #<creset
	lda #>creset
	jmp ijmp

	;; display the menu, centered at the current entry (menupos)
display	ldx #<MENUSTART
	ldy #>MENUSTART
	stx mout
	sty mout+1
	lda menupos
	sec
	sbc pagesiz
	sta mpos
	lda menupos+1
	sbc #0
	sta mpos+1
nextln	ldx mpos
	tay
	cpx #<menutxt
	sbc #>menutxt
	bcc blank
	cpx menuend
	tya
	sbc menuend+1
	bcs blank
	ldy #0
	sty mbits
nextch	jsr getmch
	ldx #0
	sta (mout,x)
	inc mout
	lda mout
	and #$0f
	bne nextch
	lda mout
	bne advln
	inc mout+1
	bne advln	; branch always
blank	ldy #16		; draw a blank line
	lda #$20
blloop	dey
	sta (mout),y
	bne blloop
	clc
	lda mout
	adc #16
	sta mout
	tax
	lda mout+1
	adc #0
	sta mout+1
	txa
advln	cmp scrend
	lda mout+1
	sbc scrend+1
	bcs dispdon
	lda mpos
	adc #DIRENTSIZE	; C=0
	sta mpos
	lda mpos+1
	adc #0
	sta mpos+1
	bne nextln	; branch always
dispdon	rts

	;; get a character from the menu entry
	;; destroys X, needs Y, returns character in A
getmch	ldx #5		; 5 bits per byte
	lda #0
getmch0	asl mbits
	bne getmch1
	pha
	lda (mpos),y
	iny
	sec
	rol
	sta mbits
	pla
getmch1	rol
	dex
	bne getmch0
	tax
	bne nospc
	lda #$20		; zero is mapped to space
	rts
nospc	cpx #27			; 1..26 are A..Z
	bcc gotmch
	lda charmap-27,x	; map special characters
gotmch	rts
charmap	.byte ".", "'", "(", ")", "-"

irqp	;; PAL IRQ handler
	lda $9124	; get the Timer A value
	sec		; (42 to 49 cycles delay at this stage)
	sbc #<TIMER_VALUE_P - 49 + VIA_RELOAD_TIME
	ldx #LINECYCLES_P * 8 / 5
	bne irqgen
irqn	lda $9124	; get the Timer A value
	sec		; (42 to 49 cycles delay at this stage)
	sbc #<TIMER_VALUE_N - 49 + VIA_RELOAD_TIME
	ldx #LINECYCLES_N * 8 / 5
irqgen	;; Generic IRQ routine (X=delay to wait between changing colours)
	cmp #8	; are we more than 7 cycles ahead of time?
	bcc save8
	pha	; yes, spend 8 extra cycles
	pla
	and #7	; and reset the high bit
save8	cmp #4
	bcc save4
	bit $24	; waste 4 cycles
	and #3
save4	cmp #2	; spend the rest of the cycles
	bcs *+2
	bcs *+2
	lsr
	bcs *+2
	;; now it has taken a fixed amount of cycles since the IRQ event
	lda #cBgS
	sta $900f
	lda #cBg
	dex
	bne *-1
	sta $900f
	;; return to main program
	jsr $ff9f	; read keyboard
	pla
	tay
	pla
	tax
	pla
	rti

	;; Uncrunch and launch the current program (in menupos)
launch
	sei
	;; Copy the auxiliary code in place
	.(
	ldx #block_temp_end-block_temp_
loop	lda block_temp-1,x
	sta block_temp_-1,x
	dex
	bne loop
	.)
	stx $9002	; blank the screen (zero columns)
	lda #$7f
	sta $913d	; disable VIA interrupts
	sta $913e	; acknowledge VIA interrupts

	ldx #block_stack_end-block_stack_
	.(
loop	lda block_stack-1,x
	sta !block_stack_-1,x	; prohibit zero page addressing
	dex
	bne loop
	.)

	;; Set the start address of the compressed data
	ldy #DIRENTSIZE-1
	lda (menupos),y
	sta INBANK
	dey
	lda (menupos),y
	sta prgtype
	and #$1f
	ora #$a0
	sta INPOS+1
	dey
	lda (menupos),y
	sta INPOS

	jsr getbyt
	sta OUTWARP	; end address high of first output block
	jsr getbyt
	sta esc		; starting escape

	jsr getbyt	; read startAddr
	sta OUTPOS
	jsr getbyt
	sta OUTPOS+1
	jsr getbyt	; read # of escape bits
	sta escB0+1
	sta escB1+1
	lda #8		; C=1 after getbyt
	sbc escB1+1
	sta noesc+1	; 8-escBits

	jsr getbyt
	sta mg+1	; maxGamma + 1
	lda #9		; C=1 after getbyt
	sbc mg+1	; 8 - maxGamma == (8 + 1) - (maxGamma + 1)
	sta longrle+1
	jsr getbyt
	sta mg1+1	; (1<<maxGamma)
	asl
	clc
	sbc #0
	sta mg21+1	; (2<<maxGamma) - 1
	jsr getbyt
	sta elzpb+1

	jsr getbyt	; rleUsed
	ldx #0
	tay
	.(
rleinit	beq norle	; Y == 0 ?
	jsr getbyt
	sta table,x	; initialize the RLE table
	inx
	dey
	bne rleinit
norle	lda #$80
	.)
	sta bitstr
	lda prgtype	; read the program type code
	and #$60	; b7=cartridge, b6..b5 says 0x20=3k, 0x40=8k, 0x60=0k
	cmp #$40
	beq use8k
	bcc use3k
use0k	lda #cfg0k	; also RAM disable
	.byte $2c
use3k	lda #cfg3k	; also RAM enable, RAM[1-3] select
	.byte $2c
use8k	lda #cfg8k	; also RAM enable, BLK[1-3] select
	pha
	ldx INBANK
	jsr decrunch	; decrunch
	jsr cpreset
	pla
	sta block_reset_+1
	bit prgtype
	bmi invoke
	;; not an auto-start cartridge
	lda OUTPOS
	sta bend	; copy the end address
	lda OUTPOS+1
	sta bend+1
	ldy block_reset_+1
	lda #$1e	; A => screen at $1e00
	ldx #$10	; X => BASIC at $1000
	cpy #cfg0k	; cf. use0k
	beq lexp0k
	cpy #cfg3k	; cf. use3k
	beq lexp3k
	;; expanded 8k+
	txa		; A => screen at $1000
	ldx #$12	; X => BASIC at $1200
	ldy #$80	; Y => BASIC ends at $8000
	bne lptrset	; branch always
lexp3k	;; expanded 3k
	ldx #$04	; X => BASIC at $0400
lexp0k	tay		; Y => BASIC ends at $1e00
lptrset	sta screen
	stx membot
	sty memtop

	jsr $ff8a	; initialize the KERNAL jump vectors
	jsr $fdf9	; initialize the I/O chips
	jsr $e518	; initialize the screen
	cli
	jsr $e45b	; initialize jump vectors for BASIC
	jsr $e3a4	; initialize zero page for BASIC
	lda $2b
	ldy $2c
	jsr $c408	; check memory overlap
	jsr $c659	; CLR
	ldx #<warmstt
	lda #>warmstt
ijmp	stx block_reset_end-2
	sta block_reset_end-1
invoke	jmp block_reset_

	;; copy the RESET code and restore normal key repeat
cpreset	ldx #block_reset_end-block_reset_
	.(
loop	lda block_reset-1,x
	sta block_reset_-1,x
	dex
	bne loop
	.)
	stx repeat		; restore normal key repeat
	rts

	;; the first entry of the root directory follows
	.word menulst
menutxt	.dsb DIRENTSIZE * MAXDIRSIZE, $ff
menulst
