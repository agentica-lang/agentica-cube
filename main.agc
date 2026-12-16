import Logger from "std/logger"
import OP from "std/option_parser"
import Config from "src/config"
import Net from "src/net/net"
import Storage from "src/storage/storage"
import World from "src/world/world"

struct Stopper
  signals: Channel[System.Signal]
  server: Net.Server
end

def main() -> Void
  config = OP.run!(Config.parse(System.args(), Random.int(Config.MIN_SEED, Config.MAX_SEED)))
  signals = System.subscribe([System.Signal.Term, System.Signal.Int]).unwrap!
  case Storage.open(config.world)
    error(e) ->
      IO.warn("cannot start: #{e.message}")
      System.exit(1)
    ok(store) -> serve(config, store, signals)
  end
end

private

SIGNAL_WAIT_MS = 3_600_000

def serve(config: Config.Config, store: World.Store, signals: Channel[System.Signal]) -> Void
  case Net.start(config, store, &now_ms)
    error(e) ->
      IO.warn("cannot start: #{e.message}")
      System.exit(1)
    ok(server) ->
      stopping = Task.spawn(&stop_on_signal, Stopper(signals: signals, server: server))
      case Net.wait(server)
        ok(_) -> finish(stopping)
        error(e) ->
          Logger.err("server failed", {"error": e.message})
          System.exit(1)
      end
  end
end

def finish(stopping: Task[Result[Void]]) -> Void
  case Task.await(stopping)
    ok(_) -> Logger.info("stopped")
    error(e) ->
      Logger.err("stopped with an error", {"error": e.message})
      System.exit(1)
  end
end

def stop_on_signal(stopper: Stopper) -> Result[Void]
  received = false
  while not received
    received = stopper.signals.recv(SIGNAL_WAIT_MS).ok?
  end

  Net.stop(stopper.server)
end

def now_ms() -> Int = Time.monotonic_ms()
