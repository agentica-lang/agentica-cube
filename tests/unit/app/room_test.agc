import Players from "../../../src/players/players"
import App from "../../../src/app/app"
import World from "../../../src/world/world"
import {hex} from "../../support/hex"

def started() -> App.Room.Ref = App.Room.start(App.flat_level(4, 10, 6))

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
def sent_by(room: App.Room.Ref, conn: Int, out: Channel[Bytes]) -> Result[Void]
  try App.Room.join(room, conn, "P#{conn}") do |bytes| _ = out.send(bytes, 0) end
  ok()
end

def edit(x: Int, y: Int, z: Int, mode: Int, block: Int) -> App.Edit
  App.Edit(x: x, y: y, z: z, mode: mode, block: block)
end

def answer(out: Channel[Bytes]) -> Result[Bytes] = out.recv(5_000)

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

def test_an_edit_outside_the_level_or_from_a_connection_that_is_not_in_the_room_is_not_answered() -> Result[Void]
  room = started()
  out: Channel[Bytes] = Channel.new()
  try sent_by(room, 1, out)
  try App.Room.edit(room, 1, edit(4, 5, 2, 1, 7))
  try App.Room.edit(room, 9, edit(1, 5, 2, 1, 7))
  App.Room.leave(room, 1)
  try App.Room.edit(room, 1, edit(1, 5, 2, 1, 7))
  try App.Room.roster(room)
  try Test.assert(not out.recv(0).ok?, "nothing was sent")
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
