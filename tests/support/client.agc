## A real TCP client of a server started in the test process on a free port.

import Logger from "std/logger"
import App from "../../src/app/app"
import Config from "../../src/config"
import Net from "../../src/net/net"
import Players from "../../src/players/players"
import World from "../../src/world/world"
import Memory from "memory_store"
import {hex, padded, padded_text} from "hex"
import {server_frame_size} from "wire"

READ_TIMEOUT_MS = 5_000

## A server over a world in memory, which nothing keeps after it.
def start(options: List[String]) -> Net.Server = start_over(Memory.open(Memory.new_place()), options)

## A server of the world in this store, which it closes when it stops.
def start_over(store: World.Store, options: List[String]) -> Net.Server = try_start(store, options).unwrap!

## What `Net.start` says of a world in this store.
def try_start(store: World.Store, options: List[String]) -> Result[Net.Server]
  Net.start(Config.parse(["--port", "0"] + options, 1).unwrap!, store, &now_ms)
end

def now_ms() -> Int = Time.monotonic_ms()

## The identification of a player: version 7, the name, a key and the last byte.
def identify_as(name: String) -> Bytes = hex("00 07") + padded_text(name, 64) + padded("2d", 64) + hex("00")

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

## Exactly `count` bytes, or the error of the socket.
def read_exact(socket: TCP.Socket, count: Int) -> Result[Bytes]
  received = "".bytes
  while received.length < count
    data = try TCP.recv_bytes(socket, count - received.length, READ_TIMEOUT_MS)
    return error("connection closed", kind: "net.closed") if data.empty?

    received = received + data
  end

  ok(received)
end

## The next packet the server sends, by the size its id has.
def read_frame(socket: TCP.Socket) -> Result[Bytes]
  id = try read_exact(socket, 1)
  size = try server_frame_size(id[0])
  rest = try read_exact(socket, size - 1)
  ok(id + rest)
end

## The packets of a join: the server identification, the level and the player's own spawn, the last.
def read_join(socket: TCP.Socket) -> Result[List[Bytes]]
  frames: List[Bytes] = []
  while frames.empty? or frames[frames.length - 1][0] != 7
    frames = frames.push(try read_frame(socket))
  end

  ok(frames)
end

## The join, and the notice of the player's own arrival that follows it.
def read_arrival(socket: TCP.Socket) -> Result[List[Bytes]]
  frames = try read_join(socket)
  arrival = try read_frame(socket)
  try Test.assert(arrival[0] == 13 and arrival[1] == 255, "the notice of the arrival follows the join")
  ok(frames)
end

## Reads whole packets until this one.
def read_until(socket: TCP.Socket, packet: Bytes) -> Result[Void]
  found = false
  while not found
    found = try read_frame(socket) == packet
  end

  ok()
end

## The server sends `packet` and closes. What the room sends may come before it or after it.
def closes_with(socket: TCP.Socket, packet: Bytes) -> Result[Void]
  try read_until(socket, packet)
  _ = try read_until_closed(socket)
  ok()
end

## A player that has the level and itself: the join read to its end.
def joined(server: Net.Server, name: String) -> Result[TCP.Socket]
  client = connect(server)
  try send(client, identify_as(name))
  try read_arrival(client)
  ok(client)
end

## Runs `body` with the log messages of the process in a channel, so a test can wait for the end of a session.
def with_log(body: Fn[Channel[String], Result[Void]]) -> Result[Void]
  events: Channel[String] = Channel.new()
  try Logger.attach("test", Logger.Level.Info) do |event| _ = events.send(event.message, 0) end
  result = body.call(events)
  _ = Logger.detach("test")
  result
end

def wait_for_log(events: Channel[String], message: String) -> Result[Void]
  found = false
  while not found
    found = try events.recv(READ_TIMEOUT_MS) == message
  end

  ok()
end

## Polls until the tasks that were cancelled have ended and no more than `before` are left.
def tasks_back_to?(before: Int) -> Bool
  deadline = Time.monotonic_ms() + READ_TIMEOUT_MS
  while Task.pending_count() > before and Time.monotonic_ms() < deadline
    Task.sleep(5)
  end

  Task.pending_count() <= before
end

## Polls until the room has this many players; whether it came before the deadline.
def players_online?(server: Net.Server, count: Int) -> Bool
  deadline = Time.monotonic_ms() + READ_TIMEOUT_MS
  while Players.count(App.Room.roster(server.room).unwrap!) != count and Time.monotonic_ms() < deadline
    Task.sleep(5)
  end

  Players.count(App.Room.roster(server.room).unwrap!) == count
end

## Polls until the only player of the room has this x; whether it came before the deadline.
def only_player_at_x?(server: Net.Server, x: Int) -> Bool
  deadline = Time.monotonic_ms() + READ_TIMEOUT_MS
  found = false
  while not found and Time.monotonic_ms() < deadline
    found = Players.online(App.Room.roster(server.room).unwrap!).map { |player| player.pose.x } == [x]
    Task.sleep(5)
  end

  found
end
