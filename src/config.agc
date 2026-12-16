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
  width: Int
  height: Int
  length: Int
  ping_ms: Int
  idle_ms: Int
  packet_rate: Int
  max_outbox_bytes: Int
  tick_ms: Int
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
    width: OP.int(parsed, "width"),
    height: OP.int(parsed, "height"),
    length: OP.int(parsed, "length"),
    ping_ms: OP.int(parsed, "ping-ms"),
    idle_ms: OP.int(parsed, "idle-ms"),
    packet_rate: OP.int(parsed, "packet-rate"),
    max_outbox_bytes: OP.int(parsed, "max-outbox-bytes"),
    tick_ms: TICK_MS,
  )

  try wire_text("name", config.server_name)
  try wire_text("motd", config.motd)
  ok(config)
end

private

MAX_PORT = 65_535
MAX_DEADLINE_MS = 3_600_000
MAX_SIDE = 256
MAX_PING_MS = 25_000
MAX_PACKET_RATE = 1_000_000
TICK_MS = 50
# The limits of dock's outbox.
MIN_OUTBOX_BYTES = 65
MAX_OUTBOX_BYTES = 68_157_310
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
      Opt(name: "max-connections", kind: Kind.Int, default: "200", min: some(1)),
      Opt(name: "width", kind: Kind.Int, default: "256", min: some(1), max: some(MAX_SIDE), help: "level size in x"),
      Opt(name: "height", kind: Kind.Int, default: "64", min: some(2), max: some(MAX_SIDE), help: "level size in y"),
      Opt(name: "length", kind: Kind.Int, default: "256", min: some(1), max: some(MAX_SIDE), help: "level size in z"),
      Opt(name: "ping-ms", kind: Kind.Int, default: "5000", min: some(1), max: some(MAX_PING_MS)),
      Opt(
        name: "idle-ms",
        kind: Kind.Int,
        default: "60000",
        min: some(1),
        max: some(MAX_DEADLINE_MS),
        help: "a client silent this long is closed",
      ),
      Opt(
        name: "packet-rate",
        kind: Kind.Int,
        default: "100",
        min: some(1),
        max: some(MAX_PACKET_RATE),
        help: "packets a second a client may send, in a burst of as many",
      ),
      Opt(
        name: "max-outbox-bytes",
        kind: Kind.Int,
        default: "8388608",
        min: some(MIN_OUTBOX_BYTES),
        max: some(MAX_OUTBOX_BYTES),
        help: "bytes that may wait for a client before it is dropped",
      ),
    ],
  )
end

def wire_text(option: String, text: String) -> Result[Void]
  return error("--#{option} must be printable ASCII of at most 64 characters") if not Regex.match?(text, PRINTABLE_64)

  ok()
end
