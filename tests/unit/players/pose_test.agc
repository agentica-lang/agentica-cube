import Players from "../../../src/players/players"

# A level of 4 x 10 x 6 blocks: a position may go from -4096 to (side + 128) * 32 units.
def at(x: Int, y: Int, z: Int) -> Players.Pose = Players.Pose(x: x, y: y, z: z, yaw: 0, pitch: 0)

def inside?(pose: Players.Pose) -> Bool = Players.inside?(pose, 4, 10, 6)

def test_the_level_and_its_margin_are_inside_on_every_side() -> Result[Void]
  try Test.assert(inside?(at(-4_096, 0, 0)), "x low edge")
  try Test.assert(inside?(at(4_224, 0, 0)), "x high edge")
  try Test.assert(inside?(at(0, -4_096, 0)), "y low edge")
  try Test.assert(inside?(at(0, 4_416, 0)), "y high edge")
  try Test.assert(inside?(at(0, 0, -4_096)), "z low edge")
  Test.assert(inside?(at(0, 0, 4_288)), "z high edge")
end

def test_a_position_one_unit_past_an_edge_is_outside() -> Result[Void]
  try Test.assert(not inside?(at(-4_097, 0, 0)), "x low")
  try Test.assert(not inside?(at(4_225, 0, 0)), "x high")
  try Test.assert(not inside?(at(0, -4_097, 0)), "y below")
  try Test.assert(not inside?(at(0, 4_417, 0)), "y above")
  try Test.assert(not inside?(at(0, 0, -4_097)), "z low")
  Test.assert(not inside?(at(0, 0, 4_289)), "z high")
end

def test_one_axis_outside_is_enough() -> Result[Void]
  Test.assert(not inside?(at(80, 211, 30_000)), "a far z with a good x and y")
end

def test_the_orientation_does_not_matter() -> Result[Void]
  Test.assert(inside?(Players.Pose(x: 80, y: 211, z: 112, yaw: 255, pitch: 255)), "any yaw and pitch")
end

def test_the_edge_of_the_biggest_level_fits_the_signed_short_of_the_wire() -> Result[Void]
  edge = (256 + 128) * 32
  try Test.assert(edge <= 32_767, "the high edge is a short")
  Test.assert(Players.inside?(at(edge, edge, edge), 256, 256, 256), "the biggest level reaches its edge")
end
