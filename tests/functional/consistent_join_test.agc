import Snapshots from "../../src/app/snapshot"
import Net from "../../src/net/net"
import Protocol from "../../src/protocol/protocol"
import {read_short, ubyte_bytes} from "../../src/protocol/numbers"
import {
  connect, identify_as, players_online?, read_arrival, read_frame, read_join, READ_TIMEOUT_MS, send, start,
  tasks_back_to?,
} from "../support/client"
import {hex} from "../support/hex"
import {encode_client, level_stream, ClientPacket} from "../support/wire"

WIDTH = 256
CELLS = 3
MAX_BATCHES = 100
BATCH = 5
BUILD_Y = 6
WARM = Snapshots.LIMIT + 1

struct Builder
  socket: TCP.Socket
  stop: Channel[Bool]
end

# What a client has after the packets of its join and the changes that follow: the level it was sent, and the
# changes it applied after the level came (before, a client has no level to change).
struct Seen
  chunks: List[Bytes]
  has_level: Bool
  changes: Map[Int, Int]
end

# Every edit changes its cell: the cells are set again and again, each time with another block, so an update applied
# out of order or lost shows in the level. The last edit tells the reader that it has everything.
def edit(n: Int) -> Protocol.BlockEdit
  Protocol.BlockEdit(x: n % CELLS, y: BUILD_Y, z: 0, mode: 1, block: 1 + (n / CELLS) % 49)
end

# A block of its own for each of the first edits, which the room keeps as changes since its snapshot until there are
# enough for a new one.
def warm(n: Int) -> Protocol.BlockEdit = Protocol.BlockEdit(x: n % WIDTH, y: 5, z: n / WIDTH, mode: 1, block: 7)

def last_edit() -> Protocol.BlockEdit = Protocol.BlockEdit(x: 255, y: 63, z: 255, mode: 1, block: 49)

def packet(edit: Protocol.BlockEdit) -> Bytes = encode_client(ClientPacket.Edit(edit))

# The answers to the warm edits, then edits without pause until the joining player has a change after its level: a
# batch, then its answers, which keep the pace of the room. The last edit is sent in any case. The bound keeps the test
# within the step budget of a test file.
def build(builder: Builder) -> Result[Void]
  try read_answers(builder.socket, WARM)
  batches = 0
  while batches < MAX_BATCHES and not builder.stop.closed?
    first = batches * BATCH
    try send(builder.socket, Bytes.concat((first...(first + BATCH)).map { |n| packet(edit(n)) }))
    try read_answers(builder.socket, BATCH)
    batches += 1
  end

  try send(builder.socket, packet(last_edit()))
  read_answers(builder.socket, 1)
end

# Waits for `count` block changes.
def read_answers(socket: TCP.Socket, count: Int) -> Result[Void]
  left = count
  while left > 0
    if (try read_frame(socket))[0] == 6
      left -= 1
    end
  end

  ok()
end

def index(frame: Bytes) -> Int = (read_short(frame, 3) * WIDTH + read_short(frame, 5)) * WIDTH + read_short(frame, 1)

def seen(seen: Seen, frame: Bytes) -> Seen
  case frame[0]
    2 -> Seen(chunks: [], has_level: false, changes: {})
    3 -> seen.with(chunks: seen.chunks.push(frame))
    4 -> seen.with(has_level: true)
    6 if seen.has_level -> seen.with(changes: seen.changes.put(index(frame), frame[7]))
    _ -> seen
  end
end

# The blocks of the level with the changes in place, in one pass over the changed positions.
def with_changes(blocks: Bytes, changes: Map[Int, Int]) -> Bytes
  pieces: List[Bytes] = []
  from = 0
  for at in changes.keys.sort
    pieces = pieces.push(blocks.slice(from, at - from)).push(ubyte_bytes(changes.get(at).unwrap!))
    from = at + 1
  end

  Bytes.concat(pieces.push(blocks.drop(from)))
end

# Reads the packets of a join and what follows until the last edit arrives: the level with the changes applied, and
# how many positions changed after the level (the last edit is one).
def levels_until_last_edit(socket: TCP.Socket, stop: Channel[Bool]) -> Result[Seen]
  state = Seen(chunks: [], has_level: false, changes: {})
  frame = "".bytes
  while frame != last_edit_frame()
    frame = try read_frame(socket)
    state = seen(state, frame)
    if state.has_level and frame[0] == 6 and read_short(frame, 3) == BUILD_Y
      stop.close
    end
  end

  ok(state)
end

def last_edit_frame() -> Bytes = hex("06 00 ff 00 3f 00 ff 31")

def test_a_player_that_joins_while_another_builds_ends_with_the_level_of_the_room() -> Result[Void]
  before = Task.pending_count()
  server = start(["--packet-rate", "1000000"])
  ann = connect(server)
  try send(ann, identify_as("Ann"))
  first = try level_stream(try read_arrival(ann))
  stop: Channel[Bool] = Channel.new()
  # The room has to build a new snapshot as Bob joins: its level is the old one and the changes since, or the new one.
  try send(ann, Bytes.concat((0...WARM).map { |n| packet(warm(n)) }))
  bob = connect(server)
  try send(bob, identify_as("Bob"))
  # Every edit of the builder comes after the join of Bob, so Bob gets some after its level whatever the timing.
  try Test.assert(players_online?(server, 2), "Bob is in the room")
  builder = Task.spawn(&build, Builder(socket: ann, stop: stop))
  state = try levels_until_last_edit(bob, stop)
  try Test.assert(Task.await(builder).ok?, "the builder sent every edit")
  live = state.changes.keys.select { |at| at / (WIDTH * WIDTH) == BUILD_Y }
  try Test.assert(not live.empty?, "Bob got an edit of the builder after its level besides the last edit")
  room = try join_renewed(server, first)
  level = with_changes((try level_stream(state.chunks)).drop(4), state.changes)
  try Test.assert(level == room, "the level of the player is the level of the room")
  try Net.stop(server)
  Test.assert(tasks_back_to?(before), "no task is left")
end

# The level of a player that joins when the room has a new snapshot, with the changes that follow it: they end when it
# is shown the player Ann. A player that gets the level of the first join, the snapshot of the start, is not it.
def join_renewed(server: Net.Server, first: Bytes) -> Result[Bytes]
  deadline = Time.monotonic_ms() + READ_TIMEOUT_MS
  probe = 0
  while Time.monotonic_ms() < deadline
    probe += 1
    client = connect(server)
    try send(client, identify_as("Cid#{probe}"))
    frames = try read_join(client)
    stream = try level_stream(frames)
    if stream == first
      TCP.close(client)
      next
    end

    state = Seen(chunks: [], has_level: false, changes: {})
    for frame in frames
      state = seen(state, frame)
    end

    frame = try read_frame(client)
    while frame[0] != 7
      state = seen(state, frame)
      frame = try read_frame(client)
    end

    return ok(with_changes(stream.drop(4), state.changes))
  end

  error("the snapshot was not renewed")
end
