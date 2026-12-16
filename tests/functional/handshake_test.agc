import Logger from "std/logger"
import Net from "../../src/net/net"
import {closed_silently?, connect, read_until_closed, send, start} from "../support/client"
import {hex, padded, padded_text} from "../support/hex"

struct Refusal
  name: String
  bytes: Bytes
  reason: String
end

def identification(version: String, name: Bytes, key: Bytes, last: String) -> Bytes
  hex("00") + hex(version) + name + key + hex(last)
end

def steve() -> Bytes = identification("07", padded_text("Steve", 64), padded("2d", 64), "00")

def no_world(name: String, motd: String) -> Bytes
  hex("00 07") + padded_text(name, 64) + padded_text(motd, 64) + hex("00") + kick("no world yet")
end

def kick(reason: String) -> Bytes = hex("0e") + padded_text(reason, 64)

def server_options() -> List[String] = ["--name", "Mini", "--motd", "Welcome"]

def refusals() -> List[Refusal]
  steve_name = padded_text("Steve", 64)
  no_key = padded("", 64)
  [
    Refusal(
      name: "version 6",
      bytes: identification("06", steve_name, no_key, "00"),
      reason: "unsupported protocol version",
    ),
    Refusal(
      name: "a space in the name",
      bytes: identification("07", padded_text("a b", 64), no_key, "00"),
      reason: "invalid name",
    ),
    Refusal(name: "an unknown id", bytes: hex("ff"), reason: "unknown packet id 255"),
    Refusal(
      name: "another packet first",
      bytes: hex("05 00 01 00 02 00 03 01 01"),
      reason: "identification expected first",
    ),
  ]
end

def test_the_identification_gets_the_server_identification_and_a_disconnect() -> Result[Void]
  server = start(server_options())
  client = connect(server)
  try send(client, steve())
  try Test.eq(read_until_closed(client), ok(no_world("Mini", "Welcome")))
  Net.stop(server)
end

def test_the_key_and_the_last_byte_are_ignored() -> Result[Void]
  server = start(server_options())
  client = connect(server)
  try send(client, identification("07", padded_text("Steve", 64), padded("c3 a9 ff", 64), "42"))
  try Test.eq(read_until_closed(client), ok(no_world("Mini", "Welcome")))
  Net.stop(server)
end

def test_the_same_bytes_one_at_a_time_get_the_same_reply() -> Result[Void]
  server = start(server_options())
  client = connect(server)
  for byte in steve().to_a
    try send(client, Bytes.from_list([byte]).unwrap!)
  end

  try Test.eq(read_until_closed(client), ok(no_world("Mini", "Welcome")))
  Net.stop(server)
end

def test_every_refusal_is_a_disconnect_with_its_reason() -> Result[Void]
  server = start([])
  for refusal in refusals()
    client = connect(server)
    try send(client, refusal.bytes)
    try Test.eq(read_until_closed(client), ok(kick(refusal.reason)))
  end

  Net.stop(server)
end

def test_a_silent_client_is_closed_at_the_deadline() -> Result[Void]
  server = start(["--handshake-ms", "50"])
  client = connect(server)
  try Test.eq(read_until_closed(client), ok(kick("identification timed out")))
  Net.stop(server)
end

def test_a_half_sent_identification_is_closed_at_the_deadline() -> Result[Void]
  server = start(["--handshake-ms", "50"])
  client = connect(server)
  try send(client, steve().take(130))
  try Test.eq(read_until_closed(client), ok(kick("identification timed out")))
  Net.stop(server)
end

def test_a_connection_over_the_limit_is_closed_and_a_freed_slot_is_reused() -> Result[Void]
  server = start(["--max-connections", "1"])
  first = connect(server)
  second = connect(server)
  try Test.assert(closed_silently?(read_until_closed(second)), "the second connection is closed without data")
  try send(first, hex("ff"))
  try Test.eq(read_until_closed(first), ok(kick("unknown packet id 255")))
  third = connect(server)
  try send(third, steve())
  try Test.eq(read_until_closed(third), ok(no_world("minecraft-classic", "A Classic server in Agentica")))
  Net.stop(server)
end

def test_a_client_that_leaves_ends_its_session_with_a_log_line_and_no_reason() -> Result[Void]
  events: Channel[String] = Channel.new()
  try Logger.attach("lost", Logger.Level.Info) do |event| _ = events.send(event.message, 0) end
  server = start([])
  client = connect(server)
  try send(client, steve().take(10))
  TCP.close(client)
  lost = false
  while not lost
    lost = try events.recv(5_000) == "connection lost"
  end

  try Net.stop(server)
  Logger.detach("lost")
end

def test_stop_closes_the_waiting_clients_and_leaves_no_task() -> Result[Void]
  before = Task.pending_count()
  server = start([])
  port = server.port
  waiting = connect(server)
  try Net.stop(server)
  try Test.assert(closed_silently?(read_until_closed(waiting)), "the waiting client is closed")
  try Test.error?(TCP.connect("127.0.0.1", port, 1_000))
  Test.eq(Task.pending_count(), before)
end
