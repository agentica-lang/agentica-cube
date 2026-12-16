## The other side of the wire, for tests: client packets to bytes, server packets from bytes.

import Binary from "std/binary"
import {read_short, read_ubyte, short_bytes, ubyte_bytes} from "../../src/protocol/numbers"
import Protocol from "../../src/protocol/protocol"
import Text from "../../src/protocol/text"

SERVER_SIZES = {
  0: 131, 1: 1, 2: 1, 3: 1_028, 4: 7, 6: 8, 7: 74, 8: 10, 9: 7, 10: 5, 11: 4, 12: 2, 13: 66, 14: 65, 15: 2,
}

struct ClientChat
  unused: Int
  text: String
end

enum ClientPacket
  Identify(Protocol.Identification)
  Edit(Protocol.BlockEdit)
  Move(Protocol.ClientPose)
  Say(ClientChat)
end

def encode_client(packet: ClientPacket) -> Bytes
  case packet
    ClientPacket.Identify(hello) ->
      Bytes.concat([
        ubyte_bytes(0),
        ubyte_bytes(hello.version),
        Text.pack_text(hello.name),
        Text.pack_text(""),
        ubyte_bytes(0),
      ])
    ClientPacket.Edit(edit) ->
      Bytes.concat([
        ubyte_bytes(5),
        short_bytes(edit.x),
        short_bytes(edit.y),
        short_bytes(edit.z),
        ubyte_bytes(edit.mode),
        ubyte_bytes(edit.block),
      ])
    ClientPacket.Move(pose) ->
      Bytes.concat([
        ubyte_bytes(8),
        ubyte_bytes(pose.id),
        short_bytes(pose.x),
        short_bytes(pose.y),
        short_bytes(pose.z),
        ubyte_bytes(pose.yaw),
        ubyte_bytes(pose.pitch),
      ])
    ClientPacket.Say(chat) -> Bytes.concat([ubyte_bytes(13), ubyte_bytes(chat.unused), Text.pack_text(chat.text)])
  end
end

## What the server's decoders make of a client packet, put back in the packet that was encoded.
def decode_client(frame: Bytes) -> Result[ClientPacket]
  case frame[0]
    0 -> ok(ClientPacket.Identify(try Protocol.decode_identification(frame)))
    5 -> ok(ClientPacket.Edit(Protocol.decode_edit(frame)))
    8 -> ok(ClientPacket.Move(Protocol.decode_pose(frame)))
    _ -> ok(ClientPacket.Say(ClientChat(unused: read_ubyte(frame, 1), text: Protocol.decode_chat(frame))))
  end
end

def server_frame_size(id: Int) -> Result[Int] = SERVER_SIZES.get(id).to_result("unknown server packet id #{id}")

## The packets of a stream of server bytes.
def split_server_frames(data: Bytes) -> Result[List[Bytes]]
  frames: List[Bytes] = []
  offset = 0
  while offset < data.length
    size = try server_frame_size(data[offset])
    frames = frames.push(data.slice(offset, size))
    offset = offset + size
  end

  ok(frames)
end

## The 4-byte count and the blocks, from the chunk packets among the frames: the chunk data cut by the length fields,
## joined and gunzipped.
def level_stream(frames: List[Bytes]) -> Result[Bytes]
  compressed = Bytes.concat(
    frames.select { |frame| frame[0] == 3 }.map { |frame| frame.slice(3, read_short(frame, 1)) },
  )

  ok(Bytes.concat(try [compressed].lazy.gunzip().to_a))
end

def decode_server(frame: Bytes) -> Result[Protocol.ServerPacket]
  case frame[0]
    0 -> hello(frame)
    1 -> ok(Protocol.ServerPacket.Ping)
    2 -> ok(Protocol.ServerPacket.LevelStart)
    3 -> ok(chunk(frame))
    4 ->
      ok(
        Protocol.ServerPacket.LevelEnd(
          Protocol.Dimensions(x: read_short(frame, 1), y: read_short(frame, 3), z: read_short(frame, 5)),
        ),
      )
    6 -> ok(block(frame))
    7 -> spawned(frame)
    8 -> ok(teleported(frame))
    9 -> ok(moved(frame))
    10 -> ok(shifted(frame))
    11 -> ok(turned(frame))
    12 -> ok(Protocol.ServerPacket.Despawned(read_ubyte(frame, 1)))
    13 -> chat(frame)
    14 -> kick(frame)
    _ -> ok(Protocol.ServerPacket.UserType(read_ubyte(frame, 1)))
  end
end

private

def i8(frame: Bytes, offset: Int) -> Int = Binary.read_i8(frame, offset).unwrap!.to_i

def hello(frame: Bytes) -> Result[Protocol.ServerPacket]
  name = try Text.unpack_text(frame.slice(2, 64))
  motd = try Text.unpack_text(frame.slice(66, 64))
  info = Protocol.ServerInfo(version: read_ubyte(frame, 1), name: name, motd: motd, user_type: read_ubyte(frame, 130))
  ok(Protocol.ServerPacket.Hello(info))
end

def chunk(frame: Bytes) -> Protocol.ServerPacket
  data = frame.slice(3, read_short(frame, 1))
  Protocol.ServerPacket.Chunk(Protocol.LevelChunk(data: data, percent: read_ubyte(frame, 1_027)))
end

def block(frame: Bytes) -> Protocol.ServerPacket
  change = Protocol.BlockChange(
    x: read_short(frame, 1),
    y: read_short(frame, 3),
    z: read_short(frame, 5),
    block: read_ubyte(frame, 7),
  )

  Protocol.ServerPacket.Block(change)
end

def spawned(frame: Bytes) -> Result[Protocol.ServerPacket]
  name = try Text.unpack_text(frame.slice(2, 64))
  spawn = Protocol.Spawn(
    id: read_ubyte(frame, 1),
    name: name,
    x: read_short(frame, 66),
    y: read_short(frame, 68),
    z: read_short(frame, 70),
    yaw: read_ubyte(frame, 72),
    pitch: read_ubyte(frame, 73),
  )

  ok(Protocol.ServerPacket.Spawned(spawn))
end

def teleported(frame: Bytes) -> Protocol.ServerPacket
  to = Protocol.Teleport(
    id: read_ubyte(frame, 1),
    x: read_short(frame, 2),
    y: read_short(frame, 4),
    z: read_short(frame, 6),
    yaw: read_ubyte(frame, 8),
    pitch: read_ubyte(frame, 9),
  )

  Protocol.ServerPacket.Teleported(to)
end

def moved(frame: Bytes) -> Protocol.ServerPacket
  move = Protocol.MoveTurn(
    id: read_ubyte(frame, 1),
    dx: i8(frame, 2),
    dy: i8(frame, 3),
    dz: i8(frame, 4),
    yaw: read_ubyte(frame, 5),
    pitch: read_ubyte(frame, 6),
  )

  Protocol.ServerPacket.Moved(move)
end

def shifted(frame: Bytes) -> Protocol.ServerPacket
  Protocol.ServerPacket.Shifted(
    Protocol.Shift(id: read_ubyte(frame, 1), dx: i8(frame, 2), dy: i8(frame, 3), dz: i8(frame, 4)),
  )
end

def turned(frame: Bytes) -> Protocol.ServerPacket
  Protocol.ServerPacket.Turned(
    Protocol.Turn(id: read_ubyte(frame, 1), yaw: read_ubyte(frame, 2), pitch: read_ubyte(frame, 3)),
  )
end

def chat(frame: Bytes) -> Result[Protocol.ServerPacket]
  text = try Text.unpack_text(frame.slice(2, 64))
  ok(Protocol.ServerPacket.Chat(Protocol.ServerChat(id: read_ubyte(frame, 1), text: text)))
end

def kick(frame: Bytes) -> Result[Protocol.ServerPacket]
  ok(Protocol.ServerPacket.Kick(try Text.unpack_text(frame.slice(1, 64))))
end
