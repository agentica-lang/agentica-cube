import App from "../../../src/app/app"
import Movement from "../../../src/app/movement"
import World from "../../../src/world/world"
import {split_server_frames} from "../../support/wire"
import {hex, padded_text} from "../../support/hex"

def test_the_level_packets_are_the_start_the_chunks_and_the_end() -> Result[Void]
  frames = try split_server_frames(App.level_packets(World.generate(World.Generator.Flat, 4, 10, 6)))
  try Test.eq(frames.map { |frame| frame[0] }, [2, 3, 4])
  Test.eq(frames[2], hex("04 00 04 00 0a 00 06"))
end

def test_the_own_spawn_is_a_packet_with_id_255() -> Result[Void]
  level = World.generate(World.Generator.Flat, 4, 10, 6)
  Test.eq(
    App.spawn_packet(Movement.spawn_pose(level), "Steve"),
    hex("07 ff") + padded_text("Steve", 64) + hex("00 50 00 d3 00 70 00 00"),
  )
end
