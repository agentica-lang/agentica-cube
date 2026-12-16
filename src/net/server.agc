## The TCP server: dock accepts and runs one handler task per client.

import Dock from "pkg/dock/dock"
import Logger from "std/logger"
import App from "../app/app"
import Connection from "connection"
import {Config} from "../config"

## Listens and serves; port 0 in the config picks a free port, which is `server.port`.
def start(config: Config) -> Result[Dock.Server]
  level = App.flat_level(config.width, config.height, config.length)
  dock = Dock.Config(
    port: config.port,
    host: config.host,
    max_connections: config.max_connections,
    idle_ms: config.idle_ms,
  )

  server = try Dock.start(dock) do |conn| Connection.serve(conn, config, level) end
  Logger.info("listening", {"host": config.host, "port": server.port.to_s})
  ok(server)
end
