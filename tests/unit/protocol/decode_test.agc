import Protocol from "../../../src/protocol/protocol"
import {hex, padded, repeat_hex} from "../../support/hex"
import {client_cases, ClientCase} from "../../support/vectors"

def decodes(row: ClientCase) -> Test.Case
  Test.test("decodes #{row.name}") do Test.eq(Protocol.decode_client(row.bytes), ok(row.packet)) end
end

def refuses(name: String, frame: Bytes) -> Test.Case
  Test.test("refuses #{name}") do Test.error?(Protocol.decode_client(frame)) end
end

def identify_with(name: Bytes, key: Bytes) -> Bytes = hex("00 07") + name + key + hex("00")

def main() -> Void
  valid_name = padded("61", 64)
  valid_key = padded("2d", 64)
  ignored_key = identify_with(valid_name, padded("c3 a9", 64))
  Test.run(
    client_cases().map(&decodes) +
    [
      Test.test("ignores a key that is not ASCII") do
        Test.eq(
          Protocol.decode_client(ignored_key),
          ok(Protocol.ClientPacket.Identify(Protocol.Identification(version: 7, name: "a"))),
        )
      end,
      refuses("a name with a byte above 0x7e", identify_with(padded("61 80", 64), valid_key)),
      refuses("a name padded with zeros", identify_with(repeat_hex("00", 64), valid_key)),
      refuses("a message with a control byte", hex("0d ff") + padded("61 1f", 64)),
      refuses("a message with a newline", hex("0d ff") + padded("61 0a 62", 64)),
    ],
  )
end
