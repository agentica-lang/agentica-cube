import World from "../../../src/world/world"
import {hex} from "../../support/hex"

def column(height: Int) -> Bytes = World.blocks(World.generate(1, height, 1))

def test_the_ground_has_grass_on_top_dirt_under_it_and_stone_below() -> Result[Void]
  try Test.eq(column(10), hex("01 03 03 03 02 00 00 00 00 00"))
  try Test.eq(column(9), hex("03 03 03 02 00 00 00 00 00"))
  try Test.eq(column(8), hex("03 03 03 02 00 00 00 00"))
  try Test.eq(column(6), hex("03 03 02 00 00 00"))
  try Test.eq(column(4), hex("03 02 00 00"))
  Test.eq(column(2), hex("02 00"))
end

def test_the_blocks_go_x_fastest_then_z_then_y() -> Result[Void]
  level = World.generate(2, 4, 3)
  try Test.eq(World.blocks(level), hex("03" * 6 + "02" * 6 + "00" * 12))
  try Test.eq(level.rows.size, 12)
  Test.eq(level.rows.get(3).unwrap!, hex("02 02"))
end

def test_the_blocks_of_the_default_level_are_one_per_position() -> Result[Void]
  level = World.generate(256, 64, 256)
  try Test.eq(World.blocks(level).length, 256 * 64 * 256)
  Test.eq(level.rows.get(31 * 256 + 255).unwrap!, hex("02" * 256))
end

def test_the_order_of_a_level_that_is_not_flat() -> Result[Void]
  rows = {0: hex("01 02"), 1: hex("03 04"), 2: hex("05 06"), 3: hex("07 08"), 4: hex("09 0a"), 5: hex("0b 0c")}
  level = World.Level(width: 2, height: 2, length: 3, rows: rows)
  blocks = World.blocks(level)
  # (x, y, z) is at (y * length + z) * width + x
  try Test.eq(blocks[0], 1)
  try Test.eq(blocks[(0 * 3 + 2) * 2 + 1], 6)
  try Test.eq(blocks[(1 * 3 + 0) * 2 + 0], 7)
  Test.eq(blocks[(1 * 3 + 2) * 2 + 1], 12)
end

def test_the_spawn_is_the_middle_of_the_level_on_the_grass() -> Result[Void]
  try Test.eq(World.spawn(World.generate(256, 64, 256)), World.Spawn(x: 128, y: 32, z: 128))
  Test.eq(World.spawn(World.generate(5, 10, 7)), World.Spawn(x: 2, y: 5, z: 3))
end
