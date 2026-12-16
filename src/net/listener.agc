## The listening socket and the accept loop.

import Logger from "std/logger"
import Connection from "connection"
import Limits from "limits"
import {Config} from "../config"

struct Server
  private

  task: Task[Result[Void]]
  port: Int
end

## Opens the listener and starts accepting; port 0 in the config picks a free port.
def start(config: Config) -> Result[Server]
  listener = try TCP.listen(config.host, config.port)
  port = TCP.local_port(listener)
  task = Task.spawn_owning(&accept_loop, Accepting(listener: listener, config: config))
  Logger.info("listening", {"host": config.host, "port": port.to_s})
  ok(Server(task: task, port: port))
end

## Closes the listener and every connection; no task is left when it returns.
def stop(server: Server) -> Void
  Task.cancel(server.task)
  _ = Task.await(server.task)
  Logger.info("stopped")
end

def port(server: Server) -> Int = server.port

private

ACCEPT_WAIT_MS = 3_600_000

struct Accepting
  listener: TCP.Listener
  config: Config
end

struct Live
  task: Task[Void]
  address: String
end

def accept_loop(accepting: Accepting) -> Result[Void]
  live: List[Live] = []
  while true
    case TCP.accept(accepting.listener, ACCEPT_WAIT_MS)
      ok(socket) -> live = receive(live, socket, accepting.config)
      error(e) ->
        if not e.is_a?("net.timeout")
          Logger.err("accept failed", {"error": e.message})
          return error(e)
        end
    end
  end

  ok()
end

# A slot is held by a live task, so it is free the moment its task ends, however it ends.
def receive(live: List[Live], socket: TCP.Socket, config: Config) -> List[Live]
  alive = live.select { |connection| connection.task.alive? }
  address = TCP.remote_address(socket)
  case Limits.admit(
    alive.map { |connection| connection.address },
    address,
    config.max_connections,
    config.max_per_address,
  )
    ok(_) ->
      task = Task.spawn_owning(&Connection.serve, Connection.Connection(socket: socket, config: config))
      alive.push(Live(task: task, address: address))
    error(reason) ->
      _ = Task.spawn_owning(&Connection.turn_away, Connection.Refusal(socket: socket, reason: reason.message))
      alive
  end
end
