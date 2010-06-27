CC = gcc
CFLAGS = -O3 -Wall -std=c89 -D_BSD_SOURCE -pedantic
#CFLAGS = -g -Wall -std=c89 -D_BSD_SOURCE -pedantic

TARGET = makecart
CBM = menu.bin flash4.prg ramtest.prg
SRCS = main.c readline.c crunch.c
OBJS = $(SRCS:.c=.o)

all: $(TARGET) $(CBM)
clean:
	rm -f $(OBJS)
reallyclean: clean
	rm -f $(TARGET)

.phony: all clean reallyclean depend

$(TARGET): $(OBJS)
	$(CC) -o $@ $(OBJS)

main.o: crunch.h readline.h
readline.o: readline.h
crunch.o: crunch.h

menu.bin: menu.s
	xa -o menu.bin menu.s
flash4.prg: flash4.s
	xa -o flash4.prg flash4.s
ramtest.prg: ramtest.s
	xa -o ramtest.prg ramtest.s
