## Server packets to bytes. The packets are the server's own values: one that does not fit the wire is a bug and halts.

import Fixed from "fixed"
import {ServerPacket} from "packets"
import Text from "text"

CHUNK_SIZE = 1_024

def encode_server(packet: ServerPacket) -> Bytes
  case packet
    ServerPacket.Hello(info) ->
      Bytes.concat([
        ubyte(0),
        ubyte(info.version),
        Text.pack_text(info.name),
        Text.pack_text(info.motd),
        ubyte(info.user_type),
      ])
    ServerPacket.Ping -> ubyte(1)
    ServerPacket.LevelStart -> ubyte(2)
    ServerPacket.Chunk(chunk) ->
      padding = (String.from_code(0) * (CHUNK_SIZE - chunk.data.length)).bytes
      Bytes.concat([ubyte(3), short(chunk.data.length), chunk.data, padding, ubyte(chunk.percent)])
    ServerPacket.LevelEnd(size) -> Bytes.concat([ubyte(4), short(size.x), short(size.y), short(size.z)])
    ServerPacket.Block(change) ->
      Bytes.concat([ubyte(6), short(change.x), short(change.y), short(change.z), ubyte(change.block)])
    ServerPacket.Spawned(spawn) ->
      Bytes.concat([
        ubyte(7),
        ubyte(spawn.id),
        Text.pack_text(spawn.name),
        short(spawn.x),
        short(spawn.y),
        short(spawn.z),
        ubyte(spawn.yaw),
        ubyte(spawn.pitch),
      ])
    ServerPacket.Teleported(to) ->
      Bytes.concat([ubyte(8), ubyte(to.id), short(to.x), short(to.y), short(to.z), ubyte(to.yaw), ubyte(to.pitch)])
    ServerPacket.Moved(move) ->
      Bytes.concat([
        ubyte(9),
        ubyte(move.id),
        sbyte(move.dx),
        sbyte(move.dy),
        sbyte(move.dz),
        ubyte(move.yaw),
        ubyte(move.pitch),
      ])
    ServerPacket.Shifted(shift) ->
      Bytes.concat([ubyte(10), ubyte(shift.id), sbyte(shift.dx), sbyte(shift.dy), sbyte(shift.dz)])
    ServerPacket.Turned(turn) -> Bytes.concat([ubyte(11), ubyte(turn.id), ubyte(turn.yaw), ubyte(turn.pitch)])
    ServerPacket.Despawned(id) -> Bytes.concat([ubyte(12), ubyte(id)])
    ServerPacket.Chat(chat) -> Bytes.concat([ubyte(13), ubyte(chat.id), Text.pack_text(chat.text)])
    ServerPacket.Kick(reason) -> Bytes.concat([ubyte(14), Text.pack_text(reason)])
    ServerPacket.UserType(kind) -> Bytes.concat([ubyte(15), ubyte(kind)])
  end
end

private

def ubyte(value: Int) -> Bytes = Fixed.ubyte_bytes(value)

def sbyte(value: Int) -> Bytes = Fixed.sbyte_bytes(value)

def short(value: Int) -> Bytes = Fixed.short_bytes(value)
