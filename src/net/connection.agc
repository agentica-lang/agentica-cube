## One client: the identification, the level, then the frames it sends until it leaves.

import Dock from "pkg/dock/dock"
import Logger from "std/logger"
import App from "../app/app"
import Protocol from "../protocol/protocol"
import {Config} from "../config"

## The handler of dock: when it returns, dock writes what was sent and closes the socket.
def serve(conn: Dock.Conn, config: Config, level: App.Level) -> Void
  case session(conn, config, level)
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

# A session only ends with an error: the client left, or it was refused.
def session(conn: Dock.Conn, config: Config, level: App.Level) -> Result[Void]
  opened = try identify(conn, config.handshake_ms)
  name = try App.admit(opened.identification)
  Logger.info("identified", {"address": conn.peer, "name": name})
  info = Protocol.ServerInfo(
    version: Protocol.CLASSIC_VERSION,
    name: config.server_name,
    motd: config.motd,
    user_type: 0,
  )

  hello = Protocol.encode_server(Protocol.ServerPacket.Hello(info))
  joined = try App.join_packets(level, name)
  sent = Dock.send(conn, hello + joined)
  return error("connection closed", kind: "net.closed") if not sent.ok?

  pinger = Task.spawn do ping(conn, config.ping_ms) end
  ended = read_session(conn, opened.frames)
  Task.cancel(pinger)
  ended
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

# What 0x05, 0x08 and 0x0d say is ignored for now; the frames only keep the stream in step.
def read_session(conn: Dock.Conn, opened: Protocol.Frames) -> Result[Void]
  reader = opened.reader
  try only_play(opened.packets)
  while true
    data = try Dock.recv(conn, READ_SIZE)
    return error("connection closed", kind: "net.closed") if data.empty?

    frames = try Protocol.read_frames(reader, data)
    try only_play(frames.packets)
    reader = frames.reader
  end

  ok()
end

def only_play(packets: List[Bytes]) -> Result[Void]
  for packet in packets
    return error("unexpected identification") if packet[0] == 0
  end

  ok()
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
