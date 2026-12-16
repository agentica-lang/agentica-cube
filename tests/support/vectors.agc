## Packets with their bytes, written by hand from the wire table of docs/protocol.md.

import Protocol from "../../src/protocol/protocol"
import {hex, padded, zeros} from "hex"
import Wire from "wire"

struct ClientCase
  name: String
  packet: Wire.ClientPacket
  bytes: Bytes
end

struct ServerCase
  name: String
  packet: Protocol.ServerPacket
  bytes: Bytes
end

def client_cases() -> List[ClientCase]
  [
    ClientCase(
      name: "identification",
      packet: Wire.ClientPacket.Identify(Protocol.Identification(version: 7, name: "Steve")),
      bytes: hex("00 07") + padded("53 74 65 76 65", 64) + padded("2d", 64) + hex("00"),
    ),
    ClientCase(
      name: "identification with the CPE byte",
      packet: Wire.ClientPacket.Identify(Protocol.Identification(version: 7, name: "a_1")),
      bytes: hex("00 07") + padded("61 5f 31", 64) + padded("", 64) + hex("42"),
    ),
    ClientCase(
      name: "set block create",
      packet: Wire.ClientPacket.Edit(Protocol.BlockEdit(x: 1, y: 2, z: 3, mode: 1, block: 1)),
      bytes: hex("05 00 01 00 02 00 03 01 01"),
    ),
    ClientCase(
      name: "set block destroy at the short limits",
      packet: Wire.ClientPacket.Edit(Protocol.BlockEdit(x: -1, y: 32_767, z: -32_768, mode: 0, block: 49)),
      bytes: hex("05 ff ff 7f ff 80 00 00 31"),
    ),
    ClientCase(
      name: "pose",
      packet: Wire.ClientPacket.Move(Protocol.ClientPose(id: 255, x: 128, y: 2_099, z: 256, yaw: 64, pitch: 16)),
      bytes: hex("08 ff 00 80 08 33 01 00 40 10"),
    ),
    ClientCase(
      name: "pose with negative and extreme values",
      packet: Wire.ClientPacket.Move(Protocol.ClientPose(id: 3, x: -128, y: -32_768, z: 32_767, yaw: 0, pitch: 9)),
      bytes: hex("08 03 ff 80 80 00 7f ff 00 09"),
    ),
    ClientCase(
      name: "pose at zero, minus one and the byte limits",
      packet: Wire.ClientPacket.Move(Protocol.ClientPose(id: 0, x: 0, y: -1, z: 0, yaw: 255, pitch: 255)),
      bytes: hex("08 00 00 00 ff ff 00 00 ff ff"),
    ),
    ClientCase(
      name: "message",
      packet: Wire.ClientPacket.Say(Wire.ClientChat(unused: 255, text: "hello")),
      bytes: hex("0d ff") + padded("68 65 6c 6c 6f", 64),
    ),
    ClientCase(
      name: "empty message",
      packet: Wire.ClientPacket.Say(Wire.ClientChat(unused: 1, text: "")),
      bytes: hex("0d 01") + padded("", 64),
    ),
  ]
end

def server_cases() -> List[ServerCase]
  [
    ServerCase(
      name: "server identification",
      packet: Protocol.ServerPacket.Hello(
        Protocol.ServerInfo(version: 7, name: "Mini", motd: "Welcome", user_type: 0),
      ),
      bytes: hex("00 07") + padded("4d 69 6e 69", 64) + padded("57 65 6c 63 6f 6d 65", 64) + hex("00"),
    ),
    ServerCase(
      name: "server identification of an operator",
      packet: Protocol.ServerPacket.Hello(Protocol.ServerInfo(version: 7, name: "M", motd: "", user_type: 100)),
      bytes: hex("00 07") + padded("4d", 64) + padded("", 64) + hex("64"),
    ),
    ServerCase(name: "ping", packet: Protocol.ServerPacket.Ping, bytes: hex("01")),
    ServerCase(name: "level initialize", packet: Protocol.ServerPacket.LevelStart, bytes: hex("02")),
    ServerCase(
      name: "level chunk zero padded",
      packet: Protocol.ServerPacket.Chunk(Protocol.LevelChunk(data: hex("01 02 03 04"), percent: 50)),
      bytes: hex("03 00 04 01 02 03 04") + zeros(1_020) + hex("32"),
    ),
    ServerCase(
      name: "level chunk full",
      packet: Protocol.ServerPacket.Chunk(Protocol.LevelChunk(data: hex("ab" * 1_024), percent: 100)),
      bytes: hex("03 04 00") + hex("ab" * 1_024) + hex("64"),
    ),
    ServerCase(
      name: "level chunk empty",
      packet: Protocol.ServerPacket.Chunk(Protocol.LevelChunk(data: hex(""), percent: 0)),
      bytes: hex("03 00 00") + zeros(1_024) + hex("00"),
    ),
    ServerCase(
      name: "level finalize",
      packet: Protocol.ServerPacket.LevelEnd(Protocol.Dimensions(x: 256, y: 64, z: 256)),
      bytes: hex("04 01 00 00 40 01 00"),
    ),
    ServerCase(
      name: "set block",
      packet: Protocol.ServerPacket.Block(Protocol.BlockChange(x: 1, y: 2, z: 3, block: 1)),
      bytes: hex("06 00 01 00 02 00 03 01"),
    ),
    ServerCase(
      name: "spawn player",
      packet: Protocol.ServerPacket.Spawned(
        Protocol.Spawn(id: 3, name: "Alice", x: 128, y: 2_099, z: -128, yaw: 64, pitch: 16),
      ),
      bytes: hex("07 03") + padded("41 6c 69 63 65", 64) + hex("00 80 08 33 ff 80 40 10"),
    ),
    ServerCase(
      name: "spawn player itself",
      packet: Protocol.ServerPacket.Spawned(Protocol.Spawn(id: 255, name: "Bob", x: 0, y: 0, z: 0, yaw: 0, pitch: 0)),
      bytes: hex("07 ff") + padded("42 6f 62", 64) + zeros(8),
    ),
    ServerCase(
      name: "teleport",
      packet: Protocol.ServerPacket.Teleported(
        Protocol.Teleport(id: 255, x: 128, y: 2_099, z: 256, yaw: 128, pitch: 0),
      ),
      bytes: hex("08 ff 00 80 08 33 01 00 80 00"),
    ),
    ServerCase(
      name: "position and orientation update",
      packet: Protocol.ServerPacket.Moved(Protocol.MoveTurn(id: 5, dx: 1, dy: -1, dz: 127, yaw: 16, pitch: 32)),
      bytes: hex("09 05 01 ff 7f 10 20"),
    ),
    ServerCase(
      name: "position update",
      packet: Protocol.ServerPacket.Shifted(Protocol.Shift(id: 5, dx: -128, dy: 0, dz: 127)),
      bytes: hex("0a 05 80 00 7f"),
    ),
    ServerCase(
      name: "orientation update",
      packet: Protocol.ServerPacket.Turned(Protocol.Turn(id: 5, yaw: 255, pitch: 0)),
      bytes: hex("0b 05 ff 00"),
    ),
    ServerCase(name: "despawn", packet: Protocol.ServerPacket.Despawned(5), bytes: hex("0c 05")),
    ServerCase(
      name: "message from a notice",
      packet: Protocol.ServerPacket.Chat(Protocol.ServerChat(id: 255, text: "Hello")),
      bytes: hex("0d ff") + padded("48 65 6c 6c 6f", 64),
    ),
    ServerCase(
      name: "message from a player",
      packet: Protocol.ServerPacket.Chat(Protocol.ServerChat(id: 0, text: "a: ~ b")),
      bytes: hex("0d 00") + padded("61 3a 20 7e 20 62", 64),
    ),
    ServerCase(
      name: "disconnect",
      packet: Protocol.ServerPacket.Kick("Server closed"),
      bytes: hex("0e") + padded("53 65 72 76 65 72 20 63 6c 6f 73 65 64", 64),
    ),
    ServerCase(name: "update user type", packet: Protocol.ServerPacket.UserType(100), bytes: hex("0f 64")),
  ]
end
