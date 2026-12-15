import Protocol from "../../../src/protocol/protocol"
import {server_cases, ServerCase} from "../../support/vectors"

def encodes(row: ServerCase) -> Test.Case
  Test.test("encodes #{row.name}") do Test.eq(Protocol.encode_server(row.packet), row.bytes) end
end

def main() -> Void
  Test.run(server_cases().map(&encodes))
end
