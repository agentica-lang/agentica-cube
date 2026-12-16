## The level packets that a join sends, and the changes made since they were built. A join never builds the level
## again: it gets these packets and the final state of each block changed since.

import Changes from "changes"

## The changes since the snapshot at which a new one is due: 512 blocks are 4 KiB of packets, less than the 5 KiB of
## the compressed flat level, the smallest a snapshot is, so what a join sends besides it stays the smaller part.
LIMIT = 512

struct Snapshot
  packets: Bytes
  since: Changes.Changes
  building: Optional[Changes.Changes]
end

## The snapshot of a level that has not been changed.
def new(packets: Bytes) -> Snapshot = Snapshot(packets: packets, since: Changes.empty(), building: none)

## A change of a block goes with the snapshot, and with the one being built, if any, which does not have it.
def record(snapshot: Snapshot, packet: Bytes) -> Snapshot
  snapshot.with(
    since: Changes.put(snapshot.since, packet),
    building: snapshot.building.map { |after| Changes.put(after, packet) },
  )
end

## Whether a new snapshot has to be built: the changes are over the limit and none is being built.
def due?(snapshot: Snapshot) -> Bool = snapshot.building.none? and Changes.count(snapshot.since) >= LIMIT

## A new snapshot is being built from the level as it is now: the changes from here on belong to it.
def building(snapshot: Snapshot) -> Snapshot = snapshot.with(building: some(Changes.empty()))

## The new snapshot is the one built, and its changes are those made while it was built.
def renewed(snapshot: Snapshot, packets: Bytes) -> Snapshot
  Snapshot(packets: packets, since: snapshot.building.unwrap!, building: none)
end
