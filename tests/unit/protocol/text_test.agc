import Text from "../../../src/protocol/text"
import {hex, padded, repeat_hex} from "../../support/hex"

def test_pack_pads_with_spaces() -> Result[Void] = Test.eq(Text.pack_text("Steve"), padded("53 74 65 76 65", 64))

def test_pack_empty_is_all_spaces() -> Result[Void] = Test.eq(Text.pack_text(""), repeat_hex("20", 64))

def test_pack_accepts_64_characters() -> Result[Void] = Test.eq(Text.pack_text("a" * 64), repeat_hex("61", 64))

def test_unpack_strips_the_padding() -> Result[Void]
  Test.eq(Text.unpack_text(padded("53 74 65 76 65", 64)), ok("Steve"))
end

def test_unpack_all_spaces_is_empty() -> Result[Void] = Test.eq(Text.unpack_text(repeat_hex("20", 64)), ok(""))

def test_unpack_keeps_inner_and_leading_spaces() -> Result[Void]
  Test.eq(Text.unpack_text(padded("20 61 20 20 62", 64)), ok(" a  b"))
end

def test_unpack_full_field() -> Result[Void] = Test.eq(Text.unpack_text(repeat_hex("7a", 64)), ok("z" * 64))

def test_unpack_refuses_non_printable_bytes() -> Result[Void]
  try Test.error?(Text.unpack_text(padded("61 80", 64)))
  try Test.error?(Text.unpack_text(padded("61 7f", 64)))
  try Test.error?(Text.unpack_text(padded("61 1f", 64)))
  Test.error?(Text.unpack_text(repeat_hex("00", 64)))
end

def test_unpack_accepts_the_printable_limits() -> Result[Void]
  Test.eq(Text.unpack_text(padded("7e 20 7e", 64)), ok("~ ~"))
end

def test_pack_halts_over_64_bytes() -> Result[Void]
  task = Task.spawn do ok(Text.pack_text("a" * 65).length) end
  Test.error?(Task.await(task))
end
