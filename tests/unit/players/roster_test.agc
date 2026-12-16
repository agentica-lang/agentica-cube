import Players from "../../../src/players/players"

def spawn() -> Players.Pose = Players.Pose(x: 80, y: 211, z: 112, yaw: 0, pitch: 0)

def joined(roster: Players.Roster, conn: Int, name: String) -> Result[Players.Joined]
  Players.join(roster, conn, name, spawn())
end

def test_ids_are_given_from_zero_in_order() -> Result[Void]
  first = try joined(Players.new_roster(), 10, "Ann")
  second = try joined(first.roster, 11, "Bob")
  try Test.eq(first.id, 0)
  try Test.eq(second.id, 1)
  try Test.eq(Players.count(second.roster), 2)
  Test.eq(Players.find(second.roster, 11).unwrap!.name, "Bob")
end

def test_a_name_is_taken_whatever_the_case() -> Result[Void]
  roster = (try joined(Players.new_roster(), 1, "Steve")).roster
  for name in ["Steve", "steve", "STEVE", "sTEVE"]
    try Test.eq(joined(roster, 2, name).message, "name already in use")
  end

  Test.assert(joined(roster, 2, "Steve2").ok?, "another name")
end

def test_the_roster_holds_127_players_and_refuses_the_next() -> Result[Void]
  roster = Players.new_roster()
  for conn in 0...127
    joining = try joined(roster, conn, "p#{conn}")
    try Test.eq(joining.id, conn)
    roster = joining.roster
  end

  try Test.eq(Players.count(roster), 127)
  Test.eq(joined(roster, 200, "late").message, "server is full")
end

def test_a_freed_id_is_reused_lowest_first() -> Result[Void]
  roster = Players.new_roster()
  for conn in 0...5
    roster = (try joined(roster, conn, "p#{conn}")).roster
  end

  roster = Players.leave(Players.leave(roster, 3), 1)
  again = try joined(roster, 20, "q")
  try Test.eq(again.id, 1)
  Test.eq((try joined(again.roster, 21, "r")).id, 3)
end

def test_a_name_is_free_again_after_the_player_leaves() -> Result[Void]
  roster = (try joined(Players.new_roster(), 1, "Steve")).roster
  Test.assert(joined(Players.leave(roster, 1), 2, "steve").ok?, "the name is free")
end

def test_a_leave_of_a_connection_that_is_gone_changes_nothing() -> Result[Void]
  roster = (try joined(Players.new_roster(), 1, "Ann")).roster
  once = Players.leave(roster, 1)
  try Test.eq(Players.count(once), 0)
  try Test.eq(Players.count(Players.leave(once, 1)), 0)
  Test.eq(Players.count(Players.leave(roster, 99)), 1)
end

def test_a_late_leave_keeps_the_new_holder_of_the_same_name_and_id() -> Result[Void]
  first = (try joined(Players.new_roster(), 1, "Ann")).roster
  second = try joined(Players.leave(first, 1), 2, "Ann")
  try Test.eq(second.id, 0)
  after = Players.leave(second.roster, 1)
  try Test.eq(Players.count(after), 1)
  Test.eq(Players.find(after, 2).unwrap!.id, 0)
end

def test_a_new_player_stands_at_the_spawn_and_a_move_replaces_the_pose() -> Result[Void]
  roster = (try joined(Players.new_roster(), 1, "Ann")).roster
  try Test.eq(Players.find(roster, 1).unwrap!.pose, spawn())
  pose = Players.Pose(x: 5, y: -6, z: 7, yaw: 8, pitch: 9)
  Test.eq(Players.find(Players.move(roster, 1, pose), 1).unwrap!.pose, pose)
end

def test_a_move_of_a_connection_that_is_gone_changes_nothing() -> Result[Void]
  roster = (try joined(Players.new_roster(), 1, "Ann")).roster
  moved = Players.move(roster, 99, Players.Pose(x: 5, y: 6, z: 7, yaw: 8, pitch: 9))
  try Test.eq(Players.count(moved), 1)
  Test.assert(Players.find(moved, 99).none?, "no player appears")
end
