import Protocol from "../../../src/protocol/protocol"
import {hex, padded, repeat_hex} from "../../support/hex"

def identification() -> Bytes = hex("00 07") + padded("53 74 65 76 65", 64) + padded("2d", 64) + hex("00")

def set_block() -> Bytes = hex("05 00 01 00 02 00 03 01 01")

def message() -> Bytes = hex("0d ff") + padded("68 69", 64)

def test_one_packet_in_one_read() -> Result[Void]
  read = try Protocol.read_frames(Protocol.new_reader(), identification())
  Test.eq(read.packets, [identification()])
end

def test_one_byte_at_a_time() -> Result[Void]
  reader = Protocol.new_reader()
  packets: List[Bytes] = []
  for byte in identification().to_a
    read = try Protocol.read_frames(reader, Bytes.from_list([byte]).unwrap!)
    packets = packets + read.packets
    reader = read.reader
  end

  Test.eq(packets, [identification()])
end

def test_several_packets_in_one_read() -> Result[Void]
  data = set_block() + message() + set_block()
  read = try Protocol.read_frames(Protocol.new_reader(), data)
  Test.eq(read.packets, [set_block(), message(), set_block()])
end

def test_a_partial_tail_waits_for_the_rest() -> Result[Void]
  data = set_block() + message()
  first = try Protocol.read_frames(Protocol.new_reader(), data.take(9 + 10))
  try Test.eq(first.packets, [set_block()])
  second = try Protocol.read_frames(first.reader, data.drop(9 + 10))
  Test.eq(second.packets, [message()])
end

def test_an_empty_read_changes_nothing() -> Result[Void]
  first = try Protocol.read_frames(Protocol.new_reader(), identification().take(5))
  second = try Protocol.read_frames(first.reader, hex(""))
  try Test.eq(second.packets, [])
  third = try Protocol.read_frames(second.reader, identification().drop(5))
  Test.eq(third.packets, [identification()])
end

def test_a_large_read_is_split_whole() -> Result[Void]
  data = Bytes.concat((0...200).map { |_| set_block() })
  read = try Protocol.read_frames(Protocol.new_reader(), data)
  Test.eq(read.packets.length, 200)
end

def test_an_unknown_id_is_refused() -> Result[Void]
  try Test.error?(Protocol.read_frames(Protocol.new_reader(), hex("01")))
  try Test.error?(Protocol.read_frames(Protocol.new_reader(), hex("ff")))
  Test.error?(Protocol.read_frames(Protocol.new_reader(), repeat_hex("07", 3)))
end

def test_an_unknown_id_after_a_valid_packet_is_refused() -> Result[Void]
  Test.error?(Protocol.read_frames(Protocol.new_reader(), set_block() + hex("42")))
end

def test_an_unknown_id_after_a_partial_packet_is_refused_once_reached() -> Result[Void]
  first = try Protocol.read_frames(Protocol.new_reader(), set_block().take(4))
  Test.error?(Protocol.read_frames(first.reader, set_block().drop(4) + hex("42")))
end
