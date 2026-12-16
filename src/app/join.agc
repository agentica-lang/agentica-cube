## What a client receives to enter the world: the level, then itself at the spawn point.

import Protocol from "../protocol/protocol"
import World from "../world/world"

SELF_ID = 255

## The flat level that every client joins; made once at start.
def flat_level(width: Int, height: Int, length: Int) -> World.Level = World.generate(width, height, length)

## The packets 0x02, 0x03 repeated, 0x04 and then 0x07 with id 255 at the spawn point.
def join_packets(level: World.Level, name: String) -> Result[Bytes]
  chunks = try Protocol.level_chunks(World.blocks(level))
  size = Protocol.Dimensions(x: level.width, y: level.height, z: level.length)
  packets = [Protocol.ServerPacket.LevelStart] + chunks.map { |chunk| Protocol.ServerPacket.Chunk(chunk) }
  ok(Bytes.concat((packets + [Protocol.ServerPacket.LevelEnd(size), spawn_packet(level, name)]).map(&encode)))
end

private

def encode(packet: Protocol.ServerPacket) -> Bytes = Protocol.encode_server(packet)

def spawn_packet(level: World.Level, name: String) -> Protocol.ServerPacket
  spawn = World.spawn(level)
  Protocol.ServerPacket.Spawned(
    Protocol.Spawn(
      id: SELF_ID,
      name: name,
      x: Protocol.centre(spawn.x),
      y: Protocol.eye(spawn.y),
      z: Protocol.centre(spawn.z),
      yaw: 0,
      pitch: 0,
    ),
  )
end
