import App from "../../../src/app/app"
import Movement from "../../../src/app/movement"
import World from "../../../src/world/world"
import {hex} from "../../support/hex"

def test_the_spawn_is_the_middle_of_the_block_at_eye_height() -> Result[Void]
  spawn = Movement.spawn_pose(World.generate(World.Generator.Flat, 4, 10, 6))
  Test.eq(spawn, App.Pose(x: 80, y: 211, z: 112, yaw: 0, pitch: 0))
end

# A level of 4 x 10 x 6 blocks: a position may go from -4096 to (side + 128) * 32 units.
def at(x: Int, y: Int, z: Int) -> App.Pose = App.Pose(x: x, y: y, z: z, yaw: 0, pitch: 0)

def allowed?(pose: App.Pose) -> Bool = App.allowed?(World.generate(World.Generator.Flat, 4, 10, 6), pose)

def test_the_level_and_its_margin_are_allowed_on_every_side() -> Result[Void]
  try Test.assert(allowed?(at(-4_096, 0, 0)), "x low edge")
  try Test.assert(allowed?(at(4_224, 0, 0)), "x high edge")
  try Test.assert(allowed?(at(0, -4_096, 0)), "y low edge")
  try Test.assert(allowed?(at(0, 4_416, 0)), "y high edge")
  try Test.assert(allowed?(at(0, 0, -4_096)), "z low edge")
  Test.assert(allowed?(at(0, 0, 4_288)), "z high edge")
end

def test_a_position_one_unit_past_an_edge_is_not_allowed() -> Result[Void]
  try Test.assert(not allowed?(at(-4_097, 0, 0)), "x low")
  try Test.assert(not allowed?(at(4_225, 0, 0)), "x high")
  try Test.assert(not allowed?(at(0, -4_097, 0)), "y below")
  try Test.assert(not allowed?(at(0, 4_417, 0)), "y above")
  try Test.assert(not allowed?(at(0, 0, -4_097)), "z low")
  Test.assert(not allowed?(at(0, 0, 4_289)), "z high")
end

def test_one_axis_outside_is_enough() -> Result[Void]
  Test.assert(not allowed?(at(80, 211, 30_000)), "a far z with a good x and y")
end

def test_the_orientation_does_not_matter() -> Result[Void]
  Test.assert(allowed?(App.Pose(x: 80, y: 211, z: 112, yaw: 255, pitch: 255)), "any yaw and pitch")
end

def test_the_teleport_to_the_player_itself_has_id_255() -> Result[Void]
  Test.eq(App.teleport_packet(App.Pose(x: 80, y: 211, z: 112, yaw: 3, pitch: 4)), hex("08 ff 00 50 00 d3 00 70 03 04"))
end

def test_the_spawn_over_a_column_full_to_the_top_is_allowed() -> Result[Void]
  level = World.Level(width: 1, height: 2, length: 1, rows: {0: hex("01"), 1: hex("01")})
  spawn = Movement.spawn_pose(level)
  try Test.eq(spawn, App.Pose(x: 16, y: 2 * 32 + 51, z: 16, yaw: 0, pitch: 0))
  Test.assert(App.allowed?(level, spawn), "the spawn is outside the level")
end
