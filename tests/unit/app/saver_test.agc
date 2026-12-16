import App from "../../../src/app/app"
import World from "../../../src/world/world"
import {hex} from "../../support/hex"

SLOW_MS = 3_600_000
WAIT_MS = 5_000

# A store that sends the numbers of the rows of each save into `saved`, and fails while `broken` has a key.
struct Probe
  saved: Channel[List[Int]]
  broken: ATS[Int, Bool]
  store: World.Store
end

def probe() -> Probe
  saved: Channel[List[Int]] = Channel.new(16)
  broken: ATS[Int, Bool] = ATS.new()
  store = World.Store(
    load: -> { ok(none) },
    create: ->(_level) { ok() },
    save: ->(rows) { recorded(saved, broken, rows) },
    close: -> { nil },
  )

  Probe(saved: saved, broken: broken, store: store)
end

def recorded(saved: Channel[List[Int]], broken: ATS[Int, Bool], rows: Map[Int, Bytes]) -> Result[Void]
  return error("the disk is full") if broken.has_key?(0)

  _ = saved.send(rows.keys, 0)
  ok()
end

def level() -> World.Level = World.generate(2, 4, 3)

# The hand-overs the test queued, one for each call; an empty one when none is left. `calls` counts the calls.
def handing(queue: Channel[Set[Int]], calls: Channel[Bool]) -> Fn[Result[App.Handover]]
  -> {
    _ = calls.send(true, 0)
    ok(App.Handover(level: level(), rows: queue.recv(0).unwrap_or(Set.new([]))))
  }
end

def test_what_is_handed_over_is_saved_with_its_rows_and_nothing_when_nothing_changed() -> Result[Void]
  probe = probe()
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
  probe = probe()
  probe.broken.put(0, true)
  queue: Channel[Set[Int]] = Channel.new(4)
  calls: Channel[Bool] = Channel.new(64)
  try queue.send(Set.new([4]), 0)
  saver = App.Saver.start(probe.store, handing(queue, calls), 1)
  for _call in 0...3
    try calls.recv(WAIT_MS)
  end

  try Test.eq(probe.saved.recv(0).ok?, false)
  try queue.send(Set.new([2]), 0)
  probe.broken.delete(0)
  try Test.eq(probe.saved.recv(WAIT_MS), ok([4, 2]))
  App.Saver.stop(saver)
end

def test_stop_saves_what_changed_since_the_last_period() -> Result[Void]
  probe = probe()
  queue: Channel[Set[Int]] = Channel.new(4)
  calls: Channel[Bool] = Channel.new(64)
  saver = App.Saver.start(probe.store, handing(queue, calls), SLOW_MS)
  try queue.send(Set.new([3]), 0)
  try App.Saver.stop(saver)
  Test.eq(probe.saved.recv(0), ok([3]))
end

def test_a_room_that_is_gone_ends_the_saver_at_stop() -> Result[Void]
  probe = probe()
  saver = App.Saver.start(probe.store, -> { error("address: gone") }, SLOW_MS)
  try App.Saver.stop(saver)
  Test.eq(probe.saved.recv(0).ok?, false)
end
