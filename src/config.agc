## The options of the server, read once at start.

import {Kind, Opt} from "std/option_parser"
import OP from "std/option_parser"
import Regex from "std/regex"

## The seeds of a classic world are integers of 32 bits.
MIN_SEED = -2_147_483_648
MAX_SEED = 2_147_483_647

## How a new world is made: Classic has terrain and a seed of 32 bits.
enum Generator
  Flat
  Classic(Int)
end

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
  generator: Generator
  ping_ms: Int
  idle_ms: Int
  packet_rate: Int
  tick_ms: Int
  world: String
  save_ms: Int
end

## The configuration of command-line words, or the first option that is wrong. A classic world without `--seed` gets
## the fresh seed.
def parse(args: List[String], fresh_seed: Int) -> Result[Config]
  parsed = try OP.parse(parser(), args)
  generator = try generator_of(parsed, fresh_seed)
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
    generator: generator,
    ping_ms: OP.int(parsed, "ping-ms"),
    idle_ms: OP.int(parsed, "idle-ms"),
    packet_rate: OP.int(parsed, "packet-rate"),
    tick_ms: TICK_MS,
    world: OP.string(parsed, "world"),
    save_ms: OP.int(parsed, "save-ms"),
  )

  try wire_text("name", config.server_name)
  try wire_text("motd", config.motd)
  try world_path(config.world)
  ok(config)
end

private

MAX_PORT = 65_535
MAX_DEADLINE_MS = 3_600_000
MAX_SIDE = 256
MAX_PING_MS = 25_000
MAX_PACKET_RATE = 1_000_000
TICK_MS = 50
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
      Opt(name: "generator", default: "flat", choices: ["flat", "classic"], help: "how a new world is made"),
      Opt(
        name: "seed",
        kind: Kind.Int,
        min: some(MIN_SEED),
        max: some(MAX_SEED),
        help: "seed of a classic world, a random one without it",
      ),
      Opt(name: "ping-ms", kind: Kind.Int, default: "5000", min: some(1), max: some(MAX_PING_MS)),
      Opt(
        name: "idle-ms",
        kind: Kind.Int,
        default: "60000",
        min: some(1),
        max: some(MAX_DEADLINE_MS),
        help: "a client silent this long is closed",
      ),
      Opt(name: "world", default: "world.db", help: "file that keeps the world; :memory: keeps it nowhere"),
      Opt(
        name: "save-ms",
        kind: Kind.Int,
        default: "5000",
        min: some(1),
        max: some(MAX_DEADLINE_MS),
        help: "time between two saves of the changes",
      ),
      Opt(
        name: "packet-rate",
        kind: Kind.Int,
        default: "100",
        min: some(1),
        max: some(MAX_PACKET_RATE),
        help: "packets a second a client may send, in a burst of as many",
      ),
    ],
  )
end

def generator_of(parsed: OP.Parsed, fresh_seed: Int) -> Result[Generator]
  seed = OP.optional_int(parsed, "seed")
  if OP.string(parsed, "generator") == "classic"
    ok(Generator.Classic(seed.unwrap_or(fresh_seed)))
  elsif seed.some?
    error("--seed needs --generator classic")
  else
    ok(Generator.Flat)
  end
end

def wire_text(option: String, text: String) -> Result[Void]
  return error("--#{option} must be printable ASCII of at most 64 characters") if not Regex.match?(text, PRINTABLE_64)

  ok()
end

def world_path(path: String) -> Result[Void]
  named = path.empty? or path.include?("?") or path.start_with?("file:")
  return error("--world must name a file, not empty, not file: and without ? in it") if named

  ok()
end
