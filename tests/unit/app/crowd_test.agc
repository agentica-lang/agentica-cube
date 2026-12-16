import Changes from "../../../src/app/changes"
import Crowds from "../../../src/app/crowd"
import Players from "../../../src/players/players"
import {hex, notice, padded_text, said} from "../../support/hex"

def pose(x: Int) -> Players.Pose = Players.Pose(x: x, y: 211, z: 112, yaw: 1, pitch: 2)

def to(conn: Int, bytes: Bytes) -> Crowds.Delivery = Crowds.Delivery(conn: conn, bytes: bytes)

# 0x07 of a player standing at x 80 with yaw 1 and pitch 2, and 0x08 of the same at another x.
def spawned(id: String, name: String, x: String) -> Bytes
  hex("07 #{id}") + padded_text(name, 64) + hex("#{x} 00 d3 00 70 01 02")
end

def moved(id: String, x: String) -> Bytes = hex("08 #{id} #{x} 00 d3 00 70 01 02")

def block(block: String) -> Bytes = hex("06 00 01 00 05 00 02 #{block}")

def other(block: String) -> Bytes = hex("06 00 02 00 05 00 02 #{block}")

# The crowd of the connections 1, 2 and so on, which join in order with the names Ann, Bob, Cid, Dee: all loading.
def loading(count: Int) -> Result[Crowds.Crowd]
  crowd = Crowds.new_crowd()
  names = ["Ann", "Bob", "Cid", "Dee"]
  for conn in 1..count
    crowd = (try Crowds.join(crowd, conn, names[conn - 1], pose(80), Changes.empty())).crowd
  end

  ok(crowd)
end

# The same, with every player ready.
def shown(count: Int) -> Result[Crowds.Crowd]
  crowd = try loading(count)
  for conn in 1..count
    crowd = Crowds.ready(crowd, conn).crowd
  end

  ok(crowd)
end

def test_a_loading_player_has_an_id_and_is_shown_to_nobody() -> Result[Void]
  crowd = try loading(2)
  try Test.eq(Players.count(Crowds.roster(crowd)), 2)
  Test.eq(Players.find(Crowds.roster(crowd), 2).unwrap!.id, 1)
end

def test_a_player_that_is_ready_is_shown_to_the_others_and_gets_them() -> Result[Void]
  crowd = try shown(1)
  joined = (try Crowds.join(crowd, 2, "Bob", pose(80), Changes.empty())).crowd
  update = Crowds.ready(joined, 2)
  try Test.eq(
    update.deliveries,
    [
      to(2, notice("Bob joined") + spawned("00", "Ann", "00 50")),
      to(1, spawned("01", "Bob", "00 50") + notice("Bob joined")),
    ],
  )

  Test.eq(Crowds.ready(update.crowd, 2).deliveries, [])
end

def test_the_others_are_seen_at_their_current_pose() -> Result[Void]
  crowd = Crowds.move(try shown(1), 1, pose(40))
  joined = (try Crowds.join(crowd, 2, "Bob", pose(80), Changes.empty())).crowd
  Test.eq(
    Crowds.ready(joined, 2).deliveries,
    [
      to(2, notice("Bob joined") + spawned("00", "Ann", "00 28")),
      to(1, spawned("01", "Bob", "00 50") + notice("Bob joined")),
    ],
  )
end

def test_two_players_that_load_together_are_shown_when_the_second_is_ready() -> Result[Void]
  crowd = try loading(2)
  first = Crowds.ready(crowd, 1)
  try Test.eq(first.deliveries, [to(1, notice("Ann joined"))])
  Test.eq(
    Crowds.ready(first.crowd, 2).deliveries,
    [
      to(2, notice("Bob joined") + spawned("00", "Ann", "00 50")),
      to(1, spawned("01", "Bob", "00 50") + notice("Bob joined")),
    ],
  )
end

def test_a_block_change_goes_to_the_players_that_are_ready_and_waits_for_the_loading() -> Result[Void]
  crowd = Crowds.ready(try loading(2), 1).crowd
  update = Crowds.changed(crowd, block("07"))
  try Test.eq(update.deliveries, [to(1, block("07"))])
  Test.eq(
    Crowds.ready(update.crowd, 2).deliveries.map { |delivery| delivery.bytes }[0],
    notice("Bob joined") + block("07") + spawned("00", "Ann", "00 50"),
  )
end

def test_what_waits_for_a_loading_player_is_the_final_state_of_each_block() -> Result[Void]
  crowd = Crowds.ready(try loading(2), 1).crowd
  crowd = Crowds.changed(crowd, block("07")).crowd
  crowd = Crowds.changed(crowd, other("09")).crowd
  crowd = Crowds.changed(crowd, block("08")).crowd
  crowd = Crowds.changed(crowd, block("07")).crowd
  Test.eq(
    Crowds.ready(crowd, 2).deliveries[0],
    to(2, notice("Bob joined") + block("07") + other("09") + spawned("00", "Ann", "00 50")),
  )
end

def test_a_player_that_joins_gets_the_changes_its_level_lacks_and_the_later_ones_replace_them() -> Result[Void]
  lacking = Changes.put(Changes.put(Changes.empty(), block("07")), other("09"))
  crowd = (try Crowds.join(Crowds.new_crowd(), 1, "Ann", pose(80), lacking)).crowd
  crowd = Crowds.changed(crowd, block("08")).crowd
  Test.eq(Crowds.ready(crowd, 1).deliveries, [to(1, notice("Ann joined") + block("08") + other("09"))])
end

def test_a_player_that_joins_without_lacking_changes_gets_none() -> Result[Void]
  Test.eq(Crowds.ready(try loading(1), 1).deliveries, [to(1, notice("Ann joined"))])
end

def test_an_answer_goes_to_its_player_only() -> Result[Void]
  crowd = try shown(2)
  Test.eq(Crowds.answer(crowd, 2, block("07")).deliveries, [to(2, block("07"))])
end

def test_a_player_that_leaves_is_despawned_for_the_players_that_are_ready_only() -> Result[Void]
  crowd = Crowds.ready(try loading(3), 2).crowd
  crowd = Crowds.ready(crowd, 1).crowd
  update = Crowds.leave(crowd, 1)
  try Test.eq(update.deliveries, [to(2, hex("0c 00") + notice("Ann left"))])
  Test.eq(Players.count(Crowds.roster(update.crowd)), 2)
end

def test_a_player_that_leaves_while_loading_was_never_shown() -> Result[Void]
  crowd = Crowds.ready(try loading(2), 1).crowd
  update = Crowds.leave(crowd, 2)
  try Test.eq(update.deliveries, [])
  try Test.eq(Crowds.ready(update.crowd, 2).deliveries, [])
  Test.eq(Crowds.leave(update.crowd, 2).deliveries, [])
end

def test_a_despawn_goes_out_before_the_spawn_that_reuses_its_id() -> Result[Void]
  crowd = try shown(2)
  left = Crowds.leave(crowd, 1)
  again = try Crowds.join(left.crowd, 3, "Cid", pose(80), Changes.empty())
  try Test.eq(again.id, 0)
  arrived = Crowds.ready(again.crowd, 3)
  try Test.eq(left.deliveries, [to(2, hex("0c 00") + notice("Ann left"))])
  Test.eq(
    arrived.deliveries,
    [
      to(3, notice("Cid joined") + spawned("01", "Bob", "00 50")),
      to(2, spawned("00", "Cid", "00 50") + notice("Cid joined")),
    ],
  )
end

def test_a_tick_without_a_move_sends_nothing() -> Result[Void] = Test.eq(Crowds.tick(try shown(3)).deliveries, [])

def test_a_mover_is_sent_to_the_others_and_not_to_itself() -> Result[Void]
  crowd = Crowds.move(try shown(3), 2, pose(40))
  update = Crowds.tick(crowd)
  Test.eq(update.deliveries, [to(1, moved("01", "00 28")), to(3, moved("01", "00 28"))])
end

def test_the_second_tick_sends_nothing_and_a_mover_is_sent_once_with_its_latest_pose() -> Result[Void]
  crowd = Crowds.move(Crowds.move(try shown(2), 2, pose(40)), 2, pose(41))
  update = Crowds.tick(crowd)
  try Test.eq(update.deliveries, [to(1, moved("01", "00 29"))])
  Test.eq(Crowds.tick(update.crowd).deliveries, [])
end

def test_several_movers_make_one_send_each_and_nobody_gets_its_own_pose() -> Result[Void]
  crowd = Crowds.move(Crowds.move(try shown(3), 1, pose(10)), 2, pose(20))
  update = Crowds.tick(crowd)
  try Test.eq(update.deliveries.map { |delivery| delivery.conn }, [1, 2, 3])
  try Test.eq(update.deliveries[0].bytes, moved("01", "00 14"))
  try Test.eq(update.deliveries[1].bytes, moved("00", "00 0a"))
  Test.eq(update.deliveries[2].bytes, moved("00", "00 0a") + moved("01", "00 14"))
end

def test_a_mover_gets_exactly_the_poses_of_the_other_movers_in_order() -> Result[Void]
  crowd = Crowds.move(Crowds.move(Crowds.move(try shown(4), 1, pose(10)), 2, pose(20)), 3, pose(30))
  update = Crowds.tick(crowd)
  first = moved("00", "00 0a")
  second = moved("01", "00 14")
  third = moved("02", "00 1e")
  Test.eq(
    update.deliveries,
    [to(1, second + third), to(2, first + third), to(3, first + second), to(4, first + second + third)],
  )
end

def test_movers_apart_get_each_other_and_a_player_between_them_gets_both() -> Result[Void]
  crowd = Crowds.move(Crowds.move(try shown(4), 1, pose(10)), 3, pose(30))
  first = moved("00", "00 0a")
  third = moved("02", "00 1e")
  Test.eq(Crowds.tick(crowd).deliveries, [to(1, third), to(2, first + third), to(3, first), to(4, first + third)])
end

def test_a_loading_mover_between_two_movers_is_skipped() -> Result[Void]
  ready = [1, 2, 4].reduce(try loading(4)) do |crowd, conn| Crowds.ready(crowd, conn).crowd end
  crowd = Crowds.move(Crowds.move(Crowds.move(ready, 2, pose(20)), 3, pose(30)), 4, pose(40))
  second = moved("01", "00 14")
  fourth = moved("03", "00 28")
  Test.eq(Crowds.tick(crowd).deliveries, [to(1, second + fourth), to(2, fourth), to(4, second)])
end

def test_a_tick_where_only_a_loading_player_moved_sends_nothing() -> Result[Void]
  joined = try Crowds.join(try shown(2), 3, "Cid", pose(80), Changes.empty())
  update = Crowds.tick(Crowds.move(joined.crowd, 3, pose(30)))
  try Test.eq(update.deliveries, [])
  Test.eq(Crowds.tick(update.crowd).deliveries, [])
end

def test_a_player_that_loads_gets_no_pose_while_one_that_is_shown_moves() -> Result[Void]
  crowd = Crowds.move(Crowds.ready(try loading(2), 1).crowd, 1, pose(40))
  try Test.eq(Crowds.tick(crowd).deliveries, [])
  Test.eq(
    Crowds.ready(crowd, 2).deliveries,
    [
      to(2, notice("Bob joined") + spawned("00", "Ann", "00 28")),
      to(1, spawned("01", "Bob", "00 50") + notice("Bob joined")),
    ],
  )
end

def test_a_player_that_left_before_the_tick_is_not_sent() -> Result[Void]
  crowd = Crowds.move(try shown(3), 2, pose(40))
  left = Crowds.leave(crowd, 2)
  try Test.eq(Crowds.tick(left.crowd).deliveries, [])
  Test.eq(Crowds.tick(Crowds.move(left.crowd, 2, pose(5))).deliveries, [])
end

def test_a_line_goes_to_every_player_that_is_shown_the_sender_included() -> Result[Void]
  crowd = Crowds.ready(try loading(3), 1).crowd
  crowd = Crowds.ready(crowd, 2).crowd
  Test.eq(Crowds.say(crowd, 2, "hello").deliveries, [to(1, said("01", "Bob: hello")), to(2, said("01", "Bob: hello"))])
end

def test_a_player_that_loads_misses_a_line_and_it_is_not_kept_for_it() -> Result[Void]
  crowd = Crowds.ready(try loading(2), 1).crowd
  update = Crowds.say(crowd, 1, "hello")
  try Test.eq(update.deliveries, [to(1, said("00", "Ann: hello"))])
  Test.eq(Crowds.ready(update.crowd, 2).deliveries[0], to(2, notice("Bob joined") + spawned("00", "Ann", "00 50")))
end

def test_a_long_line_is_two_packets_in_one_delivery_and_an_empty_one_nothing() -> Result[Void]
  crowd = try shown(1)
  try Test.eq(Crowds.say(crowd, 1, "a" * 64).deliveries, [to(1, said("00", "Ann: " + "a" * 59) + said("00", "aaaaa"))])
  try Test.eq(Crowds.say(crowd, 1, " &c ").deliveries, [])
  Test.eq(Crowds.say(crowd, 9, "hello").deliveries, [])
end

def test_a_player_that_was_never_shown_leaves_without_a_notice_and_one_that_was_gets_none_for_itself() -> Result[Void]
  crowd = Crowds.ready(try loading(2), 1).crowd
  try Test.eq(Crowds.leave(crowd, 2).deliveries, [])
  Test.eq(Crowds.leave(crowd, 1).deliveries, [])
end
