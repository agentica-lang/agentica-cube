## The level on the wire: a 4-byte count and the blocks, gzip, cut in chunks of a chunk packet.

import Binary from "std/binary"
import {CHUNK_SIZE} from "encode"
import {LevelChunk} from "packets"

## The chunks that carry the blocks. The gzip goes through Lazy because the one-shot form refuses over 1 MiB.
## Gzip of bytes in memory fails only through a bug, so it halts.
def level_chunks(blocks: Bytes) -> List[LevelChunk]
  payload = Binary.write_u32_be(blocks.length.to_uint32!) + blocks
  compressed = Bytes.concat([payload].lazy.gzip().to_a.unwrap!)
  cut(compressed)
end

## The data in chunks of at most 1,024 bytes, with the percent sent so far; the last one says 100.
def cut(data: Bytes) -> List[LevelChunk]
  count = (data.length + CHUNK_SIZE - 1) / CHUNK_SIZE
  (0...count).map do |index|
    LevelChunk(data: data.drop(index * CHUNK_SIZE).take(CHUNK_SIZE), percent: ((index + 1) * 100) / count)
  end
end
