import Net from "../../src/net/net"
import Storage from "../../src/storage/storage"
import {
  closes_with, connect, identify_as, joined, read_frame, read_join, send, start_over, try_start, wait_for_log,
  with_log,
} from "../support/client"
import {within} from "../support/folder"
import Memory from "../support/memory_store"
import {hex, padded_text} from "../support/hex"
import {level_stream} from "../support/wire"

def small_level() -> List[String] = ["--width", "4", "--height", "10", "--length", "6"]

# The block at x 1, y 5, z 2 of the small level, as the stream of a level has it after its 4-byte size.
def placed(blocks: Bytes) -> Int = blocks[4 + (5 * 6 + 2) * 4 + 1]

def place_a_block(server: Net.Server) -> Result[Void]
  client = try joined(server, "Ann")
  try send(client, hex("05 00 01 00 05 00 02 01 07"))
  try Test.eq(read_frame(client), ok(hex("06 00 01 00 05 00 02 07")))
  ok()
end

def level_seen_by_a_new_player(server: Net.Server) -> Result[Bytes]
  client = connect(server)
  try send(client, identify_as("Bob"))
  level_stream(try read_join(client))
end

def test_a_block_placed_is_there_after_a_restart_and_the_size_saved_wins() -> Result[Void]
  within("persistence-restart") do |folder|
    path = "#{folder}/world.db"
    first = start_over(try Storage.open(path), small_level())
    try place_a_block(first)
    try Net.stop(first)
    second = start_over(try Storage.open(path), [])
    stream = try level_seen_by_a_new_player(second)
    try Net.stop(second)
    try Test.eq(stream.take(4), hex("00 00 00 f0"))
    Test.eq(placed(stream), 7)
  end
end

def test_a_change_is_saved_while_the_server_runs() -> Result[Void]
  place = Memory.new_place()
  with_log do |events|
    server = start_over(Memory.open(place), ["--save-ms", "20"] + small_level())
    try place_a_block(server)
    try wait_for_log(events, "saved")
    loaded = try Memory.open(place).load.call()
    try Net.stop(server)
    Test.eq(loaded.unwrap!.rows.get(5 * 6 + 2).unwrap![1], 7)
  end
end

def test_a_failing_store_leaves_the_server_running_and_the_change_is_saved_when_it_works_again() -> Result[Void]
  place = Memory.new_place()
  broken: ATS[Int, Bool] = ATS.new()
  broken.put(0, true)
  with_log do |events|
    server = start_over(Memory.breaking(Memory.open(place), broken), ["--save-ms", "20"] + small_level())
    client = try joined(server, "Ann")
    try send(client, hex("05 00 01 00 05 00 02 01 07"))
    try Test.eq(read_frame(client), ok(hex("06 00 01 00 05 00 02 07")))
    try wait_for_log(events, "save failed")
    try send(client, hex("05 00 01 00 05 00 03 01 08"))
    try Test.eq(read_frame(client), ok(hex("06 00 01 00 05 00 03 08")))
    broken.delete(0)
    try wait_for_log(events, "saved")
    saved = try Memory.open(place).load.call()
    try Net.stop(server)
    try Test.eq(saved.unwrap!.rows.get(5 * 6 + 2).unwrap![1], 7)
    Test.eq(saved.unwrap!.rows.get(5 * 6 + 3).unwrap![1], 8)
  end
end

def test_a_stop_that_cannot_save_the_last_rows_says_how_many_and_ends_the_rest() -> Result[Void]
  broken: ATS[Int, Bool] = ATS.new()
  broken.put(0, true)
  closes: ATS[Int, Int] = ATS.new()
  store = Memory.counting(Memory.breaking(Memory.open(Memory.new_place()), broken), closes)
  server = start_over(store, small_level())
  try place_a_block(server)
  stopped = Net.stop(server)
  try Test.eq(stopped.message, "1 changed rows were not saved")
  Test.eq(closes.get(0), ok(1))
end

def test_the_store_is_closed_once_when_the_server_stops_and_when_it_does_not_start() -> Result[Void]
  closes: ATS[Int, Int] = ATS.new()
  server = start_over(Memory.counting(Memory.open(Memory.new_place()), closes), small_level())
  try Net.stop(server)
  try Test.eq(closes.get(0), ok(1))
  taken = start_over(Memory.open(Memory.new_place()), [])
  busy: ATS[Int, Int] = ATS.new()
  refused = try_start(Memory.counting(Memory.open(Memory.new_place()), busy), ["--port", taken.port.to_s])
  try Test.assert(not refused.ok?, "the port is taken")
  try Net.stop(taken)
  Test.eq(busy.get(0), ok(1))
end

def test_a_world_that_cannot_be_loaded_does_not_start_and_closes_the_store() -> Result[Void]
  closes: ATS[Int, Int] = ATS.new()
  unreadable = Memory.unreadable(Memory.open(Memory.new_place()))
  refused = try_start(Memory.counting(unreadable, closes), [])
  try Test.eq(refused.message, "not a world")
  Test.eq(closes.get(0), ok(1))
end

def test_a_saver_that_crashed_ends_the_server_and_the_stop_says_so_and_closes_the_store_once() -> Result[Void]
  closes: ATS[Int, Int] = ATS.new()
  store = Memory.counting(Memory.crashing(Memory.open(Memory.new_place())), closes)
  server = start_over(store, ["--save-ms", "20"] + small_level())
  try place_a_block(server)
  waiting = Task.spawn do Net.wait(server) end
  ended = Task.await(waiting, 5_000)
  stopped = Net.stop(server)
  try Test.assert(stopped.message.include?("task crashed"), stopped.message)
  try Test.eq(closes.get(0), ok(1))
  case ended
    Await.Done(result) -> Test.error?(result)
    Await.TimedOut -> error("the server did not end")
  end
end

def read_until(socket: TCP.Socket, packet: Bytes) -> Result[Void]
  found = false
  while not found
    found = try read_frame(socket) == packet
  end

  ok()
end

def test_a_stop_tells_every_player_why_and_keeps_the_edit_made_before_it() -> Result[Void]
  place = Memory.new_place()
  server = start_over(Memory.open(place), small_level())
  bob = try joined(server, "Bob")
  ann = try joined(server, "Ann")
  try send(ann, hex("05 00 01 00 05 00 02 01 07"))
  try read_until(ann, hex("06 00 01 00 05 00 02 07"))
  try Net.stop(server)
  reason = hex("0e") + padded_text("Server stopped", 64)
  try closes_with(ann, reason)
  try closes_with(bob, reason)
  loaded = try Memory.open(place).load.call()
  Test.eq(loaded.unwrap!.rows.get(5 * 6 + 2).unwrap![1], 7)
end
