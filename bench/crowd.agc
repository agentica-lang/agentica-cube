## Synthetic players over real TCP. They join together, then send poses or edits at a steady rate, and count how long
## what the others sent took to reach the players of the load; the joiners of a plan come one by one while they work.
## The numbers are counts by value in tables the players share.

import Plan from "plan"
import Server from "server"
import Stamp from "stamp"
import Stream from "stream"
import Usage from "usage"
import Protocol from "../src/protocol/protocol"
import {identify_as} from "../tests/support/client"
import Wire from "../tests/support/wire"

## The server and the benchmark between two moments: the time that went by and the CPU time each one used.
struct Window
  wall_ms: Int
  server_cpu_ms: Int
  bench_cpu_ms: Int
end

struct Outcome
  joining: Window
  running: Window
  at_start: Usage.Usage
  level_ms: Map[Int, Int]
  latency_ms: Map[Int, Int]
  lag_ms: Map[Int, Int]
  at_end: Usage.Usage
  after_leaving: Usage.Usage
end

## `plan.clients` players join and see each other; then, for `plan.seconds`, each sends 20 packets a second of its load
## while the joiners come; then they leave. The server is a fresh one.
def run(server: Server.Server, plan: Plan.Plan) -> Result[Outcome]
  crowd = Crowd(
    plan: plan,
    port: server.port,
    level: ATS.new(),
    latency: ATS.new(),
    lag: ATS.new(),
    joined: Channel.new(),
    go: Channel.new(),
    sent: Channel.new(),
    stop: Channel.new(),
  )

  before = try snapshot(server)
  clients = (0...plan.clients).map { |index| Task.spawn(&play, Player(crowd: crowd, index: index)) }
  try wait_for(crowd.joined, plan.clients, JOIN_WAIT_MS)
  joined = try snapshot(server)
  for _ in clients
    _ = crowd.go.send(0, 0)
  end

  late = (plan.clients...(plan.clients + plan.joiners)).map do |index|
    Task.spawn(&play, Player(crowd: crowd, index: index))
  end

  try wait_for(crowd.sent, plan.clients, plan.seconds * 1_000 + JOIN_WAIT_MS)
  try wait_for(crowd.joined, plan.joiners, JOIN_WAIT_MS)
  done = try snapshot(server)
  at_end = try Usage.read(server.pid)
  for _ in clients + late
    _ = crowd.stop.send(0, 0)
  end

  for task in clients + late
    try Task.await(task)
  end

  Task.sleep(SETTLE_MS)
  ok(
    Outcome(
      joining: window(before, joined),
      running: window(joined, done),
      at_start: before.server,
      level_ms: ATS.to_map(crowd.level),
      latency_ms: ATS.to_map(crowd.latency),
      lag_ms: ATS.to_map(crowd.lag),
      at_end: at_end,
      after_leaving: try Usage.read(server.pid),
    ),
  )
end

private

JOIN_WAIT_MS = 60_000
CONNECT_MS = 30_000
SEND_MS = 30_000
SETTLE_MS = 1_000
DRAIN_MS = 500
READ_SIZE = 65_536
POSE_Y = 2_048

struct Crowd
  plan: Plan.Plan
  port: Int
  level: ATS[Int, Int]
  latency: ATS[Int, Int]
  lag: ATS[Int, Int]
  joined: Channel[Int]
  go: Channel[Int]
  sent: Channel[Int]
  stop: Channel[Int]
end

struct Player
  crowd: Crowd
  index: Int
end

struct Snapshot
  at_ms: Int
  server: Usage.Usage
  bench: Usage.Usage
end

struct Listen
  player: Player
  socket: TCP.Socket
  started_ms: Int
end

def now_ms() -> Int = Time.monotonic_ns() / 1_000_000

def snapshot(server: Server.Server) -> Result[Snapshot]
  server_usage = try Usage.read(server.pid)
  bench_usage = try Usage.read(System.pid())
  ok(Snapshot(at_ms: now_ms(), server: server_usage, bench: bench_usage))
end

def window(from: Snapshot, to: Snapshot) -> Window
  Window(
    wall_ms: to.at_ms - from.at_ms,
    server_cpu_ms: to.server.cpu_ms - from.server.cpu_ms,
    bench_cpu_ms: to.bench.cpu_ms - from.bench.cpu_ms,
  )
end

def wait_for(channel: Channel[Int], count: Int, wait_ms: Int) -> Result[Void]
  for _ in 0...count
    try channel.recv(wait_ms)
  end

  ok()
end

# One player: it owns its socket, listens in a task, and sends from its own. A joiner waits for its turn to connect and
# sends nothing. Every player listens until all of them have sent and joined: a slow one still gets what the fast ones
# sent last.
def play(player: Player) -> Result[Void]
  crowd = player.crowd
  plan = crowd.plan
  late = Plan.joiner?(plan, player.index)
  if late
    Task.sleep(((player.index - plan.clients) * plan.seconds * 1_000) / plan.joiners)
  end

  started_ms = now_ms()
  socket = try TCP.connect("127.0.0.1", crowd.port, CONNECT_MS)
  try TCP.send_bytes(socket, identify_as(Plan.player_name(player.index)), SEND_MS)
  listener = Task.spawn(&listen, Listen(player: player, socket: socket, started_ms: started_ms))
  if not late
    try crowd.go.recv(JOIN_WAIT_MS)
    try send_load(player, socket)
    _ = crowd.sent.send(0, 0)
  end

  try crowd.stop.recv(plan.seconds * 1_000 + JOIN_WAIT_MS)

  case Task.await(listener, DRAIN_MS)
    Await.Done(ended) -> error("the player stopped listening: #{try_message(ended)}")
    Await.TimedOut ->
      Task.cancel(listener)
      ok()
  end
end

def try_message(ended: Result[Void]) -> String
  case ended
    error(e) -> e.message
    ok(_) -> "the server closed the connection"
  end
end

def send_load(player: Player, socket: TCP.Socket) -> Result[Void]
  plan = player.crowd.plan
  case plan.load
    Plan.Load.Idle ->
      Task.sleep(plan.seconds * 1_000)
      ok()
    Plan.Load.Poses -> send_paced(player, socket, &pose)
    Plan.Load.Edits -> send_paced(player, socket, &edit)
  end
end

# Packets at a steady rate: each is due at a fixed time, and the lateness of the send is counted.
def send_paced(player: Player, socket: TCP.Socket, packet: Fn[Int, Int, Bytes]) -> Result[Void]
  crowd = player.crowd
  period_ms = 1_000 / Plan.PACKET_RATE
  start_ms = now_ms() + (player.index * period_ms) / crowd.plan.clients
  previous_ms = 0
  for count in 0...(crowd.plan.seconds * Plan.PACKET_RATE)
    due_ms = start_ms + count * period_ms
    wait_ms = due_ms - now_ms()
    if wait_ms > 0
      Task.sleep(wait_ms)
    end

    sent_ms = Stamp.stamped_ms(now_ms(), previous_ms)
    previous_ms = sent_ms
    crowd.lag.add(sent_ms - due_ms, 1)
    try TCP.send_bytes(socket, packet.call(player.index, sent_ms), SEND_MS)
  end

  ok()
end

def pose(index: Int, sent_ms: Int) -> Bytes
  pose = Protocol.ClientPose(id: 255, x: Stamp.pose_x(sent_ms), y: POSE_Y, z: 1_000 + index, yaw: 0, pitch: 0)
  Wire.encode_client(Wire.ClientPacket.Move(pose))
end

def edit(index: Int, sent_ms: Int) -> Bytes
  change = Protocol.BlockEdit(
    x: Stamp.edit_x(sent_ms),
    y: 63 - index % 8,
    z: Stamp.edit_z(sent_ms),
    mode: 1,
    block: Stamp.player_block(index),
  )

  Wire.encode_client(Wire.ClientPacket.Edit(change))
end

# Reads everything the server sends: the join, which is timed, and then the packets of the others. A player has joined
# when it has seen itself and the others that were to come before it; a joiner, only itself.
def listen(listen: Listen) -> Result[Void]
  player = listen.player
  crowd = player.crowd
  others_due = others_due(crowd.plan, player.index)
  rest = "".bytes
  level_seen = false
  self_seen = false
  others_seen = 0
  announced = false
  while true
    data = try TCP.recv_bytes(listen.socket, READ_SIZE)
    return error("the server closed the connection") if data.empty?

    received_ms = now_ms()
    cut = try Stream.cut(rest + data)
    rest = cut.rest
    return error("the server kicked the player") if cut.frames.any? { |frame| frame[0] == 14 }

    if not level_seen and cut.frames.any? { |frame| frame[0] == 4 }
      level_seen = true
      if Plan.measured?(crowd.plan, player.index)
        crowd.level.add(received_ms - listen.started_ms, 1)
      end
    end

    if not announced
      self_seen = self_seen or cut.frames.any? { |frame| frame[0] == 7 and frame[1] == 255 }
      others_seen = others_seen + cut.frames.count { |frame| frame[0] == 7 and frame[1] != 255 }
      announced = self_seen and others_seen >= others_due
      if announced
        _ = crowd.joined.send(0, 0)
      end
    end

    if not Plan.joiner?(crowd.plan, player.index)
      count_latencies(player, cut.frames, received_ms)
    end
  end

  ok()
end

def count_latencies(player: Player, frames: List[Bytes], received_ms: Int) -> Void
  latencies = case player.crowd.plan.load
    Plan.Load.Poses -> pose_latencies(frames, received_ms)
    Plan.Load.Edits -> edit_latencies(frames, received_ms, Stamp.player_block(player.index))
    Plan.Load.Idle -> []
  end

  counts = latencies.tally
  for latency in counts.keys
    player.crowd.latency.add(latency, counts.get(latency, 0))
  end
end

def pose_latencies(frames: List[Bytes], received_ms: Int) -> List[Int]
  frames.select { |frame| frame[0] == 8 }.map { |frame| Stamp.pose_latency(frame, received_ms) }
end

def others_due(plan: Plan.Plan, index: Int) -> Int
  if Plan.joiner?(plan, index)
    0
  else
    plan.clients - 1
  end
end

# The player gets its own edits back too: they are not what another player would see.
def edit_latencies(frames: List[Bytes], received_ms: Int, own: Int) -> List[Int]
  others = frames.select { |frame| frame[0] == 6 and frame[7] != own }
  others.map { |frame| Stamp.edit_latency(frame, received_ms) }
end
