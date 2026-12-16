## What a player may do to the level, and who has the last word.

import Block from "block"
import Levels from "level"

CREATE = 1
DESTROY = 0

## A request to set a block: the mode says whether to create (1) or destroy (0), the block is ignored to destroy.
struct Edit
  x: Int
  y: Int
  z: Int
  mode: Int
  block: Int
end

## The level with the edit made, or the same level when it is refused. The position is inside the level. Layer 0 is
## the bedrock of the world: it never changes.
def apply(level: Levels.Level, edit: Edit) -> Levels.Level
  return level if edit.y == 0

  if edit.mode == CREATE and edit.block >= Block.FIRST_PLACEABLE and edit.block <= Block.LAST_PLACEABLE
    Levels.put(level, edit.x, edit.y, edit.z, edit.block)
  elsif edit.mode == DESTROY
    Levels.put(level, edit.x, edit.y, edit.z, Block.AIR)
  else
    level
  end
end
