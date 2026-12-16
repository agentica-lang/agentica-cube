import World from "../../../src/world/world"
import {hex} from "../../support/hex"

def rows_of_two() -> Map[Int, Bytes] = {0: hex("01 02"), 1: hex("03 04"), 2: hex("05 06"), 3: hex("07 08")}

def why(result: Result[World.Level]) -> String
  case result
    error(e) -> e.message
    ok(_) -> "a level"
  end
end

def test_the_row_of_a_height_and_a_depth() -> Result[Void]
  level = World.generate(World.Generator.Flat, 2, 4, 3)
  try Test.eq(World.row_of(level, 0, 0), 0)
  try Test.eq(World.row_of(level, 0, 2), 2)
  Test.eq(World.row_of(level, 3, 2), 11)
end

def test_the_rows_of_some_numbers_are_those_of_the_level() -> Result[Void]
  level = World.generate(World.Generator.Flat, 2, 4, 3)
  try Test.eq(World.rows_at(level, Set.new([11, 0])), {11: hex("00 00"), 0: hex("03 03")})
  Test.eq(World.rows_at(level, Set.new([])), {})
end

def test_rows_read_from_outside_are_a_level_with_the_rows_in_order() -> Result[Void]
  shuffled = {3: hex("07 08"), 1: hex("03 04"), 0: hex("01 02"), 2: hex("05 06")}
  level = try World.restore(2, 2, 2, shuffled)
  try Test.eq(level, World.Level(width: 2, height: 2, length: 2, rows: rows_of_two()))
  Test.eq(World.blocks(level), hex("01 02 03 04 05 06 07 08"))
end

def test_the_smallest_and_the_largest_sides_are_levels() -> Result[Void]
  try Test.eq(World.restore(1, 2, 1, {0: hex("01"), 1: hex("00")}).ok?, true)
  try Test.eq(World.restore(256, 2, 1, {0: hex("01" * 256), 1: hex("00" * 256)}).ok?, true)
  Test.eq(why(World.restore(257, 2, 1, {})), "the size 257x2x1 is not a level")
end

def test_a_size_that_is_not_a_level_is_refused() -> Result[Void]
  try Test.eq(why(World.restore(0, 2, 1, {})), "the size 0x2x1 is not a level")
  try Test.eq(why(World.restore(1, 1, 1, {})), "the size 1x1x1 is not a level")
  try Test.eq(why(World.restore(1, 2, 0, {})), "the size 1x2x0 is not a level")
  try Test.eq(why(World.restore(1, 257, 1, {})), "the size 1x257x1 is not a level")
  Test.eq(why(World.restore(1, 2, 257, {})), "the size 1x2x257 is not a level")
end

def test_missing_or_extra_rows_are_refused() -> Result[Void]
  try Test.eq(why(World.restore(2, 2, 2, {0: hex("01 02")})), "the 1 rows of 2x2x2 are not 4")
  extra = rows_of_two().put(4, hex("09 09"))
  try Test.eq(why(World.restore(2, 2, 2, extra)), "the 5 rows of 2x2x2 are not 4")
  numbered_wrong = {0: hex("01 02"), 1: hex("03 04"), 2: hex("05 06"), 9: hex("07 08")}
  Test.eq(why(World.restore(2, 2, 2, numbered_wrong)), "row 3 of 2x2x2 is missing")
end

def test_a_row_of_another_width_is_refused() -> Result[Void]
  rows = rows_of_two().put(2, hex("05"))
  Test.eq(why(World.restore(2, 2, 2, rows)), "row 2 of 2x2x2 has 1 blocks, not 2")
end

def test_a_block_that_does_not_exist_is_refused() -> Result[Void]
  try Test.eq(World.restore(2, 2, 2, rows_of_two().put(1, hex("03 31"))).ok?, true)
  unknown = rows_of_two().put(1, hex("03 32"))
  Test.eq(why(World.restore(2, 2, 2, unknown)), "row 1 of 2x2x2 has a block that does not exist")
end
