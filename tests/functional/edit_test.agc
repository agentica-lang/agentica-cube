import Net from "../../src/net/net"
import {connect, identify_as, joined, read_frame, read_join, send, start} from "../support/client"
import {hex, notice} from "../support/hex"

def small_level() -> List[String] = ["--width", "4", "--height", "10", "--length", "6"]

def test_a_place_is_answered_and_a_player_that_joins_later_gets_it_in_its_level() -> Result[Void]
  server = start(small_level())
  first = try joined(server, "Ann")
  try send(first, hex("05 00 01 00 05 00 02 01 07"))
  try Test.eq(read_frame(first), ok(hex("06 00 01 00 05 00 02 07")))
  later = connect(server)
  try send(later, identify_as("Bob"))
  try read_join(later)
  try Test.eq(read_frame(later), ok(notice("Bob joined")))
  try Test.eq(read_frame(later), ok(hex("06 00 01 00 05 00 02 07")))
  Net.stop(server)
end

def test_a_refused_edit_is_answered_with_the_block_that_is_there() -> Result[Void]
  server = start(small_level())
  client = try joined(server, "Ann")
  try send(client, hex("05 00 01 00 00 00 02 00 00"))
  try Test.eq(read_frame(client), ok(hex("06 00 01 00 00 00 02 01")))
  Net.stop(server)
end
