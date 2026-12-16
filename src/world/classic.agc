## The classic generator: hills, caves, ore, water, lava, beaches, flowers and trees, from a seed.

import {Level} from "level"

## The level of this size that ClassiCube's generator makes of a seed of 32 bits: the same seed and size, the same
## level.
def generate(seed: Int, width: Int, height: Int, length: Int) -> Level
  blocks = classic(seed, width, height, length)
  rows: Map[Int, Bytes] = {}
  for number in 0...(height * length)
    rows = rows.put(number, blocks.slice(number * width, width))
  end

  Level(width: width, height: height, length: length, rows: rows)
end

private

# The C generator keeps its state in globals: one call at a time. The server makes one level, at start.
extern module "terrain"
  compute def classic(seed: Int, width: Int, height: Int, length: Int) -> Bytes
end
