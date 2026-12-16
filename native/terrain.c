/* The binding of the terrain module: one level of ClassiCube's generator as bytes. The generator keeps its state in
   globals, so only one call may run at a time. */
#include "agentica_native.h"
#include "classicube/Generator.h"

static an_term classic(an_env *env, int argc, const an_term *argv) {
  int64_t numbers[4];
  (void)argc;
  for (int i = 0; i < 4; i++)
    if (!an_get_int(env, argv[i], &numbers[i])) return an_badarg(env, i);

  Gen_Start(&NotchyGen, (int)numbers[0], (int)numbers[1], (int)numbers[2], (int)numbers[3]);
  if (Gen_OutOfMemory) {
    Gen_OutOfMemory = 0;
    free(Gen_Blocks);
    return an_raise(env, "not enough memory to generate the terrain");
  }

  an_term blocks = an_bytes(env, (const char *)Gen_Blocks, World.Volume);
  free(Gen_Blocks);
  return blocks;
}

static const an_function functions[] = {{"classic", "(Int, Int, Int, Int) -> Bytes", classic, AN_DIRTY}};

AN_MODULE("terrain", functions, NULL)
