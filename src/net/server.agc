## The TCP server: dock accepts and runs one handler task per client, and the room is the one owner of who is online.

import Dock from "pkg/dock/dock"
import Logger from "std/logger"
import App from "../app/app"
import Connection from "connection"
import {Config, Generator} from "../config"

struct Server
  port: Int
  dock: Dock.Server
  room: App.Room.Ref
  saver: App.Saver.Ref
  store: App.Store
end

## Listens and serves the level of the store, which is closed when the server ends or does not start; port 0 in the
## config picks a free port, which is `server.port`. The clock is in milliseconds.
def start(config: Config, store: App.Store, clock: Fn[Int]) -> Result[Server]
  case App.level(store, generator(config), config.width, config.height, config.length)
    error(e) ->
      store.close.call()
      error(e)
    ok(level) -> listen(config, store, level, clock)
  end
end

## Tells the players why, ends the connections, saves what changed last, then ends the room and closes the store. A
## crash of the room has ended the server already, and is the error.
def stop(server: Server) -> Result[Void]
  _ = App.Room.dismiss(server.room, "Server stopped")
  stopped = Dock.stop(server.dock)
  saved = App.Saver.stop(server.saver)
  ended = App.Room.stop(server.room)
  server.store.close.call()
  try stopped
  try saved
  ended
end

## Blocks until the server ends; an error when the room crashed.
def wait(server: Server) -> Result[Void] = Dock.wait(server.dock)

private

# What dock gives the clients to read the reason before it closes them.
GRACE_MS = 1_000

def generator(config: Config) -> App.Generator
  case config.generator
    Generator.Flat -> App.Generator.Flat
    Generator.Classic(seed) -> App.Generator.Classic(seed)
  end
end

def listen(config: Config, store: App.Store, level: App.Level, clock: Fn[Int]) -> Result[Server]
  room = App.Room.start(level, config.tick_ms)
  shared = Connection.Shared(config: config, room: room, clock: clock)
  options = Dock.Config(
    port: config.port,
    host: config.host,
    max_connections: config.max_connections,
    idle_ms: config.idle_ms,
    grace_ms: GRACE_MS,
  )

  dock = Dock.on_close(options) do |conn| App.Room.leave(room, conn.id) end

  started = Dock.start(dock) do |conn| Connection.serve(conn, shared) end
  case started
    error(e) ->
      _ = App.Room.stop(room)
      store.close.call()
      error(e)
    ok(server) ->
      saver = App.Saver.start(store, -> { App.Room.handover(room) }, config.save_ms)
      Dock.watch(server, room.task)
      Dock.watch(server, saver.task)
      Logger.info("listening", {"host": config.host, "port": server.port.to_s})
      ok(Server(port: server.port, dock: server, room: room, saver: saver, store: store))
  end
end
