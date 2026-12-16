import Logger from "std/logger"
import OP from "std/option_parser"
import Config from "src/config"
import Net from "src/net/net"

struct Stopper
  signals: Channel[System.Signal]
  server: Net.Server
end

def main() -> Void
  config = OP.run!(Config.parse(System.args()))
  signals = System.subscribe([System.Signal.Term, System.Signal.Int]).unwrap!
  case Net.start(config, &now_ms)
    error(e) ->
      IO.warn("cannot start: #{e.message}")
      System.exit(1)
    ok(server) ->
      _ = Task.spawn(&stop_on_signal, Stopper(signals: signals, server: server))
      case Net.wait(server)
        ok(_) -> Logger.info("stopped")
        error(e) ->
          Logger.err("server failed", {"error": e.message})
          System.exit(1)
      end
  end
end

private

SIGNAL_WAIT_MS = 3_600_000

def stop_on_signal(stopper: Stopper) -> Void
  received = false
  while not received
    received = stopper.signals.recv(SIGNAL_WAIT_MS).ok?
  end

  _ = Net.stop(stopper.server)
end

def now_ms() -> Int = Time.monotonic_ms()
