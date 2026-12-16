/* The random numbers are copied from ClassiCube src/ExtMath.c (Copyright (c) 2014 - 2024, UnknownShadow200, BSD
   3-clause, see license.txt): the same seed must give the same level. The rest is written for this project. */
#include "Generator.h"

struct W World;
int Gen_OutOfMemory;
struct GameVersion Game_Version = { 9 };

void World_SetDimensions(int width, int height, int length) {
	World = (struct W){
		width, height, length, width - 1, height - 1, length - 1, width * length, width * height * length, 0,
	};
}

void* TempMem_Alloc(int size) {
	static char buffer[1 << 16];
	return size <= (int)sizeof buffer ? buffer : NULL;
}

/* Grows a list that starts in a fixed buffer, as ClassiCube's own does. */
void Utils_Resize(void** buffer, int* capacity, unsigned size, int default_capacity, int grow_by) {
	int old_capacity = *capacity;
	*capacity += grow_by;
	if (old_capacity <= default_capacity) {
		void* grown = Mem_Alloc(*capacity, size, "initing array");
		Mem_Copy(grown, *buffer, (size_t)old_capacity * size);
		*buffer = grown;
	} else {
		*buffer = Mem_Realloc(*buffer, *capacity, size, "resizing array");
	}
}

#define RND_VALUE (0x5DEECE66DULL)
#define RND_MASK ((1ULL << 48) - 1)

void Random_Seed(RNGState* seed, int seedInit) {
	*seed = (seedInit ^ RND_VALUE) & RND_MASK;
}

int Random_Next(RNGState* seed, int n) {
	cc_int64 raw;
	int bits, val;

	if ((n & -n) == n) { /* i.e., n is a power of 2 */
		*seed = (*seed * RND_VALUE + 0xBLL) & RND_MASK;
		raw   = (cc_int64)(*seed >> (48 - 31));
		return (int)((n * raw) >> 31);
	}

	do {
		*seed = (*seed * RND_VALUE + 0xBLL) & RND_MASK;
		bits  = (int)(*seed >> (48 - 31));
		val   = bits % n;
	} while (bits - val + (n - 1) < 0);
	return val;
}

float Random_Float(RNGState* seed) {
	int raw;

	*seed = (*seed * RND_VALUE + 0xBLL) & RND_MASK;
	raw   = (int)(*seed >> (48 - 24));
	return raw / ((float)(1 << 24));
}
