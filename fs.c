#include<stdio.h>
#include<string.h>
#include<stdlib.h>
#include<ctype.h>
#include"crunch.h"
#include"readline.h"

/* to do:
 * - rewrite the parser (define a formal grammar)
 * - "mkdir" function (optionally -p)
 * - "chdir" function (complain if no such directory)
 * - "creat" function (directory as parameter)
 * - "validate" function
 *   - check that s->next->prev == s
 *   - each directory should start with a "parent" entry (prev==0x7fffff)
 * - interface to Vic-20:
 *   - read n bytes at 24-bit address
 *   - write n bytes at 24-bit address
 */

typedef uint_fast32_t addr_t;
typedef uint_fast16_t word_t;
typedef uint_fast8_t byte_t;
typedef uint8_t octet_t;

/** Flags for the "previous entry" pointer */
enum prevflags
{
  mDirectory = 0x40, mCartridge = 0x80, mBASIC = 0xc0
};
/** Flags for the "next entry" pointer: type of memory expansion */
enum nextflags
{
  m0k = 0xc0, m8k = 0x80, m3k = 0x40
};

/** The name part of a menu entry */
typedef octet_t name_t[10];

/** Menu entry */
struct menuent
{
  /** Previous entry */
  octet_t prev[3];
  /** Next entry */
  octet_t next[3];
  /** Entry text */
  name_t name;
};

/** address of first menu entry */
static uint32_t menuFirst;
/** first and last available byte on cartridge */
static uint32_t firstAddr, lastAddr = 1 << 22;
/** cartridge image name */
static const char* cartname;
/** cartridge image file */
static FILE* cart;
/** offset to cartridge image */
static long cartoffset;

/** validate the directory structure and find first available entry
 * @param addr		start of directory
 * @param parent	start of parent directory
 * @return		zero on failure, address of the entry on success
 */
static int
validate (uint32_t addr, uint32_t parent)
{
  struct menuent menu[2];
  uint32_t prev, start = addr;
  if (fseek (cart, cartoffset + addr, SEEK_SET)) {
    fputs (cartname, stderr);
    perror (": fseek");
    return 1;
  }
  if (1 != fread (menu, sizeof menu, 1, cart)) {
    fputs (cartname, stderr);
    perror (": fread");
    return 2;
  }
  if (menu[0].prev[0] != 0xff ||
      menu[0].prev[1] != 0xff ||
      menu[0].prev[2] != 0x7f) {
    fprintf (stderr, "%s (0x%06x): first file is not a subdirectory\n",
	     cartname, addr);
    return 3;
  }

  prev =
    (uint32_t) menu[1].prev[0] |
    (uint32_t) menu[1].prev[1] << 8 |
    (uint32_t) menu[1].prev[2] << 16;
  if (prev != addr) {
    fprintf (stderr,
	     "%s (0x%06x): expected parent directory (0x%06x != 0x%06x)\n",
	     cartname, addr, prev, parent);
    return 3;
  }

  for (;;) {
    uint32_t next;
    prev = addr;
    next =
      (uint32_t) menu[0].next[0] |
      (uint32_t) menu[0].next[1] << 8 |
      (uint32_t) menu[0].next[2] << 16;
    if ((next | 0xc00000) == 0xffffff)
      break;
    addr = next & 0x3fffff;
    if (fseek (cart, cartoffset + addr, SEEK_SET)) {
      fputs (cartname, stderr);
      perror (": fseek");
      return 1;
    }
    if (1 != fread (menu, sizeof menu, 1, cart)) {
      fputs (cartname, stderr);
      if (feof (cart))
	fputs (": end of file\n", stderr);
      else
	perror (": fread");
      return 2;
    }

    next =
      (uint32_t) menu[0].prev[0] |
      (uint32_t) menu[0].prev[1] << 8 |
      (uint32_t) menu[0].prev[2] << 16;
    if ((next ^ prev) & 0x3fffff) {
      fprintf (stderr,
	       "%s (0x%06x): incorrect previous link (0x%06x != 0x%06x)\n",
	       cartname, start, next, prev);
      return 3;
    }

    if ((menu[0].prev[2] & 0xc0) == mDirectory) {
      next =
	(uint32_t) menu[1].prev[0] |
	(uint32_t) menu[1].prev[1] << 8 |
	(uint32_t) menu[1].prev[2] << 16;
      if (validate (next, start))
	return 4;
    }
    else if (!((menu[0].prev[2] | menu[0].next[2]) & 0xc0))
      fprintf (stderr,
	       "%s (0x%06x): unknown entry type\n",
	       cartname, addr);
  }

  return 0;
}

/** Open a cartridge image
 * @param name	image file name
 * @return	the cartridge file pointer (or NULL if failed)
 */
static FILE*
openCartridge (const char* name)
{
  uint8_t buf[14];
  /** auto-start signature */
  static const unsigned char a0CBM[5] = { 0x41, 0x30, 0xc3, 0xc2, 0xcd };
  const char* s;

  if (!(cart = fopen (cartname = name, "r+b"))) {
    fputs (name, stderr);
    perror (": fopen");
    return 0;
  }

  if (sizeof buf != fread (buf, 1, sizeof buf, cart)) {
    fputs (name, stderr);
    perror (": fread");
    fclose (cart);
    return cart = 0;
  }

  if (!memcmp (buf + 6, a0CBM, 5))
    cartoffset = 2;
  else if (!memcmp (buf + 4, a0CBM, 5))
    cartoffset = 0;
  else {
  unrecognized:
    fputs (name, stderr);
    fputs (": not recognized as a cartridge image\n", stderr);
    fclose (cart);
    return cart = 0;
  }

  if (buf[cartoffset + 1] < 0xa0 ||
      buf[cartoffset + 1] > 0xbf ||
      buf[cartoffset + 3] < 0xa0)
    goto unrecognized;

  menuFirst =
    (uint32_t) buf[cartoffset + 9] |
    (uint32_t) buf[cartoffset + 10] << 8 |
    (uint32_t) buf[cartoffset + 11] << 16;
  if (firstAddr >= lastAddr)
    goto unrecognized;

  if (validate (firstAddr, firstAddr)) {
    fclose (cart);
    return cart = 0;
  }

  return cart;
}

/** The main program
 * @param argc	number of command-line arguments
 * @param argv	the command line arguments
 */
int
main (int argc, char** argv)
{
  if (argc != 2) {
    fputs ("usage: ", stderr);
    fputs (*argv, stderr);
    fputs (" cart.bin < cartlist.txt\n", stderr);
    return 1;
  }

  if (openCartridge (argv[1])) {
    if (cart) fclose (cart);
    return 0;
  }

  if (cart) fclose (cart);
  return 2;
}
