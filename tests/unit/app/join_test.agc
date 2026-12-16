import App from "../../../src/app/app"
import {split_server_frames} from "../../support/wire"
import {hex, padded_text} from "../../support/hex"

def test_a_join_is_the_level_then_the_own_spawn() -> Result[Void]
  packets = try App.join_packets(App.flat_level(4, 10, 6), "Steve")
  frames = try split_server_frames(packets)
  ids = frames.map { |frame| frame[0] }
  try Test.eq(ids, [2, 3, 4, 7])
  try Test.eq(frames[2], hex("04 00 04 00 0a 00 06"))
  Test.eq(frames[3], hex("07 ff") + padded_text("Steve", 64) + hex("00 50 00 d3 00 70 00 00"))
end
