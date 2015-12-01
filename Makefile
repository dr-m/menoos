CC = gcc
CFLAGS = -O3 -Wall -std=c89 -D_BSD_SOURCE -pedantic
#CFLAGS = -g -Wall -std=c89 -D_BSD_SOURCE -pedantic

TARGET = makecart
TARGET_FLASH = flash4file
TARGET_FLASH_SRCS = flash4file.c
PRGS = readme.prg flash4file.prg ramtest.prg banktest.prg
TARGETS = $(TARGET) $(TARGET_FLASH) $(CBM)

CBM = ultimem512k-s.bin ultimem16m-s.bin $(PRGS)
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
.SUFFIXES: .s .prg .bin .img

$(TARGET): $(OBJS)
	$(CC) $(LDFLAGS) -o $@ $(OBJS)
$(TARGET_FLASH): $(TARGET_FLASH_OBJS)
	$(CC) $(LDFLAGS) -o $@ $(TARGET_FLASH_OBJS)

main.o: readline.h
readline.o: readline.h

ultimem512k-s.img: menu.prg $(PRGS) prg.txt $(TARGET)
	./$(TARGET) $< $@ 524288 < prg.txt
ultimem16m-s.img: menu.prg $(PRGS) prg.txt $(TARGET)
	./$(TARGET) $< $@ 16777216 < prg.txt

.img.bin: $(TARGET_FLASH)
	./$(TARGET_FLASH) $< $@
.s.prg:
	xa -o $@ $<

# You can adapt these rules yourself, for your own content. Try:
# make ultimem16m.bin
# xvic -ultimem ultimem16m.img
ultimem512k.img: menu.prg filelist.txt $(TARGET)
	./$(TARGET) $< $@ 524288 < filelist-small.txt
ultimem16m.img: menu.prg filelist.txt $(TARGET)
	./$(TARGET) $< $@ 16777216 < filelist.txt
