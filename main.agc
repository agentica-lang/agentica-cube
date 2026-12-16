import OP from "std/option_parser"
import Config from "src/config"
import Net from "src/net/net"

def main() -> Void
  config = OP.run!(Config.parse(System.args()))
  signals = System.subscribe([System.Signal.Term, System.Signal.Int]).unwrap!
  case Net.start(config)
    error(e) ->
      IO.warn("cannot start: #{e.message}")
      System.exit(1)
    ok(server) ->
      wait_for(signals)
      Net.stop(server)
  end
end

private

SIGNAL_WAIT_MS = 3_600_000

def wait_for(signals: Channel[System.Signal]) -> Void
  received = false
  while not received
    received = signals.recv(SIGNAL_WAIT_MS).ok?
  end
end
