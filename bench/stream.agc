## The bytes of a server cut into packets by the size of each id; an incomplete packet waits for more bytes.

import {server_frame_size} from "../tests/support/wire"

struct Cut
  frames: List[Bytes]
  rest: Bytes
end

def cut(buffer: Bytes) -> Result[Cut]
  frames: List[Bytes] = []
  offset = 0
  while offset < buffer.length
    size = try server_frame_size(buffer[offset])
    break if offset + size > buffer.length

    frames = frames.push(buffer.slice(offset, size))
    offset = offset + size
  end

  ok(Cut(frames: frames, rest: buffer.drop(offset)))
end
