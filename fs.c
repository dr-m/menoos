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
 * - "allocate" function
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
typedef octet_t name_t[16];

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

/** Subdirectory entry */
struct subdirent
{
  /** Menu entry */
  struct menuent menu;
  /** Start of directory */
  octet_t dir[3];
};

/** address of first menu entry */
static addr_t menuFirst;
/** first and last available byte on cartridge */
static addr_t firstAddr, lastAddr = 1 << 22;
/** cartridge image name */
static const char* cartname;
/** cartridge image file */
static FILE* cart;
/** offset to cartridge image */
static long cartoffset;

/** read the image
 * @param addr	address to read at
 * @param buf	buffer for reading
 * @param size	number of bytes to read
 * @return	zero on success, nonzero on failure
 */
static int
read_image (addr_t addr, void* buf, size_t size)
{
  if (fseek (cart, cartoffset + addr, SEEK_SET)) {
    fputs (cartname, stderr);
    perror (": fseek");
    return 1;
  }
  if (1 != fread (buf, size, 1, cart)) {
    fputs (cartname, stderr);
    if (feof (cart))
      fputs (": end of file\n", stderr);
    else
      perror (": fread");
    return 2;
  }
  return 0;
}

/** decode an address from octets
 * @param octets	the octets
 * @return		the decoded address
 */
static addr_t
get_addr (const octet_t* octets)
{
  return
    ((addr_t) octets[0] |
     (addr_t) octets[1] << 8 |
     (addr_t) octets[2] << 16) & 0x3fffff;
}

/** search for a file in the directory
 * @param addr		start of parent directory
 * @param name		directory name
 * @return		zero on failure, start of the menu entry on success
 */
static addr_t
search_directory (addr_t addr, const name_t* name)
{
  struct menuent menu;

  while (addr != 0x3fffff) {
    if (read_image (addr, &menu, sizeof menu))
      return 0; /* address probably out of bounds */

    if (!memcmp (menu.name, name, sizeof menu.name))
      return addr;

    addr = get_addr (menu.next);
  }

  return 0; /* not found */
}

/** create a subdirectory
 * @param addr		start of parent directory
 * @param name		directory name
 * @return		zero on failure, start of the directory on success
 */
static addr_t
make_directory (addr_t addr, const name_t* name)
{
  struct menuent menu;

  if (addr == 0x3fffff)
    return 0;

  for (;;) {
    addr_t next;

    if (read_image (addr, &menu, sizeof menu))
      return 0; /* address probably out of bounds */

    if (!memcmp (menu.name, name, sizeof menu.name))
      return addr;

    next = get_addr (menu.next);

    if (next == 0x3fffff) {
      /* allocate space for the subdirectory and the menu at the same time */
      next = alloc_bytes (sizeof (struct subdirent) + sizeof (struct menuent));
      menu.next = next; /* todo */
      return next;
    }

    addr = next;
  }
}

/** validate the directory structure and find first available entry
 * @param addr		start of directory
 * @param parent	start of parent directory
 * @return		zero on success, nonzero on failure
 */
static int
validate (addr_t addr, addr_t parent)
{
  struct menuent menu[2];
  addr_t prev, start = addr;
  if (read_image (addr, menu, sizeof menu))
    return 1;
  if (menu[0].prev[0] != 0xff ||
      menu[0].prev[1] != 0xff ||
      menu[0].prev[2] != 0x7f) {
    fprintf (stderr, "%s (0x%06x): first file is not a subdirectory\n",
	     cartname, addr);
    return 2;
  }

  prev = get_addr (menu[1].prev);
  if (prev != addr) {
    fprintf (stderr,
	     "%s (0x%06x): expected parent directory (0x%06x != 0x%06x)\n",
	     cartname, addr, prev, parent);
    return 3;
  }

  for (;;) {
    addr_t next;
    prev = addr;
    next = get_addr (menu[0].next);
    if (next == 0x3fffff)
      break;
    addr = next;
    if (read_image (addr, menu, sizeof menu))
      return 2;

    next = get_addr (menu[0].prev);
    if (next != prev) {
      fprintf (stderr,
	       "%s (0x%06x): incorrect previous link (0x%06x != 0x%06x)\n",
	       cartname, start, next, prev);
      return 3;
    }

    if ((menu[0].prev[2] & 0xc0) == mDirectory) {
      next = get_addr (menu[1].prev);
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

  menuFirst = get_addr (&buf[cartoffset + 9]);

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
