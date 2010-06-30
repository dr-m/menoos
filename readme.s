;;; @file readme.s
;;; Instructions for the Vic Flash Plugin menu.s
;;; @author Marko Mäkelä (marko.makela@iki.fi)

;;; This file can be compiled with xa
;;; (Cross-Assembler 65xx V2.1.4h 12dec1998 (c) 1989-98 by A.Fachat)
;;; or xa (xa65) v2.3.5
;;; Written by Andre Fachat, Jolse Maginnis, David Weinehall and Cameron Kaiser

;;; Copyright © 2010 Marko Mäkelä (marko.makela@iki.fi)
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

	.word $1001
	*=$1001
prg	.word nextln
	.word 2010
	.byte $99,$22		; PRINT"
	.byte $93,$0e,"** ", $d6, "IC ", $c6, "LASH ", $d0, "LUGIN **"
	.byte "USING THE MENU",$0d
	.byte "STOP,3,8 EXIT TO BASIC"
	.byte "RETURN SELECT AN ENTRY"
	.byte "SHIFT+ HIDE THE EXP.",$0d,$0d
	.byte "CRSR,HOME,A-Z NAVIGATE"
	.byte $22,0
nextln	.word 0
