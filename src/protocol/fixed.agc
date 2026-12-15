## The integers of the wire (big-endian shorts and bytes) as Int; a value that does not fit its width halts.

import Binary from "std/binary"

def short_bytes(value: Int) -> Bytes = Binary.write_i16_be(value.to_int16!)

def ubyte_bytes(value: Int) -> Bytes = Binary.write_u8(value.to_uint8!)

def sbyte_bytes(value: Int) -> Bytes = Binary.write_i8(value.to_int8!)

def read_short(data: Bytes, offset: Int) -> Int = Binary.read_i16_be(data, offset).unwrap!.to_i

def read_ubyte(data: Bytes, offset: Int) -> Int = Binary.read_u8(data, offset).unwrap!.to_i

def read_sbyte(data: Bytes, offset: Int) -> Int = Binary.read_i8(data, offset).unwrap!.to_i
