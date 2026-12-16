## The server under test: ours, or another ClassiCube server (cserver, MCGalaxy) for a comparison. Another server runs
## in a fresh folder of its own under the work folder, with config files that give it the world of the benchmark (flat,
## 256 x 64 x 256) and lift the limits that would cut its load.

import Plan from "plan"
import Server from "server"

KINDS = ["agentica", "cserver", "mcgalaxy"]

enum Kind
  Agentica
  Cserver
  Mcgalaxy
end

## `name` is one of `KINDS`; `path` is cserver's binary or the folder of MCGalaxy's build; `dotnet` runs MCGalaxy's
## .NET build (none: Mono runs its Mono build); `options` go to our server only.
struct Target
  name: String
  kind: Kind
  path: String
  work: String
  dotnet: String
  options: List[String]
end

## A target ready to start: for MCGalaxy, the level file made once by its own generator; for cserver, the shim that
## gives each connection its own address.
struct Setup
  target: Target
  level: String
  shim: String
end

## The target of `--server`; another server needs its build and a work folder, and takes neither our options nor the
## profile of our VM.
def target(
  name: String,
  path: String,
  work: String,
  dotnet: String,
  options: List[String],
  profiled: Bool,
) -> Result[Target]
  kind = kind_of(name)
  return error("--dotnet is for MCGalaxy only") if dotnet != "" and kind != Kind.Mcgalaxy
  if kind == Kind.Agentica
    return ok(Target(name: name, kind: kind, path: path, work: work, dotnet: dotnet, options: options))
  end

  return error("--server #{name} needs --server-path and --work") if path == "" or work == ""
  return error("--profile and --generator are for our server only") if profiled or not options.empty?

  ok(Target(name: name, kind: kind, path: path, work: work, dotnet: dotnet, options: options))
end

## Makes what every run of the target shares: MCGalaxy's level, which its console makes in a server of its own, or
## cserver's shim. The paths become absolute, for the servers run in folders of their own.
def prepare(given: Target) -> Result[Setup]
  target = try absolute(given)
  case target.kind
    Kind.Agentica -> ok(Setup(target: target, level: "", shim: ""))
    Kind.Cserver -> ok(Setup(target: target, level: "", shim: try build_shim(target.work)))
    Kind.Mcgalaxy ->
      dir = try fresh(target.work, "mcgalaxy-level")
      launch = ->(port: Int) { mcgalaxy_launch(target, dir, port) }
      try Server.serve({}, launch) do |server| make_level(server, dir) end
      ok(Setup(target: target, level: "#{dir}/levels/#{LEVEL}.lvl", shim: ""))
  end
end

## A fresh server on `port`: for another server, a new folder with its config files.
def launch(setup: Setup, port: Int) -> Result[Server.Launch]
  target = setup.target
  case target.kind
    Kind.Agentica -> ok(Server.ours(port, target.options))
    Kind.Cserver ->
      dir = try fresh(target.work, "cserver")
      try write_files(dir, {"configs/server.cfg": cserver_config(port)})
      ok(
        Server.Launch(
          command: target.path,
          args: ["nochdir"],
          dir: dir,
          env: {"LD_PRELOAD": setup.shim},
          log: "#{dir}/#{LOG}",
          codes: SIGNALLED,
        ),
      )
    Kind.Mcgalaxy ->
      dir = try fresh(target.work, "mcgalaxy")
      launch = try mcgalaxy_launch(target, dir, port)
      try File.copy(setup.level, "#{dir}/levels/main.lvl")
      ok(launch)
  end
end

## cserver's configs/server.cfg: one flat world of the benchmark's size, the most players it takes and the most
## connections it allows from one address (5 at most, which lets 4 players in).
def cserver_config(port: Int) -> String
  lines = [
    "server-ip=127.0.0.1",
    "server-port=#{port}",
    "max-players=#{MAX_PLAYERS}",
    "max-connections-per-ip=5",
    "worlds-list=world:#{WIDTH}x#{HEIGHT}x#{LENGTH}:flat",
  ]

  lines.join("\n") + "\n"
end

## MCGalaxy's files by path: the server's properties, the block and command permissions, the reach of each player of
## the benchmark, the properties of its main level, and the welcome text, which players joining together on a fresh
## server would otherwise race to create (a sharing violation that stalls their join).
def mcgalaxy_files(port: Int) -> Map[String, String]
  {
    "properties/server.properties": lines(mcgalaxy_properties(port)),
    "properties/place.properties": lines(RESTRICTED_BLOCKS.map { |block| "#{block} : 0 :  : " }),
    "properties/command.properties": lines(["ReachDistance : 0 :  : "]),
    "extra/reach.txt": lines((0...MAX_PLAYERS).map { |index| "#{Plan.player_name(index)} #{REACH}" }),
    "levels/level properties/main.properties": lines(["GrassGrowth = false", "Physics = 0"]),
    "text/welcome.txt": lines(["Welcome"]),
  }
end

private

LEVEL = "bench"
WIDTH = 256
HEIGHT = 64
LENGTH = 256
MAX_PLAYERS = 127
LOG = "server.log"
SIGNALLED = [0, 143]
LEVEL_WAIT_MS = 60_000
POLL_MS = 100
SEND_MS = 5_000
SHIM = "bench/peer_addr_shim.c"
BUILD_MS = 60_000
# Bedrock (7) is for operators, water (8) and lava (10) for advanced builders; the benchmark places blocks 1 to 48.
RESTRICTED_BLOCKS = [7, 8, 10]
# In 1/32 of a block: 256 blocks, which reach every block of the level from its middle (the default is 5).
REACH = 8_192

def mcgalaxy_properties(port: Int) -> List[String]
  [
    "port = #{port}",
    "listen-ip = 127.0.0.1",
    "max-players = #{MAX_PLAYERS}",
    "max-guests = #{MAX_PLAYERS}",
    "verify-names = false",
    "position-interval = 50",
    "block-spam-check = false",
    "ip-spam-check = false",
    "check-updates = false",
    "HeartbeatURL = http://127.0.0.1:1/heartbeat.jsp",
  ]
end

def kind_of(name: String) -> Kind
  case name
    "cserver" -> Kind.Cserver
    "mcgalaxy" -> Kind.Mcgalaxy
    _ -> Kind.Agentica
  end
end

def lines(items: List[String]) -> String = items.join("\n") + "\n"

def fresh(work: String, name: String) -> Result[String]
  dir = "#{work}/#{name}"
  try Path.remove(dir)
  try Dir.mkdir(dir)
  ok(dir)
end

def write_files(dir: String, files: Map[String, String]) -> Result[Void]
  for path in files.keys
    folders = path.split("/")
    try Dir.mkdir("#{dir}/#{folders.take(folders.length - 1).join("/")}")
    try File.write_text("#{dir}/#{path}", files.get(path, ""))
  end

  ok()
end

# cserver lets 4 players come from one address (its setting is clamped to 5); all the players of the benchmark come
# from 127.0.0.1.
def absolute(target: Target) -> Result[Target]
  return ok(target) if target.kind == Kind.Agentica

  try Dir.mkdir(target.work)
  ok(target.with(path: try Path.real(target.path), work: try Path.real(target.work)))
end

def build_shim(work: String) -> Result[String]
  library = "#{work}/peer_addr_shim.so"
  compiler = try Process.spawn_captured("cc", ["-shared", "-fPIC", "-O2", "-o", library, SHIM, "-ldl"])
  built = try Process.output(compiler, BUILD_MS)
  code = try Process.wait(compiler, BUILD_MS)
  return error("the shim of cserver did not build: #{built.stderr}") if code != 0

  ok(library)
end

# MCGalaxy runs from the folder of its executable, so each run gets a copy of the build.
def mcgalaxy_launch(target: Target, dir: String, port: Int) -> Result[Server.Launch]
  try copy_tree(target.path, dir)
  try write_files(dir, mcgalaxy_files(port))
  launch = Server.Launch(
    command: target.dotnet,
    args: ["MCGalaxyCLI.dll"],
    dir: dir,
    env: {},
    log: "#{dir}/#{LOG}",
    codes: SIGNALLED,
  )

  if target.dotnet == ""
    ok(launch.with(command: "mono", args: ["MCGalaxyCLI.exe"]))
  else
    ok(launch)
  end
end

def copy_tree(from: String, to: String) -> Result[Void]
  try Dir.mkdir(to)
  names = try Dir.list(from)
  for name in names
    info = try File.stat("#{from}/#{name}")
    if info.kind == "directory"
      try copy_tree("#{from}/#{name}", "#{to}/#{name}")
    else
      try File.copy("#{from}/#{name}", "#{to}/#{name}")
    end
  end

  ok()
end

def make_level(server: Server.Server, dir: String) -> Result[Void]
  try Process.send(server.process, "/newlvl #{LEVEL} #{WIDTH} #{HEIGHT} #{LENGTH} flat\n", SEND_MS)
  deadline_ms = Time.monotonic_ms() + LEVEL_WAIT_MS
  while Time.monotonic_ms() < deadline_ms
    log = File.read_text("#{dir}/#{LOG}").unwrap_or("")
    return ok() if log.include?("SAVED: Level \"#{LEVEL}\"")

    Task.sleep(POLL_MS)
  end

  error("MCGalaxy did not save the level #{LEVEL}")
end
