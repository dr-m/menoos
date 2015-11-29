CC = gcc
CFLAGS = -O3 -Wall -std=c89 -D_BSD_SOURCE -pedantic
#CFLAGS = -g -Wall -std=c89 -D_BSD_SOURCE -pedantic

TARGET = makecart
TARGET_FLASH = flash4file
TARGET_FLASH_SRCS = flash4file.c
PRGS = readme.prg flash4file.prg ramtest.prg banktest.prg
TARGETS = $(TARGET) $(TARGET_FLASH) $(CBM)

CBM = menu-s.bin flash-s.bin $(PRGS)
SRCS = makecart.c readline.c
OBJS = $(SRCS:.c=.o)
TARGET_FLASH_OBJS = $(TARGET_FLASH_SRCS:.c=.o)
ALLOBJS = $(OBJS) $(TARGET_FLASH_OBJS)

all: $(TARGETS)
clean:
	rm -f $(ALLOBJS)
reallyclean: clean
	rm -f $(TARGETS)

.phony: all clean reallyclean depend
.SUFFIXES: .s .prg

$(TARGET): $(OBJS)
	$(CC) $(LDFLAGS) -o $@ $(OBJS)
$(TARGET_FLASH): $(TARGET_FLASH_OBJS)
	$(CC) $(LDFLAGS) -o $@ $(TARGET_FLASH_OBJS)

main.o: readline.h
readline.o: readline.h

menu0.bin: menu.s
	xa -DN_64K_PAGES=256 -o $@ $<

menu-s.bin: menu0.bin $(PRGS) prg.txt $(TARGET)
	cp $< $@
	./$(TARGET) $@ < prg.txt
flash-s.bin: menu-s.bin $(TARGET_FLASH)
	./$(TARGET_FLASH) $< $@

menu16m.bin: menu0.bin filelist.txt $(TARGET)
	cp $< $@
	./$(TARGET) $@ < filelist.txt
flash16m.bin: menu16m.bin $(TARGET_FLASH)
	./$(TARGET_FLASH) $< $@

menu512k.bin: menu.s filelist-small.txt $(TARGET)
	xa -DN_64K_PAGES=8 -o $@ $<
	./$(TARGET) $@ < filelist-small.txt
flash512k.bin: menu512k.bin $(TARGET_FLASH)
	./$(TARGET_FLASH) $< $@

.s.prg:
	xa -o $@ $<
