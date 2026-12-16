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

def test_a_full_room_refuses_the_next_player() -> Result[Void]
  room = started()
  for conn in 0...127
    try welcomed(try App.Room.join(room, conn, "p#{conn}"))
  end

  try Test.eq(refusal(try App.Room.join(room, 500, "late")), "server is full")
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
  App.Room.move(room, 1, at(40))
  App.Room.move(room, 9, at(50))
  roster = try App.Room.roster(room)
  try Test.eq(Players.find(roster, 1).unwrap!.pose, at(40))
  try Test.eq(Players.find(roster, 2).unwrap!.pose.x, 80)
  try Test.assert(Players.find(roster, 9).none?, "a move does not make a player")
  App.Room.stop(room)
end
