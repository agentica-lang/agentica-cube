## The integers of the wire (big-endian shorts and bytes) as Int; a value that does not fit its width halts.

## The values of a byte.
BYTE_RANGE = 256

def short_bytes(value: Int) -> Bytes
  unsigned = unsigned_short(value)
  Bytes.from_list([unsigned / BYTE_RANGE, unsigned % BYTE_RANGE]).unwrap!
end

def ubyte_bytes(value: Int) -> Bytes = Bytes.from_list([value]).unwrap!

def sbyte_bytes(value: Int) -> Bytes = Bytes.from_list([(value.to_int8!.to_i + BYTE_RANGE) % BYTE_RANGE]).unwrap!

## The short as the wire holds it, two's complement in 0 to 65535: its high byte is `/ 256`, its low one `% 256`.
def unsigned_short(value: Int) -> Int = (value.to_int16!.to_i + SHORT_RANGE) % SHORT_RANGE

def read_short(data: Bytes, offset: Int) -> Int
  value = data[offset] * BYTE_RANGE + data[offset + 1]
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
