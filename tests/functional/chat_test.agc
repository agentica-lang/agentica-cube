import Net from "../../src/net/net"
import {joined, read_frame, send, start} from "../support/client"
import {hex, padded, said} from "../support/hex"

def small_level() -> List[String] = ["--width", "4", "--height", "10", "--length", "6"]

# Ann and Bob are in the room and have read everything of each other's arrival.
def two_players(server: Net.Server) -> Result[List[TCP.Socket]]
  ann = try joined(server, "Ann")
  bob = try joined(server, "Bob")
  try read_frame(ann)
  try read_frame(ann)
  try read_frame(bob)
  ok([ann, bob])
end

def test_a_message_reaches_the_other_player_and_its_sender_as_the_66_bytes_of_the_wire() -> Result[Void]
  server = start(small_level())
  players = try two_players(server)
  try send(players[0], hex("0d ff") + padded("68 65 6c 6c 6f", 64))
  heard = hex("0d 00") + padded("41 6e 6e 3a 20 68 65 6c 6c 6f", 64)
  try Test.eq(read_frame(players[1]), ok(heard))
  try Test.eq(read_frame(players[0]), ok(heard))
  Net.stop(server)
end

def test_a_byte_that_is_not_printable_ascii_arrives_as_a_question_mark_and_the_sender_stays() -> Result[Void]
  server = start(small_level())
  players = try two_players(server)
  try send(players[0], hex("0d 00") + padded("63 61 66 c3 a9", 64))
  try Test.eq(read_frame(players[1]), ok(said("00", "Ann: caf??")))
  try Test.eq(read_frame(players[0]), ok(said("00", "Ann: caf??")))
  try send(players[0], hex("0d 00") + padded("26 63 6f 6b", 64))
  try Test.eq(read_frame(players[1]), ok(said("00", "Ann: ok")))
  Net.stop(server)
end
