import Binary from "std/binary"
import Numbers from "../../../src/protocol/numbers"
import {hex} from "../../support/hex"

def test_short_bytes_are_big_endian_signed() -> Result[Void]
  try Test.eq(Numbers.short_bytes(0), hex("00 00"))
  try Test.eq(Numbers.short_bytes(1), hex("00 01"))
  try Test.eq(Numbers.short_bytes(256), hex("01 00"))
  try Test.eq(Numbers.short_bytes(-1), hex("ff ff"))
  try Test.eq(Numbers.short_bytes(32_767), hex("7f ff"))
  Test.eq(Numbers.short_bytes(-32_768), hex("80 00"))
end

def test_byte_writers_at_the_limits() -> Result[Void]
  try Test.eq(Numbers.ubyte_bytes(0), hex("00"))
  try Test.eq(Numbers.ubyte_bytes(255), hex("ff"))
  try Test.eq(Numbers.sbyte_bytes(-128), hex("80"))
  Test.eq(Numbers.sbyte_bytes(127), hex("7f"))
end

def test_readers() -> Result[Void]
  data = hex("ff ff 80 00")
  try Test.eq(Numbers.read_short(data, 0), -1)
  try Test.eq(Numbers.read_short(data, 2), -32_768)
  try Test.eq(Numbers.read_ubyte(data, 0), 255)
  Test.eq(Numbers.read_ubyte(data, 2), 128)
end

def test_a_short_and_a_byte_read_back_as_written_at_the_edges() -> Result[Void]
  shorts = [-32_768, -32_767, -256, -1, 0, 1, 255, 256, 32_766, 32_767]
  try Test.eq(shorts.map { |value| Numbers.read_short(Numbers.short_bytes(value), 0) }, shorts)
  bytes = [0, 1, 127, 128, 255]
  Test.eq(bytes.map { |value| Numbers.read_ubyte(Numbers.ubyte_bytes(value), 0) }, bytes)
end

def test_the_writers_give_the_bytes_of_std_binary_at_the_edges() -> Result[Void]
  shorts = [-32_768, -32_767, -256, -255, -1, 0, 1, 127, 128, 255, 256, 32_766, 32_767]
  try Test.eq(
    shorts.map { |value| Numbers.short_bytes(value) },
    shorts.map { |value| Binary.write_i16_be(value.to_int16!) },
  )

  ubytes = [0, 1, 127, 128, 255]
  try Test.eq(
    ubytes.map { |value| Numbers.ubyte_bytes(value) },
    ubytes.map { |value| Binary.write_u8(value.to_uint8!) },
  )

  sbytes = [-128, -1, 0, 1, 127]
  Test.eq(sbytes.map { |value| Numbers.sbyte_bytes(value) }, sbytes.map { |value| Binary.write_i8(value.to_int8!) })
end

def test_a_writer_halts_on_a_value_that_does_not_fit() -> Result[Void]
  tasks = [
    Task.spawn do ok(Numbers.short_bytes(32_768)) end,
    Task.spawn do ok(Numbers.short_bytes(-32_769)) end,
    Task.spawn do ok(Numbers.ubyte_bytes(256)) end,
    Task.spawn do ok(Numbers.ubyte_bytes(-1)) end,
    Task.spawn do ok(Numbers.sbyte_bytes(128)) end,
  ]

  Test.eq(tasks.map { |task| Task.await(task).ok? }, [false, false, false, false, false])
end
