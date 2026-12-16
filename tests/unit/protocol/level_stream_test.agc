import Protocol from "../../../src/protocol/protocol"
import LevelStream from "../../../src/protocol/level_stream"
import {level_stream} from "../../support/wire"
import {hex} from "../../support/hex"

def sizes(chunks: List[Protocol.LevelChunk]) -> List[Int] = chunks.map { |chunk| chunk.data.length }

def percents(chunks: List[Protocol.LevelChunk]) -> List[Int] = chunks.map { |chunk| chunk.percent }

def test_data_of_exactly_one_chunk_is_one_chunk() -> Result[Void]
  chunks = LevelStream.cut(hex("ab" * 1_024))
  try Test.eq(sizes(chunks), [1_024])
  Test.eq(percents(chunks), [100])
end

def test_one_byte_over_makes_a_second_chunk() -> Result[Void]
  chunks = LevelStream.cut(hex("ab" * 1_025))
  try Test.eq(sizes(chunks), [1_024, 1])
  Test.eq(percents(chunks), [50, 100])
end

def test_the_chunks_hold_the_data_in_order_and_the_percent_ends_at_100() -> Result[Void]
  data = Bytes.concat((0...3_000).map { |n| Bytes.from_list([n % 251]).unwrap! })
  chunks = LevelStream.cut(data)
  try Test.eq(sizes(chunks), [1_024, 1_024, 952])
  try Test.eq(percents(chunks), [33, 66, 100])
  Test.eq(Bytes.concat(chunks.map { |chunk| chunk.data }), data)
end

def test_the_blocks_come_back_after_a_four_byte_count() -> Result[Void]
  blocks = hex("01 02 03 04" * 300)
  chunks = try LevelStream.level_chunks(blocks)
  frames = chunks.map { |chunk| Protocol.encode_server(Protocol.ServerPacket.Chunk(chunk)) }
  try Test.assert(frames.all? { |frame| frame.length == 1_028 }, "every chunk packet is 1028 bytes")
  stream = try level_stream(frames)
  try Test.eq(stream.take(4), hex("00 00 04 b0"))
  Test.eq(stream.drop(4), blocks)
end

def test_a_level_of_over_one_mebibyte_goes_through() -> Result[Void]
  blocks = (String.from_code(2) * 2_000_000).bytes
  chunks = try LevelStream.level_chunks(blocks)
  try Test.assert(percents(chunks) == percents(chunks).sort(), "the percent never decreases")
  try Test.eq(chunks[chunks.length - 1].percent, 100)
  stream = try level_stream(chunks.map { |chunk| Protocol.encode_server(Protocol.ServerPacket.Chunk(chunk)) })
  Test.eq(stream.length, 4 + blocks.length)
end
