## The flat generator and the spawn point.

import Block from "block"
import {Level} from "level"

DIRT_DEPTH = 3

struct Spawn
  x: Int
  y: Int
  z: Int
end

## Grass at half the height, dirt under it, stone under that, air above. The height is at least 2.
def generate(width: Int, height: Int, length: Int) -> Level
  grass_y = surface(height)
  rows: Map[Int, Bytes] = {}
  for y in 0...height
    row = (String.from_code(layer(y, grass_y)) * width).bytes
    for z in 0...length
      rows = rows.put(y * length + z, row)
    end
  end

  Level(width: width, height: height, length: length, rows: rows)
end

## The centre of the level, standing on the grass.
def spawn(level: Level) -> Spawn = Spawn(x: level.width / 2, y: surface(level.height) + 1, z: level.length / 2)

private

def surface(height: Int) -> Int = height / 2 - 1

def layer(y: Int, grass_y: Int) -> Int
  if y > grass_y
    0
  elsif y == grass_y
    Block.GRASS
  elsif y >= grass_y - DIRT_DEPTH
    Block.DIRT
  else
    Block.STONE
  end
end
