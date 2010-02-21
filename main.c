#include<stdio.h>
#include<string.h>
#include<stdlib.h>
#include<ctype.h>
#include"crunch.h"
#include"readline.h"

/* to do:
 * - rewrite the parser (define a formal grammar)
 * - "mkdir" function (optionally -p)
 *   - inherit the ".." text from the first entry of the root directory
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
/** cartridge image file */
static FILE* cart;
/** offset to cartridge image */
static long cartoffset;

/** Search for the first available location
 * @param addr	largest address found so far
 * @return	0 on success, name of failed library call on failure
 */
static const char*
searchLast (uint32_t addr)
{
  const char* s = 0;

  while (!s) {
    static struct menuent buf;
    if (fseek (cart, cartoffset + addr, SEEK_SET))
      s = "fseek";
    else if (1 != fread (&buf, sizeof buf, 1, cart))
      s = "fread";
    else {
      if (buf.next[0] == 0xff &&
	  buf.next[1] == 0xff &&
	  (buf.next[2] | 0xc0) == 0xff) {
	if (firstAddr < addr + sizeof buf)
	  firstAddr = addr + sizeof buf;
	break;
      }
      if ((buf.prev[2] & 0xc0) == mDirectory)
	s = searchLast (addr + sizeof buf);
      addr =
	(uint32_t) buf.next[0] |
	(uint32_t) buf.next[1] << 8 |
	(uint32_t) buf.next[2] << 16;
    }
  }
  return s;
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

  if (!(cart = fopen (name, "r+b"))) {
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

  firstAddr = menuFirst =
    (uint32_t) buf[cartoffset + 9] |
    (uint32_t) buf[cartoffset + 10] << 8 |
    (uint32_t) buf[cartoffset + 11] << 16;
  if (firstAddr >= lastAddr)
    goto unrecognized;

  s = searchLast (menuFirst);
  if (s) {
    fputs (name, stderr);
    fputs (": ", stderr);
    perror (s);
    fclose (cart);
    cart = 0;
  }

  return cart;
}

/** start and end address of the program */
static uint_fast16_t prgStart, prgEnd;
/** program buffer */
static uint8_t prgData[65536];
/** warp page of the program */
static uint_fast8_t prgWarp;
/** Flags for the "previous entry" pointer */
static enum prevflags prgPrevFlags;
/** Flags for the "next entry" pointer: type of memory expansion */
static enum nextflags prgNextFlags;

/** Close a menu entry (crunch the data)
 * @param ent	the menu item
 * @return	0 on success, nonzero on failure
 */
static int
closeEntry (struct menuent* ent)
{
  uint_fast16_t size = prgEnd - prgStart;
  const uint8_t* data = crunch (prgStart, prgWarp, prgData, &size);
  prgStart = prgEnd = 0;
  prgWarp = 0x80;
  if (!data)
    fputs ("crunch failed\n", stderr);
  else if (size > lastAddr - firstAddr - sizeof *ent)
    fputs ("no space left in image\n", stderr);
  else {
    ent->next[0] = firstAddr + size;
    ent->next[1] = (firstAddr + size) >> 8;
    ent->next[2] |= (firstAddr + size) >> 16;
    if (fseek (cart, cartoffset + firstAddr, SEEK_SET))
      perror ("fseek(closeEntry)");
    else if (sizeof *ent != fwrite (ent, 1, sizeof *ent, cart) ||
	     size != fwrite (data, 1, size, cart))
      perror ("fwrite(closeEntry)");
    else {
      firstAddr += size;
      return 0;
    }
  }
  return -1;
}

/** Add a file to a menu entry
 * @param name		name of the file
 * @param lineno	input line number for diagnostics
 * @param flags		file flags
 * @param ent		the menu entry
 * @return		ent on success, NULL on failure
 */
static struct menuent*
addFile (const char* name,
	 unsigned lineno,
	 struct menuent* ent)
{
  /** length of the block read */
  uint_fast16_t length;
  /** room for start address */
  uint8_t start[2];
  /** the file */
  FILE* f = fopen (name, "rb");
  if (!f) {
    fprintf (stderr, "%u: %s: ", lineno, name);
    perror ("fopen");
    return 0;
  }
  if (2 != fread (start, 1, sizeof start, f)) {
    fprintf (stderr, "%u: %s: ", lineno, name);
    perror ("fread(start)");
    fclose (f);
    return 0;
  }
  length = prgEnd - prgStart;
  length = fread (prgData + length, 1, (sizeof prgData) - length, f);
  if (!length || ferror (f)) {
    fclose (f);
    fprintf (stderr, "%u: %s: ", lineno, name);
    perror ("fread(data)");
    return 0;
  }

  fclose (f);

  if (!prgStart && !prgEnd) {
    /* first file */
    prgStart = start[0];
    prgStart |= start[1] << 8;

    if (prgStart == 0x401)
      prgNextFlags = m3k;
    else if (prgStart == 0x1001)
      prgNextFlags = m0k;
    else if (prgStart == 0x1201)
      prgNextFlags = m8k;
    else if (!(prgStart & 0xfff) &&
	     ((prgStart >= 0x2000 && prgStart < 0x8000) ||
	      (prgStart >= 0xa000 && prgStart < 0xc000)))
      prgPrevFlags |= mCartridge;
    else {
      fprintf (stderr, "%u: %s: unsupported start address 0x%04x\n",
	       lineno, name, prgStart);
      prgStart = 0;
      return 0;
    }

    prgEnd = length + prgStart;
    prgWarp = prgPrevFlags & mCartridge && prgEnd < 0x8000
      ? (prgEnd + 0xff) >> 8
      : 0x80;
    return ent;
  }
  else if ((!start[0] && start[1] == (uint8_t) 0xa0 &&
	    prgEnd == (uint_fast16_t) prgWarp << 8) ||
	   prgEnd == (((uint_fast16_t) start[1] << 8) | start[0])) {
    /* subsequent file */
    prgEnd += length;
    return ent;
  }
  else {
    fprintf (stderr,
	     "%u: %s: starts at 0x%04x, not 0x%04x\n",
	     lineno, name, ((uint_fast16_t) start[1] << 8) | start[0], prgEnd);
    prgStart = prgEnd = 0;
    return 0;
  }
}

/** Construct a menu name
 * @param str	name as a null-terminated character string
 * @param name	(output) the menu entry name
 */
static void
mkname (const char* str,
	octet_t* name)
{
  octet_t o = 0;
  unsigned i, j;
  for (i = 0, j = 0; i < sizeof (name_t) && *str && *str != '/'; str++) {
    octet_t c;
    switch (*str) {
    case '.': c = 0x1b; break;
    case '\'': c = 0x1c; break;
    case '(': c = 0x1d; break;
    case ')': c = 0x1e; break;
    case '-': c = 0x1f; break;
    default:
      c = *str & 0x1f;
    }
    if (j <= 3) {
      o <<= 5;
      o |= c;
      if ((j += 5) == 8) {
	j = 0;
	name[i++] = o;
	o = 0;
      }
    }
    else {
      o <<= 8 - j;
      o |= c >> (j - 3);
      name[i++] = o;
      o = c & ((1 << (j -= 3)) - 1);
    }
  }
  if (i < sizeof (name_t)) {
    name[i++] = o << (8 - j);
    while (i < sizeof (name_t))
      name[i++] = 0;
  }
}

/** Process a menu specification
 * @param file	the input stream
 */
static void
processFile (FILE* file)
{
  char* line;
  unsigned lineno;
  struct menuent menu;
  /** menu status */
  enum {
    /** closed: menu not being constructed */
    mClosed,
    /** created: menu given a name but not contents */
    mCreated,
    /** populated: menu given a name and (one) file */
    mPopulated
  } menuStatus = mClosed;

  memset (&menu, 0, sizeof menu);

  for (lineno = 1; (line = readline (file)); lineno++) {
    char* l = line;
    if (*l == '"') {
      char* name = l + 1;
      char* end = strchr (name, '"');
      if (end) {
	*end = 0;

	switch (menuStatus) {
	case mClosed:
	  break;
	case mCreated:
	  fprintf (stderr, "%u: predecessor of \"%s\" is empty\n",
		   lineno, name);
	  break;
	case mPopulated:
	  if (closeEntry (&menu))
	    fprintf (stderr, "%u: no space left in menu\n", lineno);
	  break;
	}

	mkname (name, menu.name);
	menuStatus = mCreated;

	l = end + 1;
	if (*l == '3')
	  prgNextFlags = m3k, l++;
	else if (*l == '8')
	  prgNextFlags = m8k, l++;
	else
	  prgNextFlags = 0;
	prgPrevFlags = 0;

	if (isspace (*l))
	  goto addFile;
      }
      else
	fprintf (stderr, "%u: unterminated '\"'\n", lineno);
    }
    else if (isspace (*l)) {
    addFile:
      while (isspace (*l))
	l++;
      if (*l) {
	switch (menuStatus) {
	case mClosed:
	  fprintf (stderr, "%u: no menu specified\n", lineno);
	  break;
	case mPopulated:
	  if (addFile (l, lineno, &menu) && !closeEntry (&menu))
	    menuStatus = mClosed;
	  else {
	    fprintf (stderr, "%u: no space left in menu\n", lineno);
	    free (line);
	    return;
	  }
	  break;
	case mCreated:
	  menuStatus = addFile (l, lineno, &menu) ? mPopulated : mClosed;
	  break;
	}
      }
      goto nextLine;
    }
    while (isspace (*l))
      l++;
    if (*l)
      fprintf (stderr, "%u: ignoring the rest of the line: %s\n",
	       lineno, l);
  nextLine:
    free (line);
  }
  switch (menuStatus) {
  case mClosed:
    break;
  case mPopulated:
    if (closeEntry (&menu))
      fprintf (stderr, "%u: no space left in menu\n", lineno);
    break;
  case mCreated:
    fprintf (stderr, "%u: last menu left open\n", lineno);
  }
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
    processFile (stdin);
    fclose (cart);
    return 0;
  }

  fclose (cart);
  return 2;
}
