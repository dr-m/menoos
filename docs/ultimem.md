# UltiMem Hardware Features

The RAM expansion type can be selected programmatically.  Flash or RAM
can be mapped at any of the expansion areas: `RAM[123]` (`$0400-$0fff`),
`BLK1` (`$2000-$3fff`), `BLK2` (`$4000-$5fff`), `BLK3` (`$6000-$7fff`),
`BLK5` (`$a000-$bfff`), `I/O2` (`$9800-$9bff`), `I/O3` (`$9c00-$9fff`).
For each block, there are four possible settings: unmapped, RAM,
write-protected RAM, and flash.

[The register file](../ultimem_regs.s) is mapped at `$9ff0-$9fff`.
For maximum compatibility, the register file can be hidden until a
hardware reset or a special re-enabling sequence by writing a special
value to a register.

There are two push-button switches and one LED attached to one
register.  The third switch on the cartridge (the rightmost one when
viewed from the front of the keyboard) is a reset button.  Holding the
middle button while pressing the right button (reset) will unmap the
flash from memory, which is useful if a non-working image was written.
