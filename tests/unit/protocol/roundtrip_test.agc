import Wire from "../../support/wire"
import Protocol from "../../../src/protocol/protocol"
import {client_cases, server_cases, ClientCase, ServerCase} from "../../support/vectors"

def client_round(row: ClientCase) -> Test.Case
  Test.test("client #{row.name}: encode of decode") do
    decoded = try Protocol.decode_client(row.bytes)
    Test.eq(Wire.encode_client(decoded), row.bytes)
  end
end

def client_round_from_packet(row: ClientCase) -> Test.Case
  Test.test("client #{row.name}: decode of encode") do
    Test.eq(Protocol.decode_client(Wire.encode_client(row.packet)), ok(row.packet))
  end
end

def server_round(row: ServerCase) -> Test.Case
  Test.test("server #{row.name}: encode of decode") do
    decoded = try Wire.decode_server(row.bytes)
    Test.eq(Protocol.encode_server(decoded), row.bytes)
  end
end

def server_round_from_packet(row: ServerCase) -> Test.Case
  Test.test("server #{row.name}: decode of encode") do
    Test.eq(Wire.decode_server(Protocol.encode_server(row.packet)), ok(row.packet))
  end
end

def main() -> Void
  clients = client_cases()
  servers = server_cases()
  Test.run(
    clients.map(&client_round) +
    clients.map(&client_round_from_packet) +
    servers.map(&server_round) +
    servers.map(&server_round_from_packet),
  )
end
