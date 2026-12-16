import Players from "../../../src/players/players"
import App from "../../../src/app/app"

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

def at(x: Int) -> App.Pose = App.Pose(x: x, y: 211, z: 112, yaw: 1, pitch: 2)

def test_a_join_gives_the_id_the_level_and_the_spawn() -> Result[Void]
  room = started()
  welcome = try welcomed(try App.Room.join(room, 1, "Ann"))
  try Test.eq(welcome.id, 0)
  try Test.eq(welcome.level.width, 4)
  try Test.eq(welcome.spawn, App.Pose(x: 80, y: 211, z: 112, yaw: 0, pitch: 0))
  try Test.eq((try welcomed(try App.Room.join(room, 2, "Bob"))).id, 1)
  App.Room.stop(room)
end

def test_a_name_in_use_is_refused_with_our_words_whatever_the_case() -> Result[Void]
  room = started()
  try App.Room.join(room, 1, "Ann")
  try Test.eq(refusal(try App.Room.join(room, 2, "aNN")), "name already in use")
  App.Room.stop(room)
end

def test_a_leave_frees_the_name_and_the_id_once() -> Result[Void]
  room = started()
  try App.Room.join(room, 1, "Ann")
  App.Room.leave(room, 1)
  try Test.eq((try welcomed(try App.Room.join(room, 2, "Ann"))).id, 0)
  App.Room.leave(room, 1)
  roster = try App.Room.roster(room)
  try Test.eq(Players.count(roster), 1)
  App.Room.stop(room)
end

def test_a_move_replaces_the_pose_of_its_connection_only() -> Result[Void]
  room = started()
  try App.Room.join(room, 1, "Ann")
  try App.Room.join(room, 2, "Bob")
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
