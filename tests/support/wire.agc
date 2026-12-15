## The other side of the wire, for tests: client packets to bytes, server packets from bytes.

import Fixed from "../../src/protocol/fixed"
import Protocol from "../../src/protocol/protocol"
import Text from "../../src/protocol/text"

SERVER_SIZES = {
  0: 131,
  1: 1,
  2: 1,
  3: 1_028,
  4: 7,
  6: 8,
  7: 74,
  8: 10,
  9: 7,
  10: 5,
  11: 4,
  12: 2,
  13: 66,
  14: 65,
  15: 2,
}

def encode_client(packet: Protocol.ClientPacket) -> Bytes
  case packet
    Protocol.ClientPacket.Identify(hello) ->
      Bytes.concat([
        ubyte(0),
        ubyte(hello.version),
        Text.pack_text(hello.name),
        Text.pack_text(hello.key),
        ubyte(hello.extra),
      ])
    Protocol.ClientPacket.Edit(edit) ->
      Bytes.concat([ubyte(5), short(edit.x), short(edit.y), short(edit.z), ubyte(edit.mode), ubyte(edit.block)])
    Protocol.ClientPacket.Move(pose) ->
      Bytes.concat([
        ubyte(8),
        ubyte(pose.id),
        short(pose.x),
        short(pose.y),
        short(pose.z),
        ubyte(pose.yaw),
        ubyte(pose.pitch),
      ])
    Protocol.ClientPacket.Say(chat) -> Bytes.concat([ubyte(13), ubyte(chat.unused), Text.pack_text(chat.text)])
  end
end

def decode_server(frame: Bytes) -> Result[Protocol.ServerPacket]
  size = try SERVER_SIZES.get(frame[0]).to_result("unknown server packet id #{frame[0]}")
  return error("packet #{frame[0]} has #{frame.length} bytes, expected #{size}") if frame.length != size

  case frame[0]
    0 -> hello(frame)
    1 -> ok(Protocol.ServerPacket.Ping)
    2 -> ok(Protocol.ServerPacket.LevelStart)
    3 -> ok(chunk(frame))
    4 -> ok(Protocol.ServerPacket.LevelEnd(Protocol.Dimensions(x: i16(frame, 1), y: i16(frame, 3), z: i16(frame, 5))))
    6 -> ok(block(frame))
    7 -> spawned(frame)
    8 -> ok(teleported(frame))
    9 -> ok(moved(frame))
    10 -> ok(shifted(frame))
    11 -> ok(turned(frame))
    12 -> ok(Protocol.ServerPacket.Despawned(u8(frame, 1)))
    13 -> chat(frame)
    14 -> kick(frame)
    _ -> ok(Protocol.ServerPacket.UserType(u8(frame, 1)))
  end
end

private

def ubyte(value: Int) -> Bytes = Fixed.ubyte_bytes(value)

def short(value: Int) -> Bytes = Fixed.short_bytes(value)

def u8(frame: Bytes, offset: Int) -> Int = Fixed.read_ubyte(frame, offset)

def i8(frame: Bytes, offset: Int) -> Int = Fixed.read_sbyte(frame, offset)

def i16(frame: Bytes, offset: Int) -> Int = Fixed.read_short(frame, offset)

def hello(frame: Bytes) -> Result[Protocol.ServerPacket]
  name = try Text.unpack_text(frame.slice(2, 64))
  motd = try Text.unpack_text(frame.slice(66, 64))
  info = Protocol.ServerInfo(version: u8(frame, 1), name: name, motd: motd, user_type: u8(frame, 130))
  ok(Protocol.ServerPacket.Hello(info))
end

def chunk(frame: Bytes) -> Protocol.ServerPacket
  data = frame.slice(3, i16(frame, 1))
  Protocol.ServerPacket.Chunk(Protocol.LevelChunk(data: data, percent: u8(frame, 1_027)))
end

def block(frame: Bytes) -> Protocol.ServerPacket
  change = Protocol.BlockChange(x: i16(frame, 1), y: i16(frame, 3), z: i16(frame, 5), block: u8(frame, 7))
  Protocol.ServerPacket.Block(change)
end

def spawned(frame: Bytes) -> Result[Protocol.ServerPacket]
  name = try Text.unpack_text(frame.slice(2, 64))
  spawn = Protocol.Spawn(
    id: u8(frame, 1),
    name: name,
    x: i16(frame, 66),
    y: i16(frame, 68),
    z: i16(frame, 70),
    yaw: u8(frame, 72),
    pitch: u8(frame, 73),
  )

  ok(Protocol.ServerPacket.Spawned(spawn))
end

def teleported(frame: Bytes) -> Protocol.ServerPacket
  to = Protocol.Teleport(
    id: u8(frame, 1),
    x: i16(frame, 2),
    y: i16(frame, 4),
    z: i16(frame, 6),
    yaw: u8(frame, 8),
    pitch: u8(frame, 9),
  )

  Protocol.ServerPacket.Teleported(to)
end

def moved(frame: Bytes) -> Protocol.ServerPacket
  move = Protocol.MoveTurn(
    id: u8(frame, 1),
    dx: i8(frame, 2),
    dy: i8(frame, 3),
    dz: i8(frame, 4),
    yaw: u8(frame, 5),
    pitch: u8(frame, 6),
  )

  Protocol.ServerPacket.Moved(move)
end

def shifted(frame: Bytes) -> Protocol.ServerPacket
  Protocol.ServerPacket.Shifted(Protocol.Shift(id: u8(frame, 1), dx: i8(frame, 2), dy: i8(frame, 3), dz: i8(frame, 4)))
end

def turned(frame: Bytes) -> Protocol.ServerPacket
  Protocol.ServerPacket.Turned(Protocol.Turn(id: u8(frame, 1), yaw: u8(frame, 2), pitch: u8(frame, 3)))
end

def chat(frame: Bytes) -> Result[Protocol.ServerPacket]
  text = try Text.unpack_text(frame.slice(2, 64))
  ok(Protocol.ServerPacket.Chat(Protocol.ServerChat(id: u8(frame, 1), text: text)))
end

def kick(frame: Bytes) -> Result[Protocol.ServerPacket]
  ok(Protocol.ServerPacket.Kick(try Text.unpack_text(frame.slice(1, 64))))
end
