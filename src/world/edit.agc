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

## The level with the edit made, or why it is refused. Layer 0 is the bedrock of the world: it never changes.
def apply(level: Levels.Level, edit: Edit) -> Result[Levels.Level]
  return error("outside the level") if not Levels.inside?(level, edit.x, edit.y, edit.z)
  return error("bottom layer") if edit.y == 0

  if edit.mode == CREATE
    create(level, edit)
  elsif edit.mode == DESTROY
    ok(Levels.put(level, edit.x, edit.y, edit.z, Block.AIR))
  else
    error("unknown mode")
  end
end

private

def create(level: Levels.Level, edit: Edit) -> Result[Levels.Level]
  return error("block not allowed") if edit.block < Block.FIRST_PLACEABLE or edit.block > Block.LAST_PLACEABLE

  ok(Levels.put(level, edit.x, edit.y, edit.z, edit.block))
end
