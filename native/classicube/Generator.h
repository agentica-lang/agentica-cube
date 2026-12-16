/* What ClassiCube's Generator.c needs from the rest of the game, as a header of this project: the types, the size of
   the level being made and a few helpers. Written for this project; see README.md. */
#pragma once
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#define CC_BEGIN_HEADER
#define CC_END_HEADER
#define CC_BUILD_MAXSTACK 0
#define CC_INLINE inline
#define true 1
#define false 0
#define max(a, b) ((a) > (b) ? (a) : (b))
#define min(a, b) ((a) < (b) ? (a) : (b))
#define MATH_PI 3.1415926535897931f
#define FACE_COUNT 6
#define TREE_MAX_COUNT 96

typedef uint8_t cc_uint8;
typedef int16_t cc_int16;
typedef uint32_t cc_uint32;
typedef int64_t cc_int64;
typedef uint64_t cc_uint64;
typedef uint8_t cc_bool;
typedef uint8_t BlockRaw;
typedef uint64_t RNGState;
typedef struct { int x, y, z; } IVec3;

/* The level being made. Version 0023 is the one that has the flowers, mushrooms and trees. */
struct W { int Width, Height, Length, MaxX, MaxY, MaxZ, OneY, Volume, Seed; };
extern struct W World;
enum { VERSION_0023 = 1 };
struct GameVersion { int Version; };
extern struct GameVersion Game_Version;
#define World_Pack(x, y, z) (((y) * World.Length + (z)) * World.Width + (x))
#define World_Contains(x, y, z) \
	((unsigned)(x) < (unsigned)World.Width && (unsigned)(y) < (unsigned)World.Height && (unsigned)(z) < (unsigned)World.Length)
#define World_ContainsXZ(x, z) ((unsigned)(x) < (unsigned)World.Width && (unsigned)(z) < (unsigned)World.Length)
void World_SetDimensions(int width, int height, int length);
#define World_NewMap() ((void)0)

/* The generator runs to its end inside Gen_Start, in the calling thread. Out of memory is told by a flag. */
extern int Gen_OutOfMemory;
#define Window_ShowDialog(title, text) (Gen_OutOfMemory = 1)
#define GeneratingScreen_Show() ((void)0)
#define Thread_Run(handle, run, stack, name) ((void)(handle), (void)(stack), (void)(name), (run)())
#define Thread_Detach(handle) ((void)(handle))

#define Math_AbsI abs
#define Math_SinF(x) ((float)sin(x))
#define Math_CosF(x) ((float)cos(x))
#define Math_Floor(x) ((int)floorf(x))
#define Mem_Set memset
#define Mem_Free free
/* Planting mushrooms in a low level reads and may write up to 4 layers above the blocks. The blocks are made with
   room for them, zeroed (air), and the caller keeps the first Volume bytes. */
#define Mem_TryAlloc(count, size) calloc((size_t)(count) * (size) + 5 * (size_t)World.OneY, 1)
#define Mem_Alloc(count, size, purpose) malloc((size_t)(count) * (size))
#define Mem_Realloc(buffer, count, size, purpose) realloc((buffer), (size_t)(count) * (size))
#define Mem_Copy memcpy
void* TempMem_Alloc(int size);
void Utils_Resize(void** buffer, int* capacity, unsigned size, int default_capacity, int grow_by);

void Random_Seed(RNGState* state, int seed);
int Random_Next(RNGState* state, int n);
float Random_Float(RNGState* state);
#define Random_Range(state, low, high) ((low) + Random_Next((state), (high) - (low)))

struct MapGenerator { cc_bool (*Prepare)(int seed); void (*Generate)(void); };
extern const struct MapGenerator NotchyGen;
extern BlockRaw* Gen_Blocks;
void Gen_Start(const struct MapGenerator* gen, int seed, int width, int height, int length);

cc_bool TreeGen_CanGrow(int x, int y, int z, int h);
int TreeGen_Grow(int x, int y, int z, int h, IVec3* coords, BlockRaw* blocks);
extern BlockRaw* Tree_Blocks;
extern RNGState* Tree_Rnd;
