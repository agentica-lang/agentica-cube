## The TCP server: dock accepts and runs one handler task per client, and the room is the one owner of who is online.

import Dock from "pkg/dock/dock"
import Logger from "std/logger"
import App from "../app/app"
import Connection from "connection"
import {Config} from "../config"

struct Server
  port: Int
  dock: Dock.Server
  room: App.Room.Ref
end

## Listens and serves; port 0 in the config picks a free port, which is `server.port`. The clock is in milliseconds.
def start(config: Config, clock: Fn[Int]) -> Result[Server]
  room = App.Room.start(App.flat_level(config.width, config.height, config.length), config.tick_ms)
  shared = Connection.Shared(config: config, room: room, clock: clock)
  options = Dock.Config(
    port: config.port,
    host: config.host,
    max_connections: config.max_connections,
    idle_ms: config.idle_ms,
    max_outbox_bytes: config.max_outbox_bytes,
  )

  dock = Dock.on_close(options) do |conn| App.Room.leave(room, conn.id) end

  started = Dock.start(dock) do |conn| Connection.serve(conn, shared) end
  case started
    error(e) ->
      _ = App.Room.stop(room)
      error(e)
    ok(server) ->
      Dock.watch(server, room.task)
      Logger.info("listening", {"host": config.host, "port": server.port.to_s})
      ok(Server(port: server.port, dock: server, room: room))
  end
end

## Ends the connections, then the room. A crash of the room has ended the server already, and is the error.
def stop(server: Server) -> Result[Void]
  try Dock.stop(server.dock)
  App.Room.stop(server.room)
end

## Blocks until the server ends; an error when the room crashed.
def wait(server: Server) -> Result[Void] = Dock.wait(server.dock)
