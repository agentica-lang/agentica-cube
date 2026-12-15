import Wire from "../../support/wire"
import Protocol from "../../../src/protocol/protocol"
import {client_cases, server_cases, ClientCase, ServerCase} from "../../support/vectors"

def client_round(row: ClientCase) -> Test.Case
  Test.test("client #{row.name}: decode of encode") do
    Test.eq(Protocol.decode_client(Wire.encode_client(row.packet)), ok(row.packet))
  end
end

def server_round(row: ServerCase) -> Test.Case
  Test.test("server #{row.name}: decode of encode") do
    Test.eq(Wire.decode_server(Protocol.encode_server(row.packet)), ok(row.packet))
  end
end

def main() -> Void
  Test.run(client_cases().map(&client_round) + server_cases().map(&server_round))
end
