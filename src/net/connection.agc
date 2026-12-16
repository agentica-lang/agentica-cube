## One client: the identification, then the end of the session (there is no world yet).

import Dock from "pkg/dock/dock"
import Logger from "std/logger"
import App from "../app/app"
import Protocol from "../protocol/protocol"
import {Config} from "../config"

## The handler of dock: when it returns, dock writes what was sent and closes the socket.
def serve(conn: Dock.Conn, config: Config) -> Void
  case identify(conn, config.handshake_ms)
    error(e) -> end_session(conn, e)
    ok(name) ->
      Logger.info("identified", {"address": conn.peer, "name": name})
      info = Protocol.ServerInfo(
        version: Protocol.CLASSIC_VERSION,
        name: config.server_name,
        motd: config.motd,
        user_type: 0,
      )

      hello = Protocol.encode_server(Protocol.ServerPacket.Hello(info))
      _ = Dock.send(conn, hello + kick("no world yet"))
  end
end

private

READ_SIZE = 1_024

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

# One deadline for the whole identification: a client that sends a byte at a time gets no more time.
def identify(conn: Dock.Conn, deadline_ms: Int) -> Result[String]
  reading = Task.spawn(&read_identification, conn)
  found: Result[Protocol.Identification] = case Task.await(reading, deadline_ms)
    Await.Done(result) -> result
    Await.TimedOut ->
      Task.cancel(reading)
      error("identification timed out")
  end

  App.admit(try found)
end

def read_identification(conn: Dock.Conn) -> Result[Protocol.Identification]
  packet = try Protocol.decode_client(try read_first_frame(conn))
  case packet
    Protocol.ClientPacket.Identify(identification) -> ok(identification)
    _ -> error("identification expected first")
  end
end

def read_first_frame(conn: Dock.Conn) -> Result[Bytes]
  reader = Protocol.new_reader()
  packets: List[Bytes] = []
  while packets.empty?
    data = try Dock.recv(conn, READ_SIZE)
    return error("connection closed", kind: "net.closed") if data.empty?

    frames = try Protocol.read_frames(reader, data)
    packets = frames.packets
    reader = frames.reader
  end

  ok(packets[0])
end
