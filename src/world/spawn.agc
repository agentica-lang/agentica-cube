## Where a player first stands.

import Block from "block"
import Levels from "level"

struct Spawn
  x: Int
  y: Int
  z: Int
end

## The centre of the level, on the first place above the highest block of its column that is not air: over the water
## when that is water, and at the height of the level when the column is full.
def spawn(level: Levels.Level) -> Spawn
  x = level.width / 2
  z = level.length / 2
  y = level.height
  while y > 0 and Levels.get(level, x, y - 1, z) == Block.AIR
    y = y - 1
  end

  Spawn(x: x, y: y, z: z)
end
