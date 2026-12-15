import Fixed from "../../../src/protocol/fixed"
import {hex} from "../../support/hex"

def test_short_bytes_are_big_endian_signed() -> Result[Void]
  try Test.eq(Fixed.short_bytes(0), hex("00 00"))
  try Test.eq(Fixed.short_bytes(1), hex("00 01"))
  try Test.eq(Fixed.short_bytes(256), hex("01 00"))
  try Test.eq(Fixed.short_bytes(-1), hex("ff ff"))
  try Test.eq(Fixed.short_bytes(32_767), hex("7f ff"))
  Test.eq(Fixed.short_bytes(-32_768), hex("80 00"))
end

def test_byte_writers_at_the_limits() -> Result[Void]
  try Test.eq(Fixed.ubyte_bytes(0), hex("00"))
  try Test.eq(Fixed.ubyte_bytes(255), hex("ff"))
  try Test.eq(Fixed.sbyte_bytes(-128), hex("80"))
  Test.eq(Fixed.sbyte_bytes(127), hex("7f"))
end

def test_readers() -> Result[Void]
  data = hex("ff ff 80 00 7f")
  try Test.eq(Fixed.read_short(data, 0), -1)
  try Test.eq(Fixed.read_short(data, 2), -32_768)
  try Test.eq(Fixed.read_ubyte(data, 0), 255)
  try Test.eq(Fixed.read_sbyte(data, 0), -1)
  try Test.eq(Fixed.read_sbyte(data, 4), 127)
  try Test.eq(Fixed.read_ubyte(data, 2), 128)
  Test.eq(Fixed.read_sbyte(data, 2), -128)
end
