# Installing a Flash ROM image on the Vic-20

Copy the files `flash4file.prg` and `ultimem8m.bin` to a storage
medium that is accessible from a Vic-20 that is equipped with the
UltiMem, such as the [SD2IEC](https://www.c64-wiki.com/wiki/SD2IEC).
Start the Vic-20 in unexpanded memory configuration.

## Enabling a Fastloader

Because `flash4file`.prg uses the KERNAL file routines for loading the
data, it is slow.  The good news is that fastloaders should work.  If
your storage device implements the JiffyDOS protocol but your Vic-20
is not equipped with JiffyDOS, you can load an external fastloader
prior to loading and starting `flash4file.prg`.  The SJLOAD-20 release
07 comes in two precompiled variants, both residing in extended
memory.  Because the UltiMem starts up in unexpanded configuration by
default, you will have to change the memory configuration first:

```
LOAD"ULTIMEM.PRG",8,1
RUN
```

Press `f5` and `f7`, then

```
LOAD"SJLOAD$B0.PRG",8,1
NEW
SYS45056
```

Alternatively, press `f5`, `4`, and `f7`, then
```
LOAD"SJLOAD$04.PRG",8,1
SYS1024
```

Now that the fastloader is installed, you can proceed to the next step.

## Installation from a File

Load the loader:
```
LOAD"FLASH4FILE.PRG",8,1
LIST
```

You should see one line of BASIC CODE:
```
2016 SYS4130"ULTIMEM.BIN",00:::::
```

Invoke the program by typing the SYS statement.  The first parameter
is the image file name, and the second one is the device number (0 to
use the last accessed device).  You can also edit this line in place
(avoid changing the length of the line!) and type RUN.
```
SYS4130"ULTIMEM8M.BIN",8
```

The UltiMem LED will flash while the operation is in progress.  You
may want to turn off the screen.  Even with SJLOAD-20 and SD2IEC, it
may take 30 to 60 minutes to program the entire 8MiB flash.
