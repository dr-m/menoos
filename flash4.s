flash	= $a000			; base address of the flash ROM (BLK5)
;bankreg	= $9800			; bank selection register
;cfgreg	= $9801			; configuration register (default value $40)
	;; b7 == 1 => I/O2 disabled until RESET
	;; b6 == 1 => ROM write protect (default)
	;; b5 == 1 => RAM at BLK5 (instead of ROM)
	;; b4 => 0=3k (RAM1-3), 1=8k (BLK1)
	;; b3 == 1 => master RAM enable
	;; b0 => A21

;;; the address lines A0 and A1 are swapped on the flash chip
f555	= flash + $556		; flash address $555
f2aa	= flash + $2a9		; flash address $2aa

pout	= $fb			; pointer to flash address (2 bytes)
pin	= $fd			; pointer to source address (2 bytes)

	.word $1201
	*=$1201
prg	.word nextln
	.word 2003
	.byte $9e		; SYS
	.byte $30 + (start / 1000)
	.byte $30 + ((start - (start / 1000 * 1000)) / 100)
	.byte $30 + ((start - (start / 100 * 100)) / 10)
	.byte $30 + (start - (start / 10 * 10))
	.byte 0
nextln	.word 0
start	sei
	lda #9
	sta $900f		; black screen with white border
	lda #$18
	sta cfgreg		; flash write enable, BLK1 enable
	jsr autoselect
	ldx flash		; read 0 (manufacturer id)
	cpx #1
	bne error
	jsr autoselect
	ldx flash+2		; read 1 (device id)
	cpx #$41
	bne error
	lda #$f0
	sta flash		; poke x, $f0 (reset from autoselect mode)
	jsr erase		; erase the chip
	lda #8
	sta $900f		; black screen with black border
	ldy #0
	jsr program		; program bank 0
	cli
	rts
errorrx tax
errorr	pla
	pla
error	stx $1000		; manufacturer or device id mismatch
	cli
	rts
	;; issue an autoselect command
autoselect
	lda #$f0
	sta flash		; poke x, $f0 (reset)
	ldy #$90		; $90 (autoselect)
	;; issue a command in .Y, trash .A
command	lda #$aa
	sta f555
	lda #$55
	sta f2aa
	sty f555		; poke $555, command
	rts
	;; erase the chip
erase	ldy #$80		; command (erase)
	jsr command
	ldy #$10		; parameter (erase chip)
	jsr command
epoll	lda flash		; poll the device until operation complete
	sta $1001		; store the result on the screen
	eor flash
	and #$44		; bits 2 and 6 ($44) toggling?
	eor #$44
	beq epoll		; yes, keep polling
	ldx flash
	cpx #$ff
	bne errorr
	rts

	;; program 8 kilobytes to bank .Y
program	ldx #0
	lda #>flash
	stx pout
	sta pout+1
	lda #<data
	sta pin
	lda #>data
	sta pin+1

prog	lda (pin,x)
	eor (pout,x)
	beq progok		; already programmed (skip)
	ldy #$a0
	jsr command		; command (write byte)
	lda (pin,x)
	sta (pout,x)		; cannot use post-indexed mode here
	ldy #0			; attempt to verify the data 256 times
ppoll	cmp (pout,x)
	beq progok
	dey
	bne ppoll
	beq errorrx		; verify error
progok	inc pin
	bne progi1
	inc pin+1
progi1	inc pout
	bne prog
	inc $1002		; progress counter
	inc pout+1
	bit pout+1
	bvc prog		; loop until $c000
	rts

	;; data to be programmed
data
#include "menu.s"
