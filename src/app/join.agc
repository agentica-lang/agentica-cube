## What a client receives to enter the world: the level, then itself at the spawn point.

import Movement from "movement"
import Players from "../players/players"
import Protocol from "../protocol/protocol"
import World from "../world/world"

## The flat level that every client joins; made once at start.
def flat_level(width: Int, height: Int, length: Int) -> World.Level = World.generate(width, height, length)

## The packets 0x02, 0x03 repeated and 0x04: the level, compressed.
def level_packets(level: World.Level) -> Bytes
  chunks = Protocol.level_chunks(World.blocks(level))
  size = Protocol.Dimensions(x: level.width, y: level.height, z: level.length)
  packets = [Protocol.ServerPacket.LevelStart] + chunks.map { |chunk| Protocol.ServerPacket.Chunk(chunk) }
  Bytes.concat((packets + [Protocol.ServerPacket.LevelEnd(size)]).map { |packet| Protocol.encode_server(packet) })
end

## The packet 0x07 with id 255: the player itself, at the spawn point.
def spawn_packet(spawn: Players.Pose, name: String) -> Bytes
  me = Protocol.Spawn(
    id: Movement.SELF_ID,
    name: name,
    x: spawn.x,
    y: spawn.y,
    z: spawn.z,
    yaw: spawn.yaw,
    pitch: spawn.pitch,
  )

  Protocol.encode_server(Protocol.ServerPacket.Spawned(me))
end
