## One client: the identification, then the end of the session (there is no world yet).

import Logger from "std/logger"
import App from "../app/app"
import Protocol from "../protocol/protocol"
import {Config} from "../config"

struct Connection
  socket: TCP.Socket
  config: Config
end

struct Refusal
  socket: TCP.Socket
  reason: String
end

## Runs in the task that owns the socket, which closes it when the task ends however it ends.
def serve(connection: Connection) -> Void
  socket = connection.socket
  config = connection.config
  case identify(socket, config.handshake_ms)
    error(reason) -> refuse(socket, reason.message)
    ok(name) ->
      Logger.info("identified", {"address": TCP.remote_address(socket), "name": name})
      info = Protocol.ServerInfo(
        version: Protocol.CLASSIC_VERSION,
        name: config.server_name,
        motd: config.motd,
        user_type: 0,
      )

      hello = Protocol.encode_server(Protocol.ServerPacket.Hello(info))
      _ = TCP.send_bytes(socket, hello + kick("no world yet"), SEND_TIMEOUT_MS)
  end
end

def turn_away(refusal: Refusal) -> Void
  refuse(refusal.socket, refusal.reason)
end

private

SEND_TIMEOUT_MS = 2_000
READ_SIZE = 1_024

def refuse(socket: TCP.Socket, reason: String) -> Void
  Logger.info("refused", {"address": TCP.remote_address(socket), "reason": reason})
  _ = TCP.send_bytes(socket, kick(reason), SEND_TIMEOUT_MS)
end

def kick(reason: String) -> Bytes = Protocol.encode_server(Protocol.ServerPacket.Kick(reason))

# One deadline for the whole identification: a client that sends a byte at a time gets no more time.
def identify(socket: TCP.Socket, deadline_ms: Int) -> Result[String]
  reading = Task.spawn(&read_identification, socket)
  found: Result[Protocol.Identification] = case Task.await(reading, deadline_ms)
    Await.Done(result) -> result
    Await.TimedOut ->
      Task.cancel(reading)
      error("identification timed out")
  end

  App.admit(try found)
end

def read_identification(socket: TCP.Socket) -> Result[Protocol.Identification]
  reader = Protocol.new_reader()
  while true
    data = try TCP.recv_bytes(socket, READ_SIZE)
    return error("connection closed") if data.empty?

    frames = try Protocol.read_frames(reader, data)
    if not frames.packets.empty?
      packet = try Protocol.decode_client(frames.packets[0])
      case packet
        Protocol.ClientPacket.Identify(identification) -> return ok(identification)
        _ -> return error("identification expected first")
      end
    end

    reader = frames.reader
  end

  error("unreachable")
end
