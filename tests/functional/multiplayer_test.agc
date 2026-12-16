import Net from "../../src/net/net"
import {joined, read_frame, said, send, start} from "../support/client"
import {hex, padded_text} from "../support/hex"

def small_level() -> List[String] = ["--width", "4", "--height", "10", "--length", "6"]

def spawned(id: String, name: String, x: String = "00 50") -> Bytes
  hex("07 #{id}") + padded_text(name, 64) + hex("#{x} 00 d3 00 70 00 00")
end

# The id field of a pose from the client is not the player's: the server uses the connection's own.
def pose(x: String) -> Bytes = hex("08 ff #{x} 00 d3 00 70 00 00")

def teleport(id: String, x: String) -> Bytes = hex("08 #{id} #{x} 00 d3 00 70 00 00")

def place(block: String) -> Bytes = hex("05 00 01 00 05 00 02 01 #{block}")

def block(block: String) -> Bytes = hex("06 00 01 00 05 00 02 #{block}")

def test_two_players_see_each_other_spawn_move_and_leave_and_a_new_one_gets_the_free_id() -> Result[Void]
  server = start(small_level())
  ann = try joined(server, "Ann")
  bob = try joined(server, "Bob")
  try Test.eq(read_frame(ann), ok(spawned("01", "Bob")))
  try Test.eq(read_frame(ann), ok(said("ff", "Bob joined")))
  try Test.eq(read_frame(bob), ok(spawned("00", "Ann")))
  try send(bob, pose("00 40"))
  try Test.eq(read_frame(ann), ok(teleport("01", "00 40")))
  # Bob's own pose was sent to Ann in an earlier tick or in this one: if it came back, it would be read first
  try send(ann, pose("00 30"))
  try Test.eq(read_frame(bob), ok(teleport("00", "00 30")))
  TCP.close(bob)
  try Test.eq(read_frame(ann), ok(hex("0c 01")))
  try Test.eq(read_frame(ann), ok(said("ff", "Bob left")))
  cid = try joined(server, "Cid")
  try Test.eq(read_frame(ann), ok(spawned("01", "Cid")))
  try Test.eq(read_frame(ann), ok(said("ff", "Cid joined")))
  try Test.eq(read_frame(cid), ok(spawned("00", "Ann", "00 30")))
  Net.stop(server)
end

def test_a_block_changed_by_a_player_reaches_the_others_once_and_a_refused_edit_only_its_sender() -> Result[Void]
  server = start(small_level())
  ann = try joined(server, "Ann")
  bob = try joined(server, "Bob")
  try Test.eq(read_frame(ann), ok(spawned("01", "Bob")))
  try Test.eq(read_frame(ann), ok(said("ff", "Bob joined")))
  try Test.eq(read_frame(bob), ok(spawned("00", "Ann")))
  try send(ann, place("07"))
  try Test.eq(read_frame(ann), ok(block("07")))
  try Test.eq(read_frame(bob), ok(block("07")))
  # the layer 0 cannot be broken: Ann is put back, Bob is told nothing
  try send(ann, hex("05 00 01 00 00 00 02 00 00"))
  try Test.eq(read_frame(ann), ok(hex("06 00 01 00 00 00 02 01")))
  try send(ann, place("08"))
  try Test.eq(read_frame(ann), ok(block("08")))
  try Test.eq(read_frame(bob), ok(block("08")))
  Net.stop(server)
end
