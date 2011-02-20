CC = gcc
CFLAGS = -O3 -Wall -std=c89 -D_BSD_SOURCE -pedantic
#CFLAGS = -g -Wall -std=c89 -D_BSD_SOURCE -pedantic

TARGET = makecart
PRGS = readme.prg flash4.prg flash4file.prg ramtest.prg
TARGETS = $(TARGET) $(CBM)

CBM = menu-s.bin $(PRGS)
SRCS = main.c readline.c crunch.c
OBJS = $(SRCS:.c=.o)

all: $(TARGETS)
clean:
	rm -f $(OBJS)
reallyclean: clean
	rm -f $(TARGETS)

.phony: all clean reallyclean depend
.SUFFIXES: .s .prg

$(TARGET): $(OBJS)
	$(CC) -o $@ $(OBJS)

main.o: crunch.h readline.h
readline.o: readline.h
crunch.o: crunch.h

menu-s.bin: menu.s $(PRGS) prg.txt makecart
	xa -o menu-s.bin menu.s
	./makecart menu-s.bin < prg.txt
menu4m.bin: menu.s filelist.txt makecart
	xa -o menu4m.bin menu.s
	./makecart menu4m.bin < filelist.txt
.s.prg:
	xa -o $@ $<
