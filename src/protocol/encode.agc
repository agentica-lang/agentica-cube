## Server packets to bytes. The packets are the server's own values: one that does not fit the wire is a bug and halts.

import {short_bytes, sbyte_bytes, ubyte_bytes, unsigned_short, BYTE_RANGE} from "numbers"
import {ServerPacket, Teleport} from "packets"
import Text from "text"

CHUNK_SIZE = 1_024

def encode_server(packet: ServerPacket) -> Bytes
  case packet
    ServerPacket.Hello(info) ->
      Bytes.concat([
        ubyte_bytes(0),
        ubyte_bytes(info.version),
        Text.pack_text(info.name),
        Text.pack_text(info.motd),
        ubyte_bytes(info.user_type),
      ])
    ServerPacket.Ping -> ubyte_bytes(1)
    ServerPacket.LevelStart -> ubyte_bytes(2)
    ServerPacket.Chunk(chunk) ->
      padding = (String.from_code(0) * (CHUNK_SIZE - chunk.data.length)).bytes
      Bytes.concat([ubyte_bytes(3), short_bytes(chunk.data.length), chunk.data, padding, ubyte_bytes(chunk.percent)])
    ServerPacket.LevelEnd(size) ->
      Bytes.concat([ubyte_bytes(4), short_bytes(size.x), short_bytes(size.y), short_bytes(size.z)])
    ServerPacket.Block(change) ->
      Bytes.concat([
        ubyte_bytes(6),
        short_bytes(change.x),
        short_bytes(change.y),
        short_bytes(change.z),
        ubyte_bytes(change.block),
      ])
    ServerPacket.Spawned(spawn) ->
      Bytes.concat([
        ubyte_bytes(7),
        ubyte_bytes(spawn.id),
        Text.pack_text(spawn.name),
        short_bytes(spawn.x),
        short_bytes(spawn.y),
        short_bytes(spawn.z),
        ubyte_bytes(spawn.yaw),
        ubyte_bytes(spawn.pitch),
      ])
    ServerPacket.Teleported(to) -> teleport_bytes(to)
    ServerPacket.Moved(move) ->
      Bytes.concat([
        ubyte_bytes(9),
        ubyte_bytes(move.id),
        sbyte_bytes(move.dx),
        sbyte_bytes(move.dy),
        sbyte_bytes(move.dz),
        ubyte_bytes(move.yaw),
        ubyte_bytes(move.pitch),
      ])
    ServerPacket.Shifted(shift) ->
      Bytes.concat([
        ubyte_bytes(10),
        ubyte_bytes(shift.id),
        sbyte_bytes(shift.dx),
        sbyte_bytes(shift.dy),
        sbyte_bytes(shift.dz),
      ])
    ServerPacket.Turned(turn) ->
      Bytes.concat([ubyte_bytes(11), ubyte_bytes(turn.id), ubyte_bytes(turn.yaw), ubyte_bytes(turn.pitch)])
    ServerPacket.Despawned(id) -> Bytes.concat([ubyte_bytes(12), ubyte_bytes(id)])
    ServerPacket.Chat(chat) -> Bytes.concat([ubyte_bytes(13), ubyte_bytes(chat.id), Text.pack_text(chat.text)])
    ServerPacket.Kick(reason) -> Bytes.concat([ubyte_bytes(14), Text.pack_text(reason)])
    ServerPacket.UserType(kind) -> Bytes.concat([ubyte_bytes(15), ubyte_bytes(kind)])
  end
end

private

# The packet of every pose of a tick, so its bytes are made in one list.
def teleport_bytes(to: Teleport) -> Bytes
  x = unsigned_short(to.x)
  y = unsigned_short(to.y)
  z = unsigned_short(to.z)
  Bytes.from_list([
    8,
    to.id,
    x / BYTE_RANGE,
    x % BYTE_RANGE,
    y / BYTE_RANGE,
    y % BYTE_RANGE,
    z / BYTE_RANGE,
    z % BYTE_RANGE,
    to.yaw,
    to.pitch,
  ]).unwrap!
end
