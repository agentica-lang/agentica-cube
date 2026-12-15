## Client packets from the frames of the reader, which proved their id and size.

import Fixed from "fixed"
import Packets from "packets"
import Text from "text"

def decode_client(frame: Bytes) -> Result[Packets.ClientPacket]
  case frame[0]
    0 -> identification(frame)
    5 -> ok(block_edit(frame))
    8 -> ok(pose(frame))
    _ -> chat(frame)
  end
end

private

def identification(frame: Bytes) -> Result[Packets.ClientPacket]
  name = try Text.unpack_text(frame.slice(2, 64))
  key = try Text.unpack_text(frame.slice(66, 64))
  version = Fixed.read_ubyte(frame, 1)
  extra = Fixed.read_ubyte(frame, 130)
  ok(Packets.ClientPacket.Identify(Packets.Identification(version: version, name: name, key: key, extra: extra)))
end

def block_edit(frame: Bytes) -> Packets.ClientPacket
  edit = Packets.BlockEdit(
    x: Fixed.read_short(frame, 1),
    y: Fixed.read_short(frame, 3),
    z: Fixed.read_short(frame, 5),
    mode: Fixed.read_ubyte(frame, 7),
    block: Fixed.read_ubyte(frame, 8),
  )

  Packets.ClientPacket.Edit(edit)
end

def pose(frame: Bytes) -> Packets.ClientPacket
  move = Packets.ClientPose(
    id: Fixed.read_ubyte(frame, 1),
    x: Fixed.read_short(frame, 2),
    y: Fixed.read_short(frame, 4),
    z: Fixed.read_short(frame, 6),
    yaw: Fixed.read_ubyte(frame, 8),
    pitch: Fixed.read_ubyte(frame, 9),
  )

  Packets.ClientPacket.Move(move)
end

def chat(frame: Bytes) -> Result[Packets.ClientPacket]
  text = try Text.unpack_text(frame.slice(2, 64))
  ok(Packets.ClientPacket.Say(Packets.ClientChat(unused: Fixed.read_ubyte(frame, 1), text: text)))
end
