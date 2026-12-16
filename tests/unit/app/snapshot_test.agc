import Changes from "../../../src/app/changes"
import Snapshots from "../../../src/app/snapshot"
import {short_bytes, ubyte_bytes} from "../../../src/protocol/numbers"
import {hex} from "../../support/hex"

LEVEL = "level packets".bytes
NEXT = "next level packets".bytes

# A change of the block at x = n.
def change(n: Int, block: Int) -> Bytes = hex("06") + short_bytes(n) + hex("00 05 00 02") + ubyte_bytes(block)

def changed(snapshot: Snapshots.Snapshot, count: Int) -> Snapshots.Snapshot
  (0...count).reduce(snapshot) do |current, n| Snapshots.record(current, change(n, 7)) end
end

def since(snapshot: Snapshots.Snapshot) -> List[Bytes] = Changes.packets(snapshot.since)

def test_a_snapshot_without_changes_is_not_due() -> Result[Void]
  snapshot = Snapshots.new(LEVEL)
  try Test.eq(snapshot.packets, LEVEL)
  try Test.eq(since(snapshot), [])
  Test.assert(not Snapshots.due?(snapshot), "nothing to renew")
end

def test_a_block_changed_again_and_back_is_one_change_with_its_last_value() -> Result[Void]
  snapshot = Snapshots.record(Snapshots.new(LEVEL), change(3, 7))
  snapshot = Snapshots.record(snapshot, change(3, 8))
  snapshot = Snapshots.record(snapshot, change(3, 1))
  Test.eq(since(snapshot), [change(3, 1)])
end

def test_it_is_due_at_the_limit_of_distinct_blocks_and_not_before() -> Result[Void]
  try Test.assert(not Snapshots.due?(changed(Snapshots.new(LEVEL), Snapshots.LIMIT - 1)), "one short")
  Test.assert(Snapshots.due?(changed(Snapshots.new(LEVEL), Snapshots.LIMIT)), "at the limit")
end

def test_the_same_blocks_changed_over_and_over_never_make_it_due() -> Result[Void]
  snapshot = Snapshots.new(LEVEL)
  for round in 0...3
    snapshot = (0...(Snapshots.LIMIT - 1)).reduce(snapshot) do |current, n|
      Snapshots.record(current, change(n, round))
    end
  end

  try Test.eq(Changes.count(snapshot.since), Snapshots.LIMIT - 1)
  Test.assert(not Snapshots.due?(snapshot), "the blocks are the same")
end

def test_it_is_not_due_while_a_snapshot_is_being_built() -> Result[Void]
  snapshot = Snapshots.building(changed(Snapshots.new(LEVEL), Snapshots.LIMIT))
  Test.assert(not Snapshots.due?(snapshot), "one build at a time")
end

def test_the_new_snapshot_has_the_changes_made_while_it_was_built_and_none_before() -> Result[Void]
  snapshot = Snapshots.building(changed(Snapshots.new(LEVEL), Snapshots.LIMIT))
  snapshot = Snapshots.record(snapshot, change(1_000, 9))
  try Test.eq(Changes.count(snapshot.since), Snapshots.LIMIT + 1)
  renewed = Snapshots.renewed(snapshot, NEXT)
  try Test.eq(renewed.packets, NEXT)
  try Test.eq(since(renewed), [change(1_000, 9)])
  Test.assert(not Snapshots.due?(renewed), "nothing is due after a renewal")
end

def test_a_block_changed_before_and_during_the_build_keeps_its_last_value_in_the_new_snapshot() -> Result[Void]
  snapshot = Snapshots.building(Snapshots.record(Snapshots.new(LEVEL), change(3, 7)))
  snapshot = Snapshots.record(snapshot, change(3, 8))
  try Test.eq(since(snapshot), [change(3, 8)])
  Test.eq(since(Snapshots.renewed(snapshot, NEXT)), [change(3, 8)])
end

def test_a_build_without_changes_gives_a_new_snapshot_without_changes() -> Result[Void]
  renewed = Snapshots.renewed(Snapshots.building(changed(Snapshots.new(LEVEL), Snapshots.LIMIT)), NEXT)
  Test.eq(since(renewed), [])
end

def test_a_second_renewal_follows_the_first_when_the_changes_made_meanwhile_pass_the_limit() -> Result[Void]
  snapshot = Snapshots.building(changed(Snapshots.new(LEVEL), Snapshots.LIMIT))
  snapshot = (0...Snapshots.LIMIT).reduce(snapshot) do |current, n| Snapshots.record(current, change(2_000 + n, 5)) end
  renewed = Snapshots.renewed(snapshot, NEXT)
  try Test.assert(Snapshots.due?(renewed), "due again at once")
  again = Snapshots.renewed(Snapshots.building(renewed), "third".bytes)
  try Test.eq(again.packets, "third".bytes)
  Test.eq(since(again), [])
end
