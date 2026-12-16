import App from "../../src/app/app"
import Net from "../../src/net/net"
import Players from "../../src/players/players"
import {
  connect, identify_as, read_frame, read_join, read_until_closed, send, start, tasks_back_to?, wait_for_log, with_log,
} from "../support/client"
import {hex, padded_text} from "../support/hex"

def kick(reason: String) -> Bytes = hex("0e") + padded_text(reason, 64)

def small_level() -> List[String] = ["--width", "4", "--height", "10", "--length", "6"]

# The id field is not 255: the server ignores it.
def pose(x: String) -> Bytes = hex("08 07 #{x} 00 d3 00 70 00 00")

def joined(server: Net.Server, name: String) -> Result[TCP.Socket]
  client = connect(server)
  try send(client, identify_as(name))
  try read_join(client)
  ok(client)
end

def test_a_name_is_taken_whatever_the_case_and_free_after_its_player_leaves_abruptly() -> Result[Void]
  with_log do |events| names(events) end
end

def names(events: Channel[String]) -> Result[Void]
  server = start(small_level())
  first = try joined(server, "Steve")
  second = connect(server)
  try send(second, identify_as("sTEVE"))
  try Test.eq(read_until_closed(second), ok(kick("name already in use")))
  TCP.close(first)
  try wait_for_log(events, "left")
  try joined(server, "STEVE")
  Net.stop(server)
end

def test_a_pose_far_outside_gets_a_teleport_to_the_spawn() -> Result[Void]
  server = start(small_level())
  client = try joined(server, "Steve")
  try send(client, pose("00 40") + pose("00 41") + pose("7f 00"))
  try Test.eq(read_frame(client), ok(hex("08 ff 00 50 00 d3 00 70 00 00")))
  roster = try App.Room.roster(server.room)
  # dock counts the connections of a server from 1
  try Test.eq(Players.find(roster, 1).unwrap!.pose.x, 80)
  Net.stop(server)
end

def test_a_flood_of_packets_is_a_kick() -> Result[Void]
  server = start(["--packet-rate", "5"] + small_level())
  client = try joined(server, "Steve")
  try send(client, hex("08 ff 00 50 00 d3 00 70 00 00" * 50))
  try Test.eq(read_until_closed(client), ok(kick("too many packets")))
  Net.stop(server)
end

def test_the_server_ends_when_the_room_does() -> Result[Void]
  server = start([])
  Task.cancel(server.room.task)
  waiting = Task.spawn do Net.wait(server) end
  case Task.await(waiting, 5_000)
    Await.Done(ended) -> Test.error?(ended)
    Await.TimedOut -> error("the server did not end")
  end
end
