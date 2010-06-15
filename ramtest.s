	.word $1001
	*=$1001
prg	.word nextln
	.word 2010
	.byte $9e		; SYS
	.byte $30 + (start / 1000)
	.byte $30 + ((start - (start / 1000 * 1000)) / 100)
	.byte $30 + ((start - (start / 100 * 100)) / 10)
	.byte $30 + (start - (start / 10 * 10))
	.byte 0
nextln	.word 0

bankreg	= $9800	; ROM bank switching register (A20..A13, default value $00)
cfgreg	= $9801	; configuration register (default value $40)
	;; b7 == 1 => I/O2 disabled until RESET
	;; b6 == 1 => BLK5 write protect (default)
	;; b5 == 1 => RAM at BLK5 (instead of ROM)
	;; b4 => 0=3k (RAM1-3), 1=8k (BLK1)
	;; b3 == 1 => master RAM enable (BLK2,BLK3 is always enabled)
	;; b0 => A21
cfg0k	= $60			; select 0k RAM
cfg3k	= $68			; select 3k RAM
cfg8k	= $78			; select 8k+ RAM
bankdef	= $00			; default Flash ROM bank
cfgdef	= $40			; default configuration

strout	= $cb1e			; output a NUL-terminated string
chrout	= $ffd2			; output a character
#define printmsg(x) lda#<x:ldy#>x:jsr strout

ram123	= $0400			; 3k RAM
blk1	= $2000			; 8k RAM
blk23	= $4000			; 16k RAM, always enabled
blk5	= $a000			; 8k RAM or ROM

dst	= $fd

start	sei
	lda cfgreg
	sta defcfg
	lda #cfg8k
	sta cfgreg
	;; copy a 127-byte array to the memory (32768 = 258 * 127 + 2)
	lda #>blk1
	ldy #0
	sty dst
	sta dst+1
copy1	ldx #1
copy	lda pattern-1,x
	sta (dst),y
	iny
	bne dstok
	inc dst+1
	bpl dstok
	bmi last8k
dstok	inx
	bpl copy
	bmi copy1
last8k	lda #>blk5
	sta dst+1
copy2	lda pattern-1,x
	sta (dst),y
	iny
	bne dstok2
	inc dst+1
	bit dst+1
	bvs copy_done		; $c000 reached
dstok2	inx
	bpl copy2
	ldx #1
	bne copy2		; branch always

copy_done
	ldy #0			; compare RAM1-3 to BLK1
	lda #4
	sta cmphi1
	lda #$24
	sta cmphi2
	ldx #cfg8k
cmploop	lda #cfg3k
	sta cfgreg
cmphi1	= *+2
	lda $400,y
	stx cfgreg
cmphi2	= *+2
	cmp $2400,y
	bne cmpfail
	iny
	bne cmploop
	inc cmphi1
	inc cmphi2
	lda cmphi1
	and #$f
	bne cmploop
	beq exit
cmpfail	tya
	pha
	lda cmphi1
	lsr
	lsr
	clc
	adc #$30
	sta ram123_fail1
	printmsg(ram123_fail)
	lda cmphi1
	jsr hex2
	pla
	jsr hex2
	lda #$0d
	jsr chrout
	;; TODO => verify at random addresses
	;;; TODO => random number generation, bank selection, pattern address calculation, verify multiple sequential addresses if feasible
exit
defcfg	= *+1
	lda #cfgdef
	sta cfgreg
	cli
	rts

	;; print two hexadecimal digits in .A
hex2
	tax
	lsr
	lsr
	lsr
	lsr
	jsr hex1
	txa
	;; print one hexadecimal digit in .A
hex1
	and #$f
	ora #$30
	cmp #$3a
	bcc doprint
	adc #$41-$3a-1
doprint
	jmp chrout

;; 127 bytes of test data
pattern	.byte $01,$02,$03,$04,$05,$06,$07,$08,$09,$0a,$0b,$0c,$0d,$0e,$0f,$10
	.byte $aa,$55,$cc,$33,$11,$22,$44,$88,$33,$66,$cc,$99,$00,$ff,$c3,$3c
	.byte $03,$1c,$2a,$35,$40,$5f,$61,$7e,$82,$9d,$a3,$bc,$c4,$db,$e5,$fa
	.byte $10,$20,$30,$40,$50,$60,$70,$80,$90,$a0,$b0,$c0,$d0,$e0,$f0,$01
	.byte $30,$c1,$a2,$53,$04,$f5,$16,$e7,$28,$d9,$3a,$cb,$4c,$bd,$5e,$af
	.byte $c0,$ff,$ee,$de,$ad,$be,$ef,$c0,$de,$b1,$de,$37,$73,$f0,$0f,$09
	.byte $b1,$40,$23,$a2,$85,$74,$97,$66,$a9,$38,$db,$4c,$cd,$35,$df,$2e
	.byte $ef,$df,$cf,$bf,$af,$9f,$8f,$7f,$6f,$5f,$4f,$3f,$2f,$1f,$0f
ram123_fail
ram123_fail1 = *+3
	.byte "RAM1<>BLK1 AT ", 0
