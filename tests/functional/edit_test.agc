import Net from "../../src/net/net"
import {connect, identify_as, read_frame, read_join, send, start} from "../support/client"
import {level_stream} from "../support/wire"
import {hex} from "../support/hex"

def small_level() -> List[String] = ["--width", "4", "--height", "10", "--length", "6"]

def joined(server: Net.Server, name: String) -> Result[TCP.Socket]
  client = connect(server)
  try send(client, identify_as(name))
  try read_join(client)
  ok(client)
end

def test_a_place_is_answered_and_a_player_that_joins_later_gets_it_in_its_level() -> Result[Void]
  server = start(small_level())
  first = try joined(server, "Ann")
  try send(first, hex("05 00 01 00 05 00 02 01 07"))
  try Test.eq(read_frame(first), ok(hex("06 00 01 00 05 00 02 07")))
  later = connect(server)
  try send(later, identify_as("Bob"))
  stream = try level_stream(try read_join(later))
  # (y * length + z) * width + x, after the 4 bytes of the length
  try Test.eq(stream[4 + (5 * 6 + 2) * 4 + 1], 7)
  try Test.eq(stream.length, 4 + 240)
  Net.stop(server)
end

def test_a_refused_edit_is_answered_with_the_block_that_is_there() -> Result[Void]
  server = start(small_level())
  client = try joined(server, "Ann")
  try send(client, hex("05 00 01 00 00 00 02 00 00"))
  try Test.eq(read_frame(client), ok(hex("06 00 01 00 00 00 02 01")))
  try send(client, hex("05 00 01 00 05 00 02 01 c8"))
  try Test.eq(read_frame(client), ok(hex("06 00 01 00 05 00 02 00")))
  Net.stop(server)
end
