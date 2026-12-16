import Net from "../../src/net/net"
import {
  connect, identify_as, ends_with, read_arrival, read_frame, read_join, read_until_closed, send, start, tasks_back_to?,
  wait_for_log, with_log,
} from "../support/client"
import {level_stream} from "../support/wire"
import {hex, notice, padded, padded_text} from "../support/hex"

struct Bad
  bytes: Bytes
  reason: String
end

def steve() -> Bytes = identify_as("Steve")

def pose() -> Bytes = hex("08 ff 00 50 00 d3 00 70 00 00")

# Outside the level, so the room does not answer.
def edit() -> Bytes = hex("05 00 63 00 02 00 03 01 01")

def chat() -> Bytes = hex("0d ff") + padded_text("hi", 64)

def kick(reason: String) -> Bytes = hex("0e") + padded_text(reason, 64)

def small_level() -> List[String] = ["--width", "4", "--height", "10", "--length", "6"]

def test_a_client_joins_and_reassembles_the_flat_level() -> Result[Void]
  server = start(small_level())
  client = connect(server)
  try send(client, steve())
  frames = try read_join(client)
  try Test.eq(frames.map { |frame| frame[0] }, [0, 2, 3, 4, 7])
  stream = try level_stream(frames)
  blocks = stream.drop(4)
  try Test.eq(stream.take(4), hex("00 00 00 f0"))
  try Test.eq(blocks.length, 240)
  # the order is y, z, x: stone, three of dirt, grass, then air
  try Test.eq(blocks.take(24), hex("01" * 24))
  try Test.eq(blocks.slice(96, 24), hex("02" * 24))
  try Test.eq(blocks.drop(120), hex("00" * 120))
  Net.stop(server)
end

def test_the_default_level_is_sent_whole() -> Result[Void]
  server = start([])
  client = connect(server)
  try send(client, steve())
  stream = try level_stream(try read_join(client))
  try Test.eq(stream.take(4), hex("00 40 00 00"))
  try Test.eq(stream.length, 4 + 256 * 64 * 256)
  Net.stop(server)
end

def test_a_ping_arrives_while_the_client_is_silent() -> Result[Void]
  server = start(["--ping-ms", "20"] + small_level())
  client = connect(server)
  try send(client, steve())
  try read_arrival(client)
  try Test.eq(read_frame(client), ok(hex("01")))
  try Test.eq(read_frame(client), ok(hex("01")))
  Net.stop(server)
end

def test_poses_edits_and_chat_keep_the_stream_in_step() -> Result[Void]
  server = start(small_level())
  together = connect(server)
  try send(together, steve() + pose() + edit() + chat())
  try read_join(together)
  try send(together, steve())
  try ends_with(read_until_closed(together), kick("unexpected identification"))
  apart = connect(server)
  try send(apart, identify_as("Alex"))
  try read_join(apart)
  for byte in pose().to_a + edit().to_a + chat().to_a
    try send(apart, Bytes.from_list([byte]).unwrap!)
  end

  try send(apart, steve())
  try ends_with(read_until_closed(apart), kick("unexpected identification"))
  Net.stop(server)
end

def test_a_second_identification_in_the_write_of_the_first_is_refused() -> Result[Void]
  server = start(small_level())
  client = connect(server)
  try send(client, steve() + steve())
  try read_arrival(client)
  try Test.eq(read_until_closed(client), ok(kick("unexpected identification")))
  Net.stop(server)
end

def test_a_packet_cut_after_the_identification_is_completed_by_the_next_write() -> Result[Void]
  server = start(small_level())
  client = connect(server)
  try send(client, steve() + hex("08"))
  try read_arrival(client)
  try send(client, hex("ff 00 50 00 d3 00 70 00 00") + steve())
  try Test.eq(read_until_closed(client), ok(kick("unexpected identification")))
  Net.stop(server)
end

def test_an_unknown_packet_and_a_second_identification_end_the_session_with_a_reason() -> Result[Void]
  with_log do |events| refused(events) end
end

def refused(events: Channel[String]) -> Result[Void]
  server = start(small_level())
  for bad in [
    Bad(bytes: hex("ff"), reason: "unknown packet id 255"),
    Bad(bytes: steve(), reason: "unexpected identification"),
  ]
    client = connect(server)
    try send(client, steve())
    try read_arrival(client)
    try send(client, pose() + bad.bytes)
    try Test.eq(read_until_closed(client), ok(kick(bad.reason)))
    try wait_for_log(events, "refused")
    try wait_for_log(events, "left")
  end

  Net.stop(server)
end

def test_an_idle_client_is_closed() -> Result[Void] = with_log do |events| idles(events) end

def idles(events: Channel[String]) -> Result[Void]
  server = start(["--idle-ms", "300"] + small_level())
  client = connect(server)
  try send(client, steve())
  try read_join(client)
  try Test.eq(read_until_closed(client), ok(notice("Steve joined")))
  try wait_for_log(events, "connection lost")
  Net.stop(server)
end

def test_a_client_that_leaves_abruptly_leaves_no_task_behind() -> Result[Void]
  before = Task.pending_count()
  try with_log do |events| joins_and_leaves(events) end
  Test.assert(tasks_back_to?(before), "no task is left")
end

def joins_and_leaves(events: Channel[String]) -> Result[Void]
  server = start(["--ping-ms", "25000"] + small_level())
  client = connect(server)
  try send(client, steve())
  try read_join(client)
  TCP.close(client)
  try wait_for_log(events, "connection lost")
  Net.stop(server)
end

def test_stop_ends_the_sessions_and_their_pings() -> Result[Void]
  before = Task.pending_count()
  server = start(["--ping-ms", "25000"] + small_level())
  client = connect(server)
  try send(client, steve())
  try read_arrival(client)
  try Net.stop(server)
  try Test.eq(read_until_closed(client), ok("".bytes))
  Test.assert(tasks_back_to?(before), "no task is left")
end
