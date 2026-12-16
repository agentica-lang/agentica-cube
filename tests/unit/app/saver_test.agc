import App from "../../../src/app/app"
import World from "../../../src/world/world"
import {hex} from "../../support/hex"

SLOW_MS = 3_600_000
WAIT_MS = 5_000

# A store that sends the numbers of the rows of each try into `attempts` and of each save into `saved`, and fails the
# first `failing` tries.
struct Probe
  attempts: Channel[List[Int]]
  saved: Channel[List[Int]]
  store: World.Store
end

def probe(failing: Int) -> Probe
  attempts: Channel[List[Int]] = Channel.new(16)
  saved: Channel[List[Int]] = Channel.new(16)
  tries: ATS[Int, Int] = ATS.new()
  store = World.Store(
    load: -> { ok(none) },
    create: ->(_level) { ok() },
    save: ->(rows) { recorded(attempts, saved, tries, failing, rows) },
    close: -> { nil },
  )

  Probe(attempts: attempts, saved: saved, store: store)
end

def recorded(
  attempts: Channel[List[Int]],
  saved: Channel[List[Int]],
  tries: ATS[Int, Int],
  failing: Int,
  rows: Map[Int, Bytes],
) -> Result[Void]
  _ = attempts.send(rows.keys, 0)
  return error("the disk is full") if tries.add(0, 1) <= failing

  _ = saved.send(rows.keys, 0)
  ok()
end

def level() -> World.Level = World.generate(World.Generator.Flat, 2, 4, 3)

# The hand-overs the test queued, one for each call; an empty one when none is left. `calls` counts the calls.
def handing(queue: Channel[Set[Int]], calls: Channel[Bool]) -> Fn[Result[App.Handover]]
  -> {
    _ = calls.send(true, 0)
    ok(App.Handover(level: level(), rows: queue.recv(0).unwrap_or(Set.new([]))))
  }
end

def test_what_is_handed_over_is_saved_with_its_rows_and_nothing_when_nothing_changed() -> Result[Void]
  probe = probe(0)
  queue: Channel[Set[Int]] = Channel.new(4)
  calls: Channel[Bool] = Channel.new(64)
  try queue.send(Set.new([4, 1]), 0)
  saver = App.Saver.start(probe.store, handing(queue, calls), 1)
  try Test.eq(probe.saved.recv(WAIT_MS), ok([4, 1]))
  for _call in 0...3
    try calls.recv(WAIT_MS)
  end

  try App.Saver.stop(saver)
  Test.eq(probe.saved.recv(0).ok?, false)
end

def test_the_rows_of_a_failed_save_are_saved_with_the_next_ones() -> Result[Void]
  probe = probe(1)
  queue: Channel[Set[Int]] = Channel.new(4)
  calls: Channel[Bool] = Channel.new(64)
  try queue.send(Set.new([4]), 0)
  try queue.send(Set.new([2]), 0)
  saver = App.Saver.start(probe.store, handing(queue, calls), 1)
  try Test.eq(probe.attempts.recv(WAIT_MS), ok([4]))
  try Test.eq(probe.saved.recv(WAIT_MS), ok([4, 2]))
  App.Saver.stop(saver)
end

def test_a_stop_that_cannot_save_says_how_many_rows_and_does_not_try_again() -> Result[Void]
  probe = probe(1_000)
  queue: Channel[Set[Int]] = Channel.new(4)
  calls: Channel[Bool] = Channel.new(64)
  saver = App.Saver.start(probe.store, handing(queue, calls), SLOW_MS)
  try queue.send(Set.new([3, 5]), 0)
  try Test.eq(App.Saver.stop(saver).message, "2 changed rows were not saved")
  try Test.eq(probe.attempts.recv(0), ok([3, 5]))
  Test.eq(probe.attempts.recv(0).ok?, false)
end

def test_a_saver_that_crashes_is_an_error_at_stop() -> Result[Void]
  queue: Channel[Set[Int]] = Channel.new(4)
  calls: Channel[Bool] = Channel.new(64)
  store = World.Store(
    load: -> { ok(none) },
    create: ->(_level) { ok() },
    save: ->(rows) { crashing(rows) },
    close: -> { nil },
  )

  saver = App.Saver.start(store, handing(queue, calls), SLOW_MS)
  try queue.send(Set.new([3]), 0)
  stopped = App.Saver.stop(saver)
  Test.assert(stopped.message.include?("task crashed"), stopped.message)
end

def crashing(rows: Map[Int, Bytes]) -> Result[Void]
  _ = rows.get(999).unwrap!
  ok()
end

def test_stop_saves_what_changed_since_the_last_period() -> Result[Void]
  probe = probe(0)
  queue: Channel[Set[Int]] = Channel.new(4)
  calls: Channel[Bool] = Channel.new(64)
  saver = App.Saver.start(probe.store, handing(queue, calls), SLOW_MS)
  try queue.send(Set.new([3]), 0)
  try App.Saver.stop(saver)
  Test.eq(probe.saved.recv(0), ok([3]))
end

def test_a_room_that_does_not_answer_at_the_last_save_is_an_error() -> Result[Void]
  probe = probe(0)
  saver = App.Saver.start(probe.store, -> { error("actor: timeout") }, SLOW_MS)
  stopped = App.Saver.stop(saver)
  try Test.eq(stopped.message, "the room did not answer at the last save: its changed rows were not saved")
  Test.eq(probe.saved.recv(0).ok?, false)
end

def test_a_room_that_answers_at_a_stop_with_nothing_changed_is_a_clean_stop() -> Result[Void]
  probe = probe(0)
  queue: Channel[Set[Int]] = Channel.new(4)
  calls: Channel[Bool] = Channel.new(64)
  saver = App.Saver.start(probe.store, handing(queue, calls), SLOW_MS)
  try App.Saver.stop(saver)
  Test.eq(probe.attempts.recv(0).ok?, false)
end
