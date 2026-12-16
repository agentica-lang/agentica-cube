import World from "../../../src/world/world"
import {hex} from "../../support/hex"

# 4 x 10 x 6: stone at y 0, dirt at 1 to 3, grass at 4, air above.
def level() -> World.Level = World.generate(World.Generator.Flat, 4, 10, 6)

def edit(x: Int, y: Int, z: Int, mode: Int, block: Int) -> World.Edit
  World.Edit(x: x, y: y, z: z, mode: mode, block: block)
end

def place(x: Int, y: Int, z: Int, block: Int) -> World.Level = World.apply(level(), edit(x, y, z, 1, block))

def refused(result: World.Level) -> Result[Void] = Test.eq(World.blocks(result), World.blocks(level()))

def test_get_reads_every_corner_of_the_level() -> Result[Void]
  try Test.eq(World.get(level(), 0, 0, 0), 1)
  try Test.eq(World.get(level(), 3, 0, 5), 1)
  try Test.eq(World.get(level(), 0, 4, 0), 2)
  try Test.eq(World.get(level(), 3, 4, 5), 2)
  try Test.eq(World.get(level(), 0, 9, 0), 0)
  Test.eq(World.get(level(), 3, 9, 5), 0)
end

def test_a_place_sets_the_block_at_the_corners_and_the_edges() -> Result[Void]
  for position in [[0, 1, 0], [3, 1, 5], [0, 9, 0], [3, 9, 5], [3, 9, 0], [0, 9, 5], [2, 5, 3]]
    placed = place(position[0], position[1], position[2], 49)
    try Test.eq(World.get(placed, position[0], position[1], position[2]), 49)
  end

  ok()
end

def test_only_the_position_edited_changes_in_wire_order() -> Result[Void]
  placed = place(2, 5, 3, 7)
  before = World.blocks(level())
  after = World.blocks(placed)
  index = (5 * 6 + 3) * 4 + 2
  try Test.eq(after.length, before.length)
  try Test.eq(after[index], 7)
  try Test.eq(after.slice(0, index), before.slice(0, index))
  Test.eq(after.slice(index + 1, after.length - index - 1), before.slice(index + 1, before.length - index - 1))
end

def test_the_old_level_does_not_change() -> Result[Void]
  old = level()
  place(2, 5, 3, 7)
  World.apply(old, edit(2, 4, 3, 0, 0))
  Test.eq(World.blocks(old), World.blocks(level()))
end

def test_a_destroy_makes_air_and_ignores_the_block() -> Result[Void]
  destroyed = World.apply(level(), edit(1, 4, 1, 0, 99))
  try Test.eq(World.get(destroyed, 1, 4, 1), 0)
  top = World.apply(level(), edit(1, 9, 1, 0, 0))
  Test.eq(World.blocks(top), World.blocks(level()))
end

def test_a_place_over_a_block_replaces_it() -> Result[Void]
  placed = place(1, 4, 1, 3)
  Test.eq(World.get(placed, 1, 4, 1), 3)
end

def test_blocks_one_to_forty_nine_are_the_ones_that_can_be_placed() -> Result[Void]
  try Test.eq(World.get(place(1, 5, 1, 1), 1, 5, 1), 1)
  try Test.eq(World.get(place(1, 5, 1, 49), 1, 5, 1), 49)
  try refused(place(1, 5, 1, 0))
  try refused(place(1, 5, 1, 50))
  refused(place(1, 5, 1, 255))
end

def test_the_bottom_layer_cannot_be_built_on_or_broken() -> Result[Void]
  try refused(place(1, 0, 1, 5))
  refused(World.apply(level(), edit(1, 0, 1, 0, 0)))
end

def test_inside_is_true_at_every_corner_and_false_one_step_out() -> Result[Void]
  try Test.assert(World.inside?(level(), 0, 0, 0), "low corner")
  try Test.assert(World.inside?(level(), 3, 9, 5), "high corner")
  try Test.assert(not World.inside?(level(), -1, 5, 1), "x low")
  try Test.assert(not World.inside?(level(), 4, 5, 1), "x high")
  try Test.assert(not World.inside?(level(), 1, -1, 1), "y low")
  try Test.assert(not World.inside?(level(), 1, 10, 1), "y high")
  try Test.assert(not World.inside?(level(), 1, 5, -1), "z low")
  Test.assert(not World.inside?(level(), 1, 5, 6), "z high")
end

def test_a_mode_that_is_not_zero_or_one_is_refused() -> Result[Void]
  try refused(World.apply(level(), edit(1, 5, 1, 2, 5)))
  refused(World.apply(level(), edit(1, 5, 1, 255, 5)))
end

def test_a_level_that_is_not_flat_keeps_its_rows() -> Result[Void]
  rows = {0: hex("01 02"), 1: hex("03 04"), 2: hex("05 06"), 3: hex("07 08")}
  odd = World.Level(width: 2, height: 2, length: 2, rows: rows)
  placed = World.apply(odd, edit(1, 1, 0, 1, 9))
  Test.eq(World.blocks(placed), hex("01 02 03 04 05 09 07 08"))
end
