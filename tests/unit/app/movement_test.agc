import App from "../../../src/app/app"
import Movement from "../../../src/app/movement"
import {hex} from "../../support/hex"

def test_the_spawn_is_the_middle_of_the_block_at_eye_height() -> Result[Void]
  spawn = Movement.spawn_pose(App.flat_level(4, 10, 6))
  Test.eq(spawn, App.Pose(x: 80, y: 211, z: 112, yaw: 0, pitch: 0))
end

def test_the_level_decides_how_far_out_a_pose_may_be() -> Result[Void]
  level = App.flat_level(4, 10, 6)
  try Test.assert(App.allowed?(level, App.Pose(x: 4_224, y: 0, z: 0, yaw: 0, pitch: 0)), "the margin of x")
  Test.assert(not App.allowed?(level, App.Pose(x: 4_225, y: 0, z: 0, yaw: 0, pitch: 0)), "past the margin of x")
end

def test_the_teleport_to_the_player_itself_has_id_255() -> Result[Void]
  Test.eq(App.teleport_packet(App.Pose(x: 80, y: 211, z: 112, yaw: 3, pitch: 4)), hex("08 ff 00 50 00 d3 00 70 03 04"))
end
