import Net from "../../src/net/net"
import Protocol from "../../src/protocol/protocol"
import {joined, read_frame, send, start, tasks_back_to?} from "../support/client"
import {hex} from "../support/hex"
import {encode_client} from "../support/wire"

BATCH = 50
BATCH_ANSWERS = 400
MAX_BATCHES = 10_000
READ_MS = 5_000
DESPAWN = 12

# Edits that each change the cell, so the room sends every one to everybody: the blocks 1 and 2 in turn.
def edits() -> Bytes
  cell = Protocol.BlockEdit(x: 1, y: 5, z: 2, mode: 1, block: 1)
  Bytes.concat((0...BATCH).map { |n| encode_client(Protocol.ClientPacket.Edit(cell.with(block: 1 + n % 2))) })
end

# Sends edits and reads their answers (8 bytes each) until the despawn of the other player comes, so the builder itself
# never falls behind. The byte of the despawn is in no answer, whose bytes are the position and the blocks 1 and 2.
def build_until_despawned(socket: TCP.Socket) -> Result[Int]
  batch = edits()
  batches = 0
  despawned = false
  while not despawned and batches < MAX_BATCHES
    try send(socket, batch)
    owed = BATCH_ANSWERS
    while owed > 0 and not despawned
      read = try TCP.recv_bytes(socket, 65_536, READ_MS)
      owed -= read.length
      despawned = read.index(DESPAWN).some?
    end

    batches += 1
  end

  ok(batches)
end

def test_a_client_that_never_reads_is_dropped_and_the_others_go_on() -> Result[Void]
  before = Task.pending_count()
  options = [
    "--max-outbox-bytes", "8192", "--packet-rate", "1000000", "--width", "4", "--height", "10", "--length", "6",
  ]

  server = start(options)
  slow = try joined(server, "Slow")
  builder = try joined(server, "Builder")
  try read_frame(builder)
  batches = try build_until_despawned(builder)
  try Test.assert(batches < MAX_BATCHES, "the client that does not read was dropped")
  try send(builder, hex("05 00 03 00 06 00 04 01 09"))
  found = false
  while not found
    found = (try TCP.recv_bytes(builder, 65_536, READ_MS)).index(9).some?
  end

  TCP.close(slow)
  try Net.stop(server)
  Test.assert(tasks_back_to?(before), "no task is left")
end
