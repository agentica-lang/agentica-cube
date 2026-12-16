## The final state of the blocks changed since some moment: the last 0x06 packet of each position, not a log.

struct Changes
  private

  latest: Map[Bytes, Bytes]
end

def empty() -> Changes = Changes(latest: {})

## The packet 0x06 replaces the one of its position: bytes 1 to 6 are the position.
def put(changes: Changes, packet: Bytes) -> Changes
  changes.with(latest: changes.latest.put(packet.slice(1, 6), packet))
end

def count(changes: Changes) -> Int = changes.latest.size

def packets(changes: Changes) -> List[Bytes] = changes.latest.values
