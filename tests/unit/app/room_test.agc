import Players from "../../../src/players/players"
import App from "../../../src/app/app"
import {short_bytes} from "../../../src/protocol/numbers"
import Snapshots from "../../../src/app/snapshot"
import World from "../../../src/world/world"
import {tasks_back_to?} from "../../support/client"
import {hex, notice, padded_text} from "../../support/hex"

# Short, so a test that waits for a tick waits little.
TICK_MS = 5

def started() -> App.Room.Ref = App.Room.start(World.generate(World.Generator.Flat, 4, 10, 6), TICK_MS)

def welcomed(entry: App.Entry) -> Result[App.Welcome]
  case entry
    App.Entry.Welcomed(welcome) -> ok(welcome)
    App.Entry.Refused(reason) -> error("refused: #{reason}")
  end
end

def refusal(entry: App.Entry) -> String
  case entry
    App.Entry.Welcomed(_) -> ""
    App.Entry.Refused(reason) -> reason
  end
end

def join(room: App.Room.Ref, conn: Int, name: String) -> Result[App.Entry]
  App.Room.join(room, conn, name) do |_| nil end
end

def at(x: Int) -> App.Pose = App.Pose(x: x, y: 211, z: 112, yaw: 1, pitch: 2)

def test_a_join_gives_the_id_the_level_and_the_spawn() -> Result[Void]
  room = started()
  welcome = try welcomed(try join(room, 1, "Ann"))
  try Test.eq(welcome.id, 0)
  try Test.eq(welcome.level.width, 4)
  try Test.eq(welcome.snapshot, App.level_packets(welcome.level))
  try Test.eq(welcome.spawn, App.Pose(x: 80, y: 211, z: 112, yaw: 0, pitch: 0))
  try Test.eq((try welcomed(try join(room, 2, "Bob"))).id, 1)
  App.Room.stop(room)
end

def test_a_name_in_use_is_refused_with_our_words_whatever_the_case() -> Result[Void]
  room = started()
  try join(room, 1, "Ann")
  try Test.eq(refusal(try join(room, 2, "aNN")), "name already in use")
  App.Room.stop(room)
end

def test_a_leave_frees_the_name_and_the_id_once() -> Result[Void]
  room = started()
  try join(room, 1, "Ann")
  App.Room.leave(room, 1)
  try Test.eq((try welcomed(try join(room, 2, "Ann"))).id, 0)
  App.Room.leave(room, 1)
  roster = try App.Room.roster(room)
  try Test.eq(Players.count(roster), 1)
  App.Room.stop(room)
end

def test_a_move_replaces_the_pose_of_its_connection_only() -> Result[Void]
  room = started()
  try join(room, 1, "Ann")
  try join(room, 2, "Bob")
  try Test.assert(App.Room.move(room, 1, at(40)), "the room takes the pose")
  roster = try App.Room.roster(room)
  try Test.eq(Players.find(roster, 1).unwrap!.pose, at(40))
  try Test.eq(Players.find(roster, 2).unwrap!.pose.x, 80)
  App.Room.stop(room)
end

def test_a_room_that_is_gone_does_not_take_a_pose() -> Result[Void]
  room = started()
  try App.Room.stop(room)
  Test.assert(not App.Room.move(room, 1, at(40)), "the pose is not taken")
end

# The block answered to an edit is the one of 0x06 at the position; the bytes are what the client's send function got.
def sent_by(room: App.Room.Ref, conn: Int, out: Channel[Bytes]) -> Result[Bytes]
  try App.Room.join(room, conn, "P#{conn}") do |bytes| _ = out.send(bytes, 0) end
  try App.Room.ready(room, conn)
  answer(out)
end

def edit(x: Int, y: Int, z: Int, mode: Int, block: Int) -> App.Edit
  App.Edit(x: x, y: y, z: z, mode: mode, block: block)
end

def answer(out: Channel[Bytes]) -> Result[Bytes] = out.recv(5_000)

def packet_id(out: Channel[Bytes]) -> Result[Int] = ok((try answer(out))[0])

def test_an_accepted_edit_is_answered_with_the_block_and_a_refused_one_with_the_block_that_is_there() -> Result[Void]
  room = started()
  out: Channel[Bytes] = Channel.new()
  try sent_by(room, 1, out)
  try App.Room.edit(room, 1, edit(1, 5, 2, 1, 7))
  try Test.eq(answer(out), ok(hex("06 00 01 00 05 00 02 07")))
  try App.Room.edit(room, 1, edit(1, 5, 2, 1, 200))
  try Test.eq(answer(out), ok(hex("06 00 01 00 05 00 02 07")))
  try App.Room.edit(room, 1, edit(1, 5, 2, 0, 7))
  try Test.eq(answer(out), ok(hex("06 00 01 00 05 00 02 00")))
  try App.Room.edit(room, 1, edit(0, 0, 0, 0, 0))
  try Test.eq(answer(out), ok(hex("06 00 00 00 00 00 00 01")))
  App.Room.stop(room)
end

def test_an_edit_outside_the_level_is_not_answered() -> Result[Void]
  room = started()
  out: Channel[Bytes] = Channel.new()
  try sent_by(room, 1, out)
  try App.Room.edit(room, 1, edit(4, 5, 2, 1, 7))
  try App.Room.roster(room)
  try Test.assert(not out.recv(0).ok?, "nothing was sent")
  App.Room.stop(room)
end

def test_a_player_gets_nothing_while_it_loads_and_what_came_meanwhile_when_it_is_ready() -> Result[Void]
  room = started()
  first: Channel[Bytes] = Channel.new()
  second: Channel[Bytes] = Channel.new()
  try sent_by(room, 1, first)
  try App.Room.join(room, 2, "P2") do |bytes| _ = second.send(bytes, 0) end
  try App.Room.edit(room, 1, edit(1, 5, 2, 1, 7))
  try Test.eq(answer(first), ok(hex("06 00 01 00 05 00 02 07")))
  try Test.assert(not second.recv(0).ok?, "nothing reached the player that loads")
  try App.Room.ready(room, 2)
  try Test.eq(ok((try answer(second)).slice(66, 8)), ok(hex("06 00 01 00 05 00 02 07")))
  try Test.eq(packet_id(first), ok(7))
  App.Room.stop(room)
end

def test_a_pose_reaches_the_other_player_at_a_tick_and_a_leave_despawns_it() -> Result[Void]
  room = started()
  first: Channel[Bytes] = Channel.new()
  second: Channel[Bytes] = Channel.new()
  try sent_by(room, 1, first)
  arrival = try sent_by(room, 2, second)
  try Test.eq(arrival.slice(66, 2), hex("07 00"))
  try Test.eq(packet_id(first), ok(7))
  try Test.assert(App.Room.move(room, 1, at(40)), "the room takes the pose")
  try Test.eq(answer(second), ok(hex("08 00 00 28 00 d3 00 70 01 02")))
  App.Room.leave(room, 1)
  try Test.eq(answer(second), ok(hex("0c 00") + notice("P1 left")))
  try Test.assert(not first.recv(0).ok?, "nobody got its own pose back")
  App.Room.stop(room)
end

def test_a_player_that_joins_later_gets_the_edited_level() -> Result[Void]
  room = started()
  out: Channel[Bytes] = Channel.new()
  try sent_by(room, 1, out)
  try App.Room.edit(room, 1, edit(3, 9, 5, 1, 42))
  welcome = try welcomed(try join(room, 2, "Bob"))
  try Test.eq(World.get(welcome.level, 3, 9, 5), 42)
  App.Room.stop(room)
end

def test_a_join_gets_the_level_made_at_start_and_the_changes_since_as_the_final_state_of_each_block() -> Result[Void]
  room = started()
  out: Channel[Bytes] = Channel.new()
  try sent_by(room, 1, out)
  try App.Room.edit(room, 1, edit(3, 9, 5, 1, 42))
  try App.Room.edit(room, 1, edit(0, 9, 5, 1, 7))
  try App.Room.edit(room, 1, edit(3, 9, 5, 1, 43))
  later: Channel[Bytes] = Channel.new()
  welcome = try welcomed(try App.Room.join(room, 2, "Bob") do |bytes| _ = later.send(bytes, 0) end)
  try Test.eq(welcome.snapshot, App.level_packets(World.generate(World.Generator.Flat, 4, 10, 6)))
  try App.Room.ready(room, 2)
  try Test.eq(ok((try answer(later)).slice(66, 16)), ok(hex("06 00 03 00 09 00 05 2b 06 00 00 00 09 00 05 07")))
  App.Room.stop(room)
end

def test_a_message_reaches_every_player_that_is_shown_with_the_name_of_its_sender() -> Result[Void]
  room = started()
  first: Channel[Bytes] = Channel.new()
  second: Channel[Bytes] = Channel.new()
  try sent_by(room, 1, first)
  try sent_by(room, 2, second)
  try answer(first)
  try App.Room.say(room, 2, "hi")
  line = hex("0d 01") + padded_text("P2: hi", 64)
  try Test.eq(answer(first), ok(line))
  try Test.eq(answer(second), ok(line))
  App.Room.stop(room)
end

# The edit number n of a level of 16 x 16 x 8: a block of its own, over the layer that never changes.
def at_block(n: Int) -> App.Edit = edit(n % 16, 1 + n / 128, (n / 16) % 8, 1, 7)

def packet_of(n: Int) -> Bytes
  block = at_block(n)
  hex("06") + short_bytes(block.x) + short_bytes(block.y) + short_bytes(block.z) + hex("07")
end

def built() -> App.Room.Ref = App.Room.start(World.generate(World.Generator.Flat, 16, 16, 8), TICK_MS)

def edits(room: App.Room.Ref, from: Int, to: Int) -> Result[Void]
  for n in from...to
    try App.Room.edit(room, 1, at_block(n))
  end

  ok()
end

# Joins and leaves with probes until the room hands out another level than `old`: the new snapshot has come.
def renewed_welcome(room: App.Room.Ref, old: Bytes, out: Channel[Bytes]) -> Result[App.Welcome]
  for _ in 0...2_000
    welcome = try welcomed(try App.Room.join(room, 2, "Probe") do |bytes| _ = out.send(bytes, 0) end)
    return ok(welcome) if welcome.snapshot != old

    App.Room.leave(room, 2)
  end

  error("the snapshot was not renewed")
end

def test_the_snapshot_is_renewed_at_the_limit_with_the_edits_made_while_it_was_built_left_as_changes() -> Result[Void]
  room = built()
  out: Channel[Bytes] = Channel.new()
  try sent_by(room, 1, out)
  old = (try welcomed(try join(room, 3, "Old"))).snapshot
  App.Room.leave(room, 3)
  try edits(room, 0, Snapshots.LIMIT + 5)
  probe: Channel[Bytes] = Channel.new()
  welcome = try renewed_welcome(room, old, probe)
  flat = World.generate(World.Generator.Flat, 16, 16, 8)
  level = (0...Snapshots.LIMIT).reduce(flat) do |level, n| World.apply(level, at_block(n)) end
  try Test.eq(welcome.snapshot, App.level_packets(level))
  try App.Room.ready(room, 2)
  changes = Bytes.concat((Snapshots.LIMIT...(Snapshots.LIMIT + 5)).map { |n| packet_of(n) })
  try Test.eq(ok((try answer(probe)).take(66 + 40)), ok(notice("Probe joined") + changes))
  App.Room.stop(room)
end

def test_a_room_stopped_while_it_builds_leaves_no_task() -> Result[Void]
  before = Task.pending_count()
  room = App.Room.start(World.generate(World.Generator.Flat, 256, 64, 256), TICK_MS)
  out: Channel[Bytes] = Channel.new()
  try sent_by(room, 1, out)
  try edits(room, 0, Snapshots.LIMIT)
  try App.Room.stop(room)
  try Test.assert(Task.pending_count() > before, "the build of the level outlives the room")
  Test.assert(tasks_back_to?(before), "no task is left")
end

def test_a_handover_gives_the_level_and_the_rows_changed_since_the_last_one() -> Result[Void]
  room = started()
  out: Channel[Bytes] = Channel.new()
  try sent_by(room, 1, out)
  try App.Room.edit(room, 1, edit(1, 5, 2, 1, 7))
  try App.Room.edit(room, 1, edit(3, 5, 2, 1, 7))
  try App.Room.edit(room, 1, edit(0, 6, 4, 1, 7))
  first = try App.Room.handover(room)
  try Test.eq(first.rows, Set.new([5 * 6 + 2, 6 * 6 + 4]))
  try Test.eq(World.get(first.level, 3, 5, 2), 7)
  try Test.eq((try App.Room.handover(room)).rows, Set.new([]))
  try App.Room.edit(room, 1, edit(2, 5, 2, 1, 8))
  try Test.eq((try App.Room.handover(room)).rows, Set.new([5 * 6 + 2]))
  App.Room.stop(room)
end

def test_an_edit_that_changes_nothing_is_not_handed_over() -> Result[Void]
  room = started()
  out: Channel[Bytes] = Channel.new()
  try sent_by(room, 1, out)
  try App.Room.edit(room, 1, edit(1, 5, 2, 1, 200))
  try App.Room.edit(room, 1, edit(1, 0, 2, 0, 0))
  try App.Room.edit(room, 1, edit(1, 3, 2, 1, 3))
  try Test.eq((try App.Room.handover(room)).rows, Set.new([]))
  App.Room.stop(room)
end

def test_a_dismissal_reaches_every_player_that_joined_the_loading_one_too() -> Result[Void]
  room = started()
  seen: Channel[Bytes] = Channel.new()
  try App.Room.join(room, 1, "Ann") do |bytes| _ = seen.send(bytes, 0) end
  try App.Room.dismiss(room, "Server stopped")
  try Test.eq(seen.recv(1_000), ok(hex("0e") + padded_text("Server stopped", 64)))
  App.Room.stop(room)
end
