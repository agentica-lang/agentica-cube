import Classic from "../../../src/world/classic"
import World from "../../../src/world/world"

# The sha256 of the blocks of ClassiCube's own Generator.c, built apart from the project, at each seed and size. They
# are those of x86-64 with glibc: another libm may round a sine differently.
def digest(level: World.Level) -> String = OpenSSL.Digest.hexencode(OpenSSL.Digest.sha256(World.blocks(level)))

def made(seed: Int, width: Int, height: Int, length: Int) -> String
  digest(Classic.generate(seed, width, height, length))
end

def test_seed_1_at_64_40_48() -> Result[Void]
  Test.eq(made(1, 64, 40, 48), "69ff5f2808c637c35a59b1587e9d9c7a45f8e15239ab260800c352bd80b913b9")
end

def test_seed_0_at_33_64_17() -> Result[Void]
  Test.eq(made(0, 33, 64, 17), "fe8b16b2e690918981126034e581795b657303b6f49a09912130e75677cc112f")
end

def test_seed_minus_1_at_20_48_31() -> Result[Void]
  Test.eq(made(-1, 20, 48, 31), "9acc5a17c6395ca7c26e035ea7583d996284350783122b55c06b41b398a35548")
end

def test_the_largest_seed_at_40_40_40() -> Result[Void]
  Test.eq(made(2_147_483_647, 40, 40, 40), "d77e4289d3b37a8bb1908c7d5df9769d342b31610709f35952df235eb354b4c8")
end

def test_the_smallest_seed_at_40_40_40() -> Result[Void]
  Test.eq(made(-2_147_483_648, 40, 40, 40), "8d6f758cbd196eaf799f24d028aee752cb5310a4a0579fe1adbab96fa88aa2d7")
end

def test_seed_3_at_128_64_128() -> Result[Void]
  Test.eq(made(3, 128, 64, 128), "25b3bf64c19c10f12082c759da5ce0b0ae91f3879b9cade24cc27dbf02e816c1")
end

def test_a_level_has_water_lava_sand_ore_flowers_mushrooms_and_trees() -> Result[Void]
  blocks = World.blocks(Classic.generate(3, 128, 64, 128))
  present = blocks.to_a.uniq.sort
  try Test.eq(present, [0, 1, 2, 3, 9, 11, 12, 13, 14, 15, 16, 17, 18, 37, 38, 39, 40])
  Test.eq(blocks.length, 128 * 64 * 128)
end

def test_the_same_seed_and_size_give_the_same_level_and_another_seed_another() -> Result[Void]
  first = Classic.generate(5, 32, 32, 32)
  try Test.eq(Classic.generate(5, 32, 32, 32), first)
  try Test.assert(Classic.generate(6, 32, 32, 32) != first, "another seed, the same level")
  Test.assert(Classic.generate(5, 33, 32, 32).rows != first.rows, "another size, the same rows")
end

def test_a_generation_does_not_change_the_next_one() -> Result[Void]
  first = made(1, 64, 40, 48)
  other = made(2, 17, 9, 5)
  try Test.assert(first != other, "two different worlds")
  Test.eq(made(1, 64, 40, 48), first)
end

def test_the_rows_are_one_per_height_and_depth_in_wire_order() -> Result[Void]
  level = Classic.generate(4, 5, 12, 7)
  try Test.eq(level.rows.size, 12 * 7)
  try Test.eq(level.rows.keys, (0...(12 * 7)).to_a)
  try Test.assert(level.rows.values.all? { |row| row.length == 5 }, "a row is not as wide as the level")
  Test.eq(World.blocks(level).length, 5 * 12 * 7)
end

def test_every_block_made_is_one_a_level_accepts() -> Result[Void]
  sizes = [
    [1, 2, 1],
    [1, 2, 9],
    [9, 2, 1],
    [2, 2, 2],
    [3, 5, 7],
    [17, 33, 9],
    [100, 30, 50],
    [1, 255, 1],
    [200, 3, 61],
  ]

  seeds = [0, 1, -1, 12_345, 2_147_483_647, -2_147_483_648]
  for size in sizes
    for seed in seeds
      level = Classic.generate(seed, size[0], size[1], size[2])
      try Test.eq(World.restore(size[0], size[1], size[2], level.rows), ok(level))
    end
  end

  ok()
end

def test_the_largest_level_is_made_whole() -> Result[Void]
  level = Classic.generate(1, 256, 256, 256)
  try Test.eq(level.rows.size, 256 * 256)
  Test.eq(World.blocks(level).length, 256 * 256 * 256)
end
