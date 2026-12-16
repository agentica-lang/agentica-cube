# Code of ClassiCube

`Generator.c`, `BlockID.h` and the random numbers of `support.c` are code of
[ClassiCube](https://github.com/ClassiCube/ClassiCube), copyright (c) 2014 - 2024 UnknownShadow200, under the BSD
3-clause licence of `license.txt`. They are from commit `47cca1b`, files `src/Generator.c`, `src/BlockID.h` and
`src/ExtMath.c`.

Changed:

- `Generator.c`: a notice on top, and the includes of the other files of the game (`ExtMath.h`, `Funcs.h`,
  `Platform.h`, `World.h`, `Utils.h`, `Game.h`, `Screens.h`, `Window.h`) are removed, because `Generator.h` gives what
  the generator uses of them. Nothing else.
- `BlockID.h`: the include of `Core.h` is removed; `Generator.h` defines what that header gives.
- `support.c`: `Random_Seed`, `Random_Next` and `Random_Float` are copied from `ExtMath.c`. `Utils_Resize` follows the
  one of `Utils.c`. The rest is written for this project.
- `Generator.h` is written for this project. It runs the generator in the calling thread and shows no dialog when
  memory is refused, which a level of at most 16 MiB does not meet. Mushrooms in a low level read up to 4 layers above
  the blocks, which ClassiCube's own allocation does not allow for; the blocks are allocated with room for them. The
  sine and cosine are those of the C library.

The same seed and size give the same blocks as a build of ClassiCube's own `Generator.c` and `ExtMath.c` on Linux.
