## The options of the server, read once at start.

import {Kind, Opt} from "std/option_parser"
import OP from "std/option_parser"
import Regex from "std/regex"

struct Config
  host: String
  port: Int
  server_name: String
  motd: String
  handshake_ms: Int
  max_connections: Int
  max_per_address: Int
end

## The configuration of command-line words, or the first option that is wrong.
def parse(args: List[String]) -> Result[Config]
  parsed = try OP.parse(parser(), args)
  config = Config(
    host: OP.string(parsed, "host"),
    port: OP.int(parsed, "port"),
    server_name: OP.string(parsed, "name"),
    motd: OP.string(parsed, "motd"),
    handshake_ms: OP.int(parsed, "handshake-ms"),
    max_connections: OP.int(parsed, "max-connections"),
    max_per_address: OP.int(parsed, "max-per-address"),
  )

  try wire_text("name", config.server_name)
  try wire_text("motd", config.motd)
  ok(config)
end

private

MAX_PORT = 65_535
MAX_DEADLINE_MS = 3_600_000
MAX_CONNECTIONS = 100_000
PRINTABLE_64 = /^[ -~]{0,64}$/

def parser() -> OP.Parser
  OP.new(
    "minecraft-classic",
    "A Minecraft Classic server",
    [],
    [
      Opt(name: "host", default: "127.0.0.1", help: "address to listen on"),
      Opt(name: "port", kind: Kind.Int, default: "25565", min: some(0), max: some(MAX_PORT)),
      Opt(name: "name", default: "minecraft-classic", help: "server name, printable ASCII, at most 64 characters"),
      Opt(name: "motd", default: "A Classic server in Agentica", help: "message of the day, as the name"),
      Opt(name: "handshake-ms", kind: Kind.Int, default: "10000", min: some(1), max: some(MAX_DEADLINE_MS)),
      Opt(name: "max-connections", kind: Kind.Int, default: "200", min: some(1), max: some(MAX_CONNECTIONS)),
      Opt(name: "max-per-address", kind: Kind.Int, default: "10", min: some(1), max: some(MAX_CONNECTIONS)),
    ],
  )
end

def wire_text(option: String, text: String) -> Result[Void]
  return error("--#{option} must be printable ASCII of at most 64 characters") if not Regex.match?(text, PRINTABLE_64)

  ok()
end
