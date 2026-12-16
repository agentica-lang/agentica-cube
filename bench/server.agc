## The server under test: main.agc as a child process, so that its CPU and memory are read apart from the players.

struct Server
  pid: Int
  port: Int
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

## Runs `body` with a server on a free port, given these options, and stops it (SIGTERM, a clean end) whatever `body`
## returns.
def serve[T](env: Map[String, String], options: List[String], body: Fn[Server, Result[T]]) -> Result[T]
  port = try free_port()
  args = ["main.agc", "--port", port.to_s, "--world", ":memory:"] + options
  process = try Process.spawn_captured(System.executable(), args, Process.Options(env: env))
  result = run(process, port, body)
  stopped = stop(process)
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
  body.call(Server(pid: pid, port: port))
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

def stop(process: Process) -> Result[Void]
  try Process.signal(process, System.Signal.Term)
  code = try Process.wait(process, STOP_WAIT_MS)
  return error("the server ended with code #{code}") if code != 0

  ok()
end
