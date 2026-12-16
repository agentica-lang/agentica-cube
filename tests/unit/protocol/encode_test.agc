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

def main() -> Void
  Test.run(server_cases().map(&encodes) + [halts_on_a_chunk_of_1025_bytes(), a_teleport_has_its_fixed_size()])
end
