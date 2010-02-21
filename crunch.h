#include<inttypes.h>

/** Crunch a program
 * @param start		start address of the program
 * @param warp		warp page of the program
 * @param src		the input buffer
 * @param size		(input/output) size of the buffer
 * @return		the output buffer (NULL on failure)
 */
const uint8_t*
crunch (uint_fast16_t start,
	uint_fast8_t warp,
	const uint8_t* src,
	uint_fast16_t* size);
