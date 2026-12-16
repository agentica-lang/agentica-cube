## Client packets from the frames of the reader, which proved their id and size.

import Numbers from "numbers"
import Packets from "packets"
import Text from "text"

def decode_identification(frame: Bytes) -> Result[Packets.Identification]
  name = try Text.unpack_text(frame.slice(2, 64))
  ok(Packets.Identification(version: Numbers.read_ubyte(frame, 1), name: name))
end

def decode_edit(frame: Bytes) -> Packets.BlockEdit
  Packets.BlockEdit(
    x: Numbers.read_short(frame, 1),
    y: Numbers.read_short(frame, 3),
    z: Numbers.read_short(frame, 5),
    mode: Numbers.read_ubyte(frame, 7),
    block: Numbers.read_ubyte(frame, 8),
  )
end

def decode_pose(frame: Bytes) -> Packets.ClientPose
  Packets.ClientPose(
    id: Numbers.read_ubyte(frame, 1),
    x: Numbers.read_short(frame, 2),
    y: Numbers.read_short(frame, 4),
    z: Numbers.read_short(frame, 6),
    yaw: Numbers.read_ubyte(frame, 8),
    pitch: Numbers.read_ubyte(frame, 9),
  )
end

## The text of a message; the unused byte is ignored.
def decode_chat(frame: Bytes) -> String = Text.chat_text(frame.slice(2, 64))
