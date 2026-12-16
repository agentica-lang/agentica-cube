import Net from "../../src/net/net"
import Storage from "../../src/storage/storage"
import {
  connect, identify_as, joined, read_frame, read_join, send, start_over, wait_for_log, with_log,
} from "../support/client"
import {within} from "../support/folder"
import Memory from "../support/memory_store"
import {hex} from "../support/hex"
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
  within("persistence-autosave") do |folder|
    path = "#{folder}/world.db"
    with_log do |events|
      server = start_over(try Storage.open(path), ["--save-ms", "20"] + small_level())
      try place_a_block(server)
      try wait_for_log(events, "saved")
      other = try Storage.open(path)
      loaded = try other.load.call()
      other.close.call()
      try Net.stop(server)
      Test.eq(loaded.unwrap!.rows.get(5 * 6 + 2).unwrap![1], 7)
    end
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
