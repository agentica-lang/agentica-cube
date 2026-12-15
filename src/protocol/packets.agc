## The packets of the Classic wire format as values.

struct Identification
  version: Int
  name: String
  key: String
  extra: Int
end

struct BlockEdit
  x: Int
  y: Int
  z: Int
  mode: Int
  block: Int
end

struct ClientPose
  id: Int
  x: Int
  y: Int
  z: Int
  yaw: Int
  pitch: Int
end

struct ClientChat
  unused: Int
  text: String
end

enum ClientPacket
  Identify(Identification)
  Edit(BlockEdit)
  Move(ClientPose)
  Say(ClientChat)
end

struct ServerInfo
  version: Int
  name: String
  motd: String
  user_type: Int
end

struct LevelChunk
  data: Bytes
  percent: Int
end

struct Dimensions
  x: Int
  y: Int
  z: Int
end

struct BlockChange
  x: Int
  y: Int
  z: Int
  block: Int
end

struct Spawn
  id: Int
  name: String
  x: Int
  y: Int
  z: Int
  yaw: Int
  pitch: Int
end

struct Teleport
  id: Int
  x: Int
  y: Int
  z: Int
  yaw: Int
  pitch: Int
end

struct MoveTurn
  id: Int
  dx: Int
  dy: Int
  dz: Int
  yaw: Int
  pitch: Int
end

struct Shift
  id: Int
  dx: Int
  dy: Int
  dz: Int
end

struct Turn
  id: Int
  yaw: Int
  pitch: Int
end

struct ServerChat
  id: Int
  text: String
end

enum ServerPacket
  Hello(ServerInfo)
  Ping
  LevelStart
  Chunk(LevelChunk)
  LevelEnd(Dimensions)
  Block(BlockChange)
  Spawned(Spawn)
  Teleported(Teleport)
  Moved(MoveTurn)
  Shifted(Shift)
  Turned(Turn)
  Despawned(Int)
  Chat(ServerChat)
  Kick(String)
  UserType(Int)
end
