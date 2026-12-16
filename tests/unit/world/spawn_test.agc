import World from "../../../src/world/world"
import {hex} from "../../support/hex"

# A level one block wide and deep: the blocks of its only column, from the bottom.
def column(blocks: List[Int]) -> World.Level
  rows: Map[Int, Bytes] = {}
  for y in 0...blocks.length
    rows = rows.put(y, Bytes.from_list([blocks[y]]).unwrap!)
  end

  World.Level(width: 1, height: blocks.length, length: 1, rows: rows)
end

def spawn_height(blocks: List[Int]) -> Int = World.spawn(column(blocks)).y

def test_the_spawn_of_the_flat_level_is_the_middle_on_the_grass() -> Result[Void]
  try Test.eq(World.spawn(World.generate(World.Generator.Flat, 256, 64, 256)), World.Spawn(x: 128, y: 32, z: 128))
  Test.eq(World.spawn(World.generate(World.Generator.Flat, 5, 10, 7)), World.Spawn(x: 2, y: 5, z: 3))
end

def test_the_spawn_is_above_the_highest_block_that_is_not_air() -> Result[Void]
  try Test.eq(spawn_height([1, 3, 3, 2, 0, 0]), 4)
  try Test.eq(spawn_height([1, 3, 2, 0, 0, 0]), 3)
  Test.eq(spawn_height([2, 0, 0, 0, 0, 0]), 1)
end

def test_air_under_the_surface_does_not_lower_the_spawn() -> Result[Void]
  try Test.eq(spawn_height([1, 0, 0, 1, 0, 0]), 4)
  Test.eq(spawn_height([1, 0, 18, 0, 0, 0]), 3)
end

def test_the_spawn_over_water_is_over_the_water() -> Result[Void]
  try Test.eq(spawn_height([1, 3, 9, 9, 0, 0]), 4)
  Test.eq(spawn_height([1, 1, 11, 0, 0, 0]), 3)
end

def test_the_spawn_of_a_column_full_to_the_top_is_at_the_height_of_the_level() -> Result[Void]
  try Test.eq(spawn_height([1, 1, 1, 1]), 4)
  Test.eq(spawn_height([1, 1, 1, 0, 1]), 5)
end

def test_the_spawn_is_in_the_middle_column_of_the_level() -> Result[Void]
  rows = {0: hex("01 00 01"), 1: hex("00 01 00")}
  level = World.Level(width: 3, height: 2, length: 1, rows: rows)
  Test.eq(World.spawn(level), World.Spawn(x: 1, y: 2, z: 0))
end
