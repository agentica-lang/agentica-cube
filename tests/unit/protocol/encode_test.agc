import Binary from "std/binary"
import Protocol from "../../../src/protocol/protocol"
import {server_cases, ServerCase} from "../../support/vectors"

def encodes(row: ServerCase) -> Test.Case
  Test.test("encodes #{row.name}") do Test.eq(Protocol.encode_server(row.packet), row.bytes) end
end

def halts_on_a_chunk_of_1025_bytes() -> Test.Case
  Test.test("halts on a chunk of 1025 bytes") do
    data = Bytes.from_list((0...1_025).map { |_| 1 }).unwrap!
    packet = Protocol.ServerPacket.Chunk(Protocol.LevelChunk(data: data, percent: 0))
    task = Task.spawn do ok(Protocol.encode_server(packet).length) end
    Test.error?(Task.await(task))
  end
end

def a_teleport_has_its_fixed_size() -> Test.Case
  Test.test("a teleport has its fixed size") do
    teleport = Protocol.Teleport(id: 0, x: -32_768, y: 32_767, z: 0, yaw: 255, pitch: 0)
    Test.eq(Protocol.encode_server(Protocol.ServerPacket.Teleported(teleport)).length, Protocol.TELEPORT_SIZE)
  end
end

# The teleport as std/binary writes it: the encoder before it built the bytes itself.
def binary_teleport(to: Protocol.Teleport) -> Bytes
  Bytes.concat([
    Binary.write_u8(8.to_uint8!),
    Binary.write_u8(to.id.to_uint8!),
    Binary.write_i16_be(to.x.to_int16!),
    Binary.write_i16_be(to.y.to_int16!),
    Binary.write_i16_be(to.z.to_int16!),
    Binary.write_u8(to.yaw.to_uint8!),
    Binary.write_u8(to.pitch.to_uint8!),
  ])
end

def a_teleport_at_the_edges_has_the_bytes_of_std_binary() -> Test.Case
  Test.test("a teleport at the edges has the bytes of std/binary") do
    teleports = [
      Protocol.Teleport(id: 0, x: -32_768, y: -1, z: 0, yaw: 0, pitch: 127),
      Protocol.Teleport(id: 127, x: 32_767, y: -256, z: 255, yaw: 128, pitch: 255),
      Protocol.Teleport(id: 255, x: 1, y: 256, z: -32_767, yaw: 255, pitch: 0),
    ]

    Test.eq(
      teleports.map { |to| Protocol.encode_server(Protocol.ServerPacket.Teleported(to)) },
      teleports.map { |to| binary_teleport(to) },
    )
  end
end

def halts_on_a_teleport_outside_the_shorts() -> Test.Case
  Test.test("halts on a teleport outside the shorts") do
    teleport = Protocol.Teleport(id: 0, x: 40_000, y: 0, z: 0, yaw: 0, pitch: 0)
    task = Task.spawn do ok(Protocol.encode_server(Protocol.ServerPacket.Teleported(teleport)).length) end
    Test.error?(Task.await(task))
  end
end

def main() -> Void
  Test.run(
    server_cases().map(&encodes) +
    [
      halts_on_a_chunk_of_1025_bytes(),
      a_teleport_has_its_fixed_size(),
      a_teleport_at_the_edges_has_the_bytes_of_std_binary(),
      halts_on_a_teleport_outside_the_shorts(),
    ],
  )
end
