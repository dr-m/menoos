CC = gcc
CFLAGS = -O9 -Wall -ansi -pedantic
#CFLAGS = -g -Wall -ansi -pedantic

TARGET = makecart
SRCS = main.c readline.c crunch.c
OBJS = $(SRCS:.c=.o)

all: $(TARGET)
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
