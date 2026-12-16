## The integers of the wire (big-endian shorts and bytes) as Int; a value that does not fit its width halts.

import Binary from "std/binary"

def short_bytes(value: Int) -> Bytes = Binary.write_i16_be(value.to_int16!)

def ubyte_bytes(value: Int) -> Bytes = Binary.write_u8(value.to_uint8!)

def sbyte_bytes(value: Int) -> Bytes = Binary.write_i8(value.to_int8!)

def read_short(data: Bytes, offset: Int) -> Int
  value = data[offset] * 256 + data[offset + 1]
  if value < SHORT_SIGN
    value
  else
    value - SHORT_RANGE
  end
end

def read_ubyte(data: Bytes, offset: Int) -> Int = data[offset]

private

SHORT_SIGN = 32_768

SHORT_RANGE = 65_536
