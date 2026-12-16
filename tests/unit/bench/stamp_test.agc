import Binary from "std/binary"
import Stamp from "../../../bench/stamp"
import {hex} from "../../support/hex"

def test_a_pose_says_how_long_ago_it_was_sent() -> Result[Void]
  pose = hex("08 03 00 0a 00 00 00 00 00 00")
  Test.eq(Stamp.pose_latency(pose, 25), 15)
end

def test_a_pose_stamp_wraps_around() -> Result[Void]
  sent_ms = 8_190 + 3 * 8_192
  pose = hex("08 03") + Binary.write_i16_be(Stamp.pose_x(sent_ms).to_int16!) + hex("00 00 00 00 00 00")
  try Test.eq(Stamp.pose_latency(pose, sent_ms + 10), 10)
  Test.eq(Stamp.pose_latency(pose, 5), 7)
end

def test_an_edit_says_how_long_ago_it_was_sent() -> Result[Void]
  change = hex("06 00 05 00 3f 00 01 02")
  Test.eq(Stamp.edit_latency(change, 300), 39)
end

def test_an_edit_stamp_is_in_x_and_z() -> Result[Void]
  try Test.eq(Stamp.edit_x(261), 5)
  try Test.eq(Stamp.edit_z(261), 1)
  try Test.eq(Stamp.edit_z(65_536 + 261), 1)
  Test.eq(Stamp.edit_x(256 * 255 + 255), 255)
end

def test_each_player_has_a_block_of_its_own_in_the_range_a_player_may_create() -> Result[Void]
  try Test.eq(Stamp.player_block(0), 1)
  try Test.eq(Stamp.player_block(47), 48)
  Test.eq(Stamp.player_block(48), 1)
end

def test_a_stamp_is_never_the_one_before() -> Result[Void]
  try Test.eq(Stamp.stamped_ms(1_050, 1_000), 1_050)
  try Test.eq(Stamp.stamped_ms(1_000, 1_000), 1_001)
  Test.eq(Stamp.stamped_ms(990, 1_000), 1_001)
end
