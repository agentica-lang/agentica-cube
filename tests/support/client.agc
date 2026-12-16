## A real TCP client of a server started in the test process on a free port.

import Config from "../../src/config"
import Net from "../../src/net/net"

READ_TIMEOUT_MS = 5_000

def start(options: List[String]) -> Net.Server = Net.start(Config.parse(["--port", "0"] + options).unwrap!).unwrap!

def connect(server: Net.Server) -> TCP.Socket = TCP.connect("127.0.0.1", server.port, READ_TIMEOUT_MS).unwrap!

def send(socket: TCP.Socket, bytes: Bytes) -> Result[Void] = TCP.send_bytes(socket, bytes, READ_TIMEOUT_MS)

## Everything the server sends until it closes the connection.
def read_until_closed(socket: TCP.Socket) -> Result[Bytes]
  received = "".bytes
  while true
    data = try TCP.recv_bytes(socket, 4_096, READ_TIMEOUT_MS)
    return ok(received) if data.empty?

    received = received + data
  end

  ok(received)
end

## Whether the server closed the connection without sending anything, as an end of stream or as a reset: a connection
## that the server had not accepted yet when it closed gets a reset.
def closed_silently?(read: Result[Bytes]) -> Bool
  case read
    ok(data) -> data.empty?
    error(e) -> e.is_a?("net.closed")
  end
end
