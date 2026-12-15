## The incremental reader over the bytes of a connection. It proves the id and the size of every frame it returns.

CLIENT_SIZES = {0: 131, 5: 9, 8: 10, 13: 66}

struct Reader
  private

  pending: Bytes
end

struct Frames
  packets: List[Bytes]
  reader: Reader
end

def new_reader() -> Reader = Reader(pending: "".bytes)

def read_frames(reader: Reader, data: Bytes) -> Result[Frames]
  buffer = reader.pending + data
  packets: List[Bytes] = []
  offset = 0
  while offset < buffer.length
    id = buffer[offset]
    size = try CLIENT_SIZES.get(id).to_result("unknown packet id #{id}")
    break if buffer.length - offset < size

    packets = packets.push(buffer.slice(offset, size))
    offset = offset + size
  end

  ok(Frames(packets: packets, reader: Reader(pending: buffer.drop(offset))))
end
