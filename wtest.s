	.word $1001
	*=$1001
prg	.word nextln
	.word 2005
	.byte $9e		; SYS
	.byte $30 + (start / 1000)
	.byte $30 + ((start - (start / 1000 * 1000)) / 100)
	.byte $30 + ((start - (start / 100 * 100)) / 10)
	.byte $30 + (start - (start / 10 * 10))
	.byte 0
nextln	.word 0
start	sei
	ldx #0
loopx	txa
loopa	sta $9801
	ldy $9801
	cpy $9801
	bne errory
	cmp $9801
	bne errorx
	adc #0			; C=1
	tax
	and #6
	beq loopx
	txa
	and #$f8
	adc #$8
	bpl loopa
done	cli
	rts

errory	sta $1e00
	sty $1e01
	cli
	rts

errorx	sta $1e03
	sty $1e04
	cli
	rts
