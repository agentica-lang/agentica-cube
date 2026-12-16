## Who is online and what each player is shown: an event of the room becomes bytes for connections, with no I/O. A
## player is loading from its join until the room is told it has the level; the final state of each block changed
## meanwhile is kept for it.

import Changes from "changes"
import Players from "../players/players"
import Protocol from "../protocol/protocol"

## Bytes for the client of one connection.
struct Delivery
  conn: Int
  bytes: Bytes
end

struct Crowd
  private

  roster: Players.Roster
  loading: Map[Int, Changes.Changes]
  moved: Set[Int]
end

## The pose packet of a player that moved, and the connection it came from.
struct Mover
  conn: Int
  packet: Bytes
end

## The crowd after an event, and what the event sends.
struct Update
  crowd: Crowd
  deliveries: List[Delivery]
end

struct Entered
  crowd: Crowd
  id: Int
end

def new_crowd() -> Crowd = Crowd(roster: Players.new_roster(), loading: {}, moved: Set.new([]))

def roster(crowd: Crowd) -> Players.Roster = crowd.roster

## The player is loading: nobody is told of it and it is told of nothing yet but the changes that its level lacks.
def join(crowd: Crowd, conn: Int, name: String, pose: Players.Pose, lacking: Changes.Changes) -> Result[Entered]
  joined = try Players.join(crowd.roster, conn, name, pose)
  loading = crowd.loading.put(conn, lacking)
  ok(Entered(crowd: crowd.with(roster: joined.roster, loading: loading), id: joined.id))
end

## The player has the level: it gets the notice of its arrival, the block changes kept for it and then each other
## player; they get it and the notice.
def ready(crowd: Crowd, conn: Int) -> Update
  case crowd.loading.get(conn)
    none -> nothing(crowd)
    some(kept) -> introduce(crowd.with(loading: crowd.loading.delete(conn)), conn, kept)
  end
end

## The others see the player go, unless it never was shown.
def leave(crowd: Crowd, conn: Int) -> Update
  case Players.find(crowd.roster, conn)
    none -> nothing(crowd)
    some(player) ->
      gone = crowd.with(
        roster: Players.leave(crowd.roster, conn),
        loading: crowd.loading.delete(conn),
        moved: crowd.moved.delete(conn),
      )

      if crowd.loading.key?(conn)
        nothing(gone)
      else
        Update(crowd: gone, deliveries: to_shown(gone, despawn_packet(player) + notice("#{player.name} left")))
      end
  end
end

## A pose is shown at the next tick; a player that has left is not in the roster, and its pose is ignored.
def move(crowd: Crowd, conn: Int, pose: Players.Pose) -> Crowd
  return crowd if Players.find(crowd.roster, conn).none?

  crowd.with(roster: Players.move(crowd.roster, conn, pose), moved: crowd.moved.add(conn))
end

## A block change (0x06) for every player that is shown, and kept for every player that is loading.
def changed(crowd: Crowd, packet: Bytes) -> Update
  kept = crowd.loading.keys.reduce(crowd.loading) do |loading, conn| keep(loading, conn, packet) end
  Update(crowd: crowd.with(loading: kept), deliveries: to_shown(crowd, packet))
end

## What a shown player says, with its name, to every player that is shown, itself included. Nothing is kept for the
## loading ones.
def say(crowd: Crowd, conn: Int, text: String) -> Update
  case Players.find(crowd.roster, conn)
    none -> nothing(crowd)
    some(player) ->
      lines = Players.lines(player.name, text).map { |line| chat_packet(player.id, line) }
      return nothing(crowd) if lines.empty?

      Update(crowd: crowd, deliveries: to_shown(crowd, Bytes.concat(lines)))
  end
end

## A packet for one player only.
def answer(crowd: Crowd, conn: Int, packet: Bytes) -> Update
  Update(crowd: crowd, deliveries: [Delivery(conn: conn, bytes: packet)])
end

## One send for each player that is shown: the latest pose of each other player that moved since the last tick.
def tick(crowd: Crowd) -> Update
  return nothing(crowd) if crowd.moved.empty?

  everyone = shown(crowd)
  movers = everyone.select { |player| crowd.moved.include?(player.conn) }
  poses = movers.map { |player| Mover(conn: player.conn, packet: pose_packet(player)) }
  all = Bytes.concat(poses.map { |pose| pose.packet })
  deliveries = everyone.flat_map { |player| poses_for(crowd, player, poses, all) }
  Update(crowd: crowd.with(moved: Set.new([])), deliveries: deliveries)
end

private

NOTICE_ID = 255

def nothing(crowd: Crowd) -> Update = Update(crowd: crowd, deliveries: [])

def shown(crowd: Crowd) -> List[Players.Player]
  Players.online(crowd.roster).select { |player| not crowd.loading.key?(player.conn) }
end

def to_shown(crowd: Crowd, packet: Bytes) -> List[Delivery]
  shown(crowd).map { |player| Delivery(conn: player.conn, bytes: packet) }
end

def keep(loading: Map[Int, Changes.Changes], conn: Int, packet: Bytes) -> Map[Int, Changes.Changes]
  loading.put(conn, Changes.put(loading.get(conn).unwrap!, packet))
end

def deliver(conn: Int, packets: List[Bytes]) -> List[Delivery]
  return [] if packets.empty?

  [Delivery(conn: conn, bytes: Bytes.concat(packets))]
end

def introduce(crowd: Crowd, conn: Int, kept: Changes.Changes) -> Update
  me = Players.find(crowd.roster, conn).unwrap!
  others = shown(crowd).select { |player| player.conn != conn }
  joined = notice("#{me.name} joined")
  here = spawn_packet(me) + joined
  seen = [joined] + Changes.packets(kept) + others.map { |player| spawn_packet(player) }
  announced = others.map { |player| Delivery(conn: player.conn, bytes: here) }
  Update(crowd: crowd, deliveries: deliver(conn, seen) + announced)
end

def poses_for(crowd: Crowd, player: Players.Player, poses: List[Mover], all: Bytes) -> List[Delivery]
  if crowd.moved.include?(player.conn)
    deliver(player.conn, poses.select { |pose| pose.conn != player.conn }.map { |pose| pose.packet })
  else
    [Delivery(conn: player.conn, bytes: all)]
  end
end

def chat_packet(id: Int, line: String) -> Bytes
  Protocol.encode_server(Protocol.ServerPacket.Chat(Protocol.ServerChat(id: id, text: line)))
end

def notice(text: String) -> Bytes = chat_packet(NOTICE_ID, text)

def spawn_packet(player: Players.Player) -> Bytes
  pose = player.pose
  spawn = Protocol.Spawn(
    id: player.id,
    name: player.name,
    x: pose.x,
    y: pose.y,
    z: pose.z,
    yaw: pose.yaw,
    pitch: pose.pitch,
  )

  Protocol.encode_server(Protocol.ServerPacket.Spawned(spawn))
end

def pose_packet(player: Players.Player) -> Bytes
  pose = player.pose
  teleport = Protocol.Teleport(id: player.id, x: pose.x, y: pose.y, z: pose.z, yaw: pose.yaw, pitch: pose.pitch)
  Protocol.encode_server(Protocol.ServerPacket.Teleported(teleport))
end

def despawn_packet(player: Players.Player) -> Bytes
  Protocol.encode_server(Protocol.ServerPacket.Despawned(player.id))
end
