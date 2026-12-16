## One client: the identification, the level, then the frames it sends until it leaves.

import Dock from "pkg/dock/dock"
import Logger from "std/logger"
import App from "../app/app"
import Bucket from "bucket"
import Protocol from "../protocol/protocol"
import {Config} from "../config"

## What every connection of a server shares: the options, the room and the clock in milliseconds.
struct Shared
  config: Config
  room: App.Room.Ref
  clock: Fn[Int]
end

## The handler of dock: when it returns, dock writes what was sent and closes the socket.
def serve(conn: Dock.Conn, shared: Shared) -> Void
  case session(conn, shared)
    error(e) -> end_session(conn, e)
    ok(_) -> nil
  end
end

private

READ_SIZE = 1_024

# The identification, and what came after it in the same reads: those bytes belong to the session.
struct Opened
  identification: Protocol.Identification
  frames: Protocol.Frames
end

# One player in the room: what the loop of its frames needs besides its own state.
struct Play
  conn: Dock.Conn
  shared: Shared
  welcome: App.Welcome
end

# A session only ends with an error: the client left, or it was refused.
def session(conn: Dock.Conn, shared: Shared) -> Result[Void]
  opened = try identify(conn, shared.config.handshake_ms)
  name = try App.admit(opened.identification)
  Logger.info("identified", {"address": conn.peer, "name": name})
  case try asked(App.Room.join(shared.room, conn.id, name) do |bytes| deliver(conn, bytes) end)
    App.Entry.Refused(reason) -> error(reason)
    App.Entry.Welcomed(welcome) -> play(Play(conn: conn, shared: shared, welcome: welcome), name, opened.frames)
  end
end

# What the room writes to this client; a socket that failed ends the session by its own reads.
def deliver(conn: Dock.Conn, bytes: Bytes) -> Void
  _ = Dock.send(conn, bytes)
end

# A room that does not answer in time is busy: the client is told so, and the server goes on.
def asked(answer: Result[App.Entry]) -> Result[App.Entry]
  case answer
    ok(entry) -> ok(entry)
    error(_) -> error("server busy")
  end
end

def play(play: Play, name: String, opened: Protocol.Frames) -> Result[Void]
  conn = play.conn
  config = play.shared.config
  info = Protocol.ServerInfo(
    version: Protocol.CLASSIC_VERSION,
    name: config.server_name,
    motd: config.motd,
    user_type: 0,
  )

  hello = Protocol.encode_server(Protocol.ServerPacket.Hello(info))
  joined = App.join_packets(play.welcome.level, play.welcome.spawn, name)
  sent = Dock.send(conn, hello + joined)
  return error("connection closed", kind: "net.closed") if not sent.ok?

  try ready(play)
  pinger = Task.spawn do ping(conn, config.ping_ms) end
  ended = read_session(play, opened)
  Task.cancel(pinger)
  ended
end

# The level is in dock's outbox: the room may show this player to the others and send it what came meanwhile. A room
# that does not take it in time is busy, as for an edit.
def ready(play: Play) -> Result[Void]
  case App.Room.ready(play.shared.room, play.conn.id)
    ok(_) -> ok()
    error(_) -> error("server busy")
  end
end

# A failure of the socket has no reader to tell; a refusal is worded by our code and sent.
def end_session(conn: Dock.Conn, reason: Error) -> Void
  if reason.is_a?("net")
    Logger.info("connection lost", {"address": conn.peer, "reason": reason.message})
  else
    Logger.info("refused", {"address": conn.peer, "reason": reason.message})
    _ = Dock.send(conn, kick(reason.message))
  end
end

def kick(reason: String) -> Bytes = Protocol.encode_server(Protocol.ServerPacket.Kick(reason))

def ping(conn: Dock.Conn, period_ms: Int) -> Void
  ping = Protocol.encode_server(Protocol.ServerPacket.Ping)
  Task.sleep(period_ms)
  while Dock.send(conn, ping).ok?
    Task.sleep(period_ms)
  end
end

# Every frame costs a token. Only 0x05 and 0x08 have an effect for now; the others keep the stream in step.
def read_session(play: Play, opened: Protocol.Frames) -> Result[Void]
  clock = play.shared.clock
  reader = opened.reader
  bucket = Bucket.full(play.shared.config.packet_rate, clock.call())
  last = play.welcome.spawn
  packets = opened.packets
  while true
    for packet in packets
      bucket = try Bucket.take(bucket, clock.call())
      last = try handle(play, packet, last)
    end

    data = try Dock.recv(play.conn, READ_SIZE)
    return error("connection closed", kind: "net.closed") if data.empty?

    frames = try Protocol.read_frames(reader, data)
    packets = frames.packets
    reader = frames.reader
  end

  ok()
end

# The pose the client has, as far as the room knows, after one more frame. The id field of 0x08 is ignored: the
# connection says who moves.
def handle(play: Play, packet: Bytes, last: App.Pose) -> Result[App.Pose]
  case packet[0]
    0 -> error("unexpected identification")
    5 ->
      try edit(play, Protocol.decode_edit(packet))
      ok(last)
    8 -> move(play, pose_of(Protocol.decode_pose(packet)), last)
    _ -> ok(last)
  end
end

# An edit goes to the room, which answers it. A room that does not take it in time is busy: the client is kicked, since
# an edit that is dropped silently leaves its screen different from the world.
def edit(play: Play, wire: Protocol.BlockEdit) -> Result[Void]
  request = App.Edit(x: wire.x, y: wire.y, z: wire.z, mode: wire.mode, block: wire.block)
  case App.Room.edit(play.shared.room, play.conn.id, request)
    ok(_) -> ok()
    error(_) -> error("server busy")
  end
end

def pose_of(wire: Protocol.ClientPose) -> App.Pose
  App.Pose(x: wire.x, y: wire.y, z: wire.z, yaw: wire.yaw, pitch: wire.pitch)
end

# An equal pose is dropped, an allowed one goes to the room, and one too far out sends the player back to the spawn.
# The pose to compare with moves only when the room took it, so a dropped one is sent again by the next packet.
def move(play: Play, pose: App.Pose, last: App.Pose) -> Result[App.Pose]
  return ok(last) if pose == last

  room = play.shared.room
  return ok(if_taken(App.Room.move(room, play.conn.id, pose), pose, last)) if App.allowed?(play.welcome.level, pose)

  spawn = play.welcome.spawn
  taken = App.Room.move(room, play.conn.id, spawn)
  sent = Dock.send(play.conn, App.teleport_packet(spawn))
  return error("connection closed", kind: "net.closed") if not sent.ok?

  ok(if_taken(taken, spawn, last))
end

def if_taken(taken: Bool, pose: App.Pose, last: App.Pose) -> App.Pose
  if taken
    pose
  else
    last
  end
end

# One deadline for the whole identification: a client that sends a byte at a time gets no more time.
def identify(conn: Dock.Conn, deadline_ms: Int) -> Result[Opened]
  reading = Task.spawn(&read_identification, conn)
  case Task.await(reading, deadline_ms)
    Await.Done(result) -> result
    Await.TimedOut ->
      Task.cancel(reading)
      error("identification timed out")
  end
end

def read_identification(conn: Dock.Conn) -> Result[Opened]
  frames = try read_first_frames(conn)
  packet = try Protocol.decode_client(frames.packets[0])
  case packet
    Protocol.ClientPacket.Identify(identification) ->
      ok(
        Opened(
          identification: identification,
          frames: Protocol.Frames(packets: frames.packets.drop(1), reader: frames.reader),
        ),
      )
    _ -> error("identification expected first")
  end
end

def read_first_frames(conn: Dock.Conn) -> Result[Protocol.Frames]
  reader = Protocol.new_reader()
  frames = Protocol.Frames(packets: [], reader: reader)
  while frames.packets.empty?
    data = try Dock.recv(conn, READ_SIZE)
    return error("connection closed", kind: "net.closed") if data.empty?

    frames = try Protocol.read_frames(frames.reader, data)
  end

  ok(frames)
end
