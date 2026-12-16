import Wire from "../../support/wire"
import Protocol from "../../../src/protocol/protocol"
import {hex, padded, repeat_hex} from "../../support/hex"
import {client_cases, ClientCase} from "../../support/vectors"

def decodes(row: ClientCase) -> Test.Case
  Test.test("decodes #{row.name}") do Test.eq(Wire.decode_client(row.bytes), ok(row.packet)) end
end

def refuses(name: String, frame: Bytes) -> Test.Case
  Test.test("refuses #{name}") do Test.error?(Wire.decode_client(frame)) end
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
          Wire.decode_client(ignored_key),
          ok(Wire.ClientPacket.Identify(Protocol.Identification(version: 7, name: "a"))),
        )
      end,
      refuses("a name with a byte above 0x7e", identify_with(padded("61 80", 64), valid_key)),
      refuses("a name padded with zeros", identify_with(repeat_hex("00", 64), valid_key)),
      Test.test("the text of a message with bytes that are not printable ASCII has a ? for each") do
        Test.eq(Protocol.decode_chat(hex("0d 00") + padded("61 1f 62 0a c3 a9 7f 00", 64)), "a?b?????")
      end,
      Test.test("the text of a message is trimmed on the right, and the unused byte ignored") do
        Test.eq(Protocol.decode_chat(hex("0d 07") + padded("20 61 20 20", 64)), " a")
      end,
    ],
  )
end
