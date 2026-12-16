## The server under test as a child process, so that its CPU and memory are read apart from the players.

struct Server
  pid: Int
  port: Int
  process: Process
end

## How to start a server on its port: in `dir`, with `env` added to the environment, its output in `log` (none: kept in
## memory and dropped), and the exit codes of a clean stop by SIGTERM.
struct Launch
  command: String
  args: List[String]
  dir: String
  env: Map[String, String]
  log: String
  codes: List[Int]
end

## Our main.agc with these options, its world in memory only.
def ours(port: Int, options: List[String]) -> Launch
  args = ["main.agc", "--port", port.to_s, "--world", ":memory:"] + options
  Launch(command: System.executable(), args: args, dir: ".", env: {}, log: "", codes: [0])
end

## The environment that makes the server's VM write its profile to `path` when it ends.
def profile_env(path: String, folded: Bool) -> Map[String, String]
  env = {"AGENTICA_VM_TRACE": "profile", "AGENTICA_VM_TRACE_FILE": path}
  if folded
    env.put("AGENTICA_PROFILE_FORMAT", "folded")
  else
    env
  end
end

## Runs `body` with the server that `launch` readies on a free port, and stops it (SIGTERM, a clean end) whatever
## `body` returns.
def serve[T](env: Map[String, String], launch: Fn[Int, Result[Launch]], body: Fn[Server, Result[T]]) -> Result[T]
  port = try free_port()
  ready = try launch.call(port)
  process = try start(ready, env)
  result = run(process, port, body)
  stopped = stop(process, ready)
  Process.close(process)
  value = try result
  try stopped
  ok(value)
end

private

LISTEN_WAIT_MS = 60_000
PROBE_MS = 1_000
PROBE_PAUSE_MS = 50
STOP_WAIT_MS = 60_000

def run[T](process: Process, port: Int, body: Fn[Server, Result[T]]) -> Result[T]
  try accepting(port)
  pid = try Process.pid(process)
  body.call(Server(pid: pid, port: port, process: process))
end

# Another server's output goes to its log and its input stays open: cserver reads commands from it.
def start(launch: Launch, profile: Map[String, String]) -> Result[Process]
  env = profile
  for name in launch.env.keys
    env = env.put(name, launch.env.get(name, ""))
  end

  if launch.log == ""
    Process.spawn_captured(launch.command, launch.args, Process.Options(env: env, chdir: launch.dir))
  else
    options = Process.Options(env: env, chdir: launch.dir, out: launch.log, err: launch.log)
    Process.spawn(launch.command, launch.args, options)
  end
end

# The server logs to stderr, which the benchmark does not read: it is ready when a connection is accepted.
def accepting(port: Int) -> Result[Void]
  deadline_ms = Time.monotonic_ms() + LISTEN_WAIT_MS
  while Time.monotonic_ms() < deadline_ms
    case TCP.connect("127.0.0.1", port, PROBE_MS)
      ok(socket) ->
        TCP.close(socket)
        return ok()
      error(_) -> Task.sleep(PROBE_PAUSE_MS)
    end
  end

  error("the server did not accept connections")
end

# A port that is free now; the server takes it a moment later.
def free_port() -> Result[Int]
  listener = try TCP.listen("127.0.0.1", 0)
  port = TCP.local_port(listener)
  TCP.close_listener(listener)
  ok(port)
end

# cserver's console (readline) acts on the signal only once its input wakes it, so the input closes after the signal.
def stop(process: Process, launch: Launch) -> Result[Void]
  try Process.signal(process, System.Signal.Term)
  if launch.log != ""
    try Process.close_stdin(process, STOP_WAIT_MS)
  end

  code = try Process.wait(process, STOP_WAIT_MS)
  return error("the server ended with code #{code}") if not launch.codes.include?(code)

  ok()
end
