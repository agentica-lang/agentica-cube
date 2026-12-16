## Where a player may stand in a level, and the packet that puts it back.

import Players from "../players/players"
import Protocol from "../protocol/protocol"
import World from "../world/world"

## The id of a player in the packets it receives about itself.
SELF_ID = 255

## The spawn point of the level: the middle of its block, at the height a client reports for its eyes.
def spawn_pose(level: World.Level) -> Players.Pose
  spawn = World.spawn(level)
  Players.Pose(x: Protocol.centre(spawn.x), y: Protocol.eye(spawn.y), z: Protocol.centre(spawn.z), yaw: 0, pitch: 0)
end

## Whether a pose is inside the level or within the margin of the players' rule.
def allowed?(level: World.Level, pose: Players.Pose) -> Bool
  Players.inside?(pose, level.width, level.height, level.length)
end

## The packet 0x08 that puts the player itself at a pose.
def teleport_packet(pose: Players.Pose) -> Bytes
  teleport = Protocol.Teleport(id: SELF_ID, x: pose.x, y: pose.y, z: pose.z, yaw: pose.yaw, pitch: pose.pitch)
  Protocol.encode_server(Protocol.ServerPacket.Teleported(teleport))
end
