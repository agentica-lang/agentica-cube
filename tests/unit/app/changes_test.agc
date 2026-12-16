import Changes from "../../../src/app/changes"
import {hex} from "../../support/hex"

def block(position: String, block: String) -> Bytes = hex("06 #{position} #{block}")

def test_no_change_is_no_packet() -> Result[Void]
  try Test.eq(Changes.count(Changes.empty()), 0)
  Test.eq(Changes.packets(Changes.empty()), [])
end

def test_the_last_packet_of_a_position_replaces_the_earlier_ones() -> Result[Void]
  changes = Changes.put(Changes.empty(), block("00 01 00 05 00 02", "07"))
  changes = Changes.put(changes, block("00 01 00 05 00 02", "08"))
  changes = Changes.put(changes, block("00 01 00 05 00 02", "01"))
  try Test.eq(Changes.count(changes), 1)
  Test.eq(Changes.packets(changes), [block("00 01 00 05 00 02", "01")])
end

def test_a_packet_of_another_position_in_any_coordinate_is_another_change() -> Result[Void]
  changes = Changes.put(Changes.empty(), block("00 01 00 05 00 02", "07"))
  changes = Changes.put(changes, block("00 02 00 05 00 02", "07"))
  changes = Changes.put(changes, block("00 01 00 06 00 02", "07"))
  changes = Changes.put(changes, block("00 01 00 05 00 03", "07"))
  Test.eq(Changes.count(changes), 4)
end

def test_a_change_does_not_touch_the_changes_it_came_from() -> Result[Void]
  before = Changes.put(Changes.empty(), block("00 01 00 05 00 02", "07"))
  after = Changes.put(before, block("00 01 00 05 00 02", "08"))
  try Test.eq(Changes.packets(before), [block("00 01 00 05 00 02", "07")])
  Test.eq(Changes.packets(after), [block("00 01 00 05 00 02", "08")])
end
