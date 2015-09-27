CC = gcc
CFLAGS = -O3 -Wall -std=c89 -D_BSD_SOURCE -pedantic
#CFLAGS = -g -Wall -std=c89 -D_BSD_SOURCE -pedantic

TARGET = makecart
TARGET_FLASH = flash4file
TARGET_FLASH_SRCS = flash4file.c
PRGS = readme.prg flash4.prg flash4file.prg ramtest.prg banktest.prg
TARGETS = $(TARGET) $(TARGET_FLASH) $(CBM)

CBM = menu-s.bin flash-s.bin flash4-s.prg $(PRGS)
SRCS = makecart.c readline.c crunch.c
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
	$(CC) -o $@ $(OBJS)
$(TARGET_FLASH): $(TARGET_FLASH_OBJS)
	$(CC) -o $@ $(TARGET_FLASH_OBJS)

main.o: crunch.h readline.h
readline.o: readline.h
crunch.o: crunch.h

menu-s.bin: menu.s $(PRGS) prg.txt $(TARGET)
	xa -o menu-s.bin menu.s
	./$(TARGET) menu-s.bin < prg.txt
flash-s.bin: menu-s.bin $(TARGET_FLASH)
	./$(TARGET_FLASH) menu-s.bin flash-s.bin
flash4-s.prg: flash4.prg flash-s.bin
	head -c -1 flash4.prg|cat - flash-s.bin > flash4-s.prg

menu4m.bin: menu.s filelist.txt $(TARGET)
	xa -o menu4m.bin menu.s
	./$(TARGET) menu4m.bin < filelist.txt
flash4m.bin: menu4m.bin $(TARGET_FLASH)
	./$(TARGET_FLASH) menu4m.bin flash4m.bin

.s.prg:
	xa -o $@ $<
