import Stream from "../../../bench/stream"
import {hex} from "../../support/hex"

def test_the_bytes_are_cut_into_packets_by_the_size_of_each_id() -> Result[Void]
  cut = try Stream.cut(hex("01 0c 05 08 03 00 0a 00 00 00 00 00 00"))
  try Test.eq(cut.frames, [hex("01"), hex("0c 05"), hex("08 03 00 0a 00 00 00 00 00 00")])
  Test.eq(cut.rest, hex(""))
end

def test_an_incomplete_packet_waits_for_the_next_bytes() -> Result[Void]
  first = try Stream.cut(hex("01 08 03 00 0a"))
  try Test.eq(first.frames, [hex("01")])
  try Test.eq(first.rest, hex("08 03 00 0a"))
  second = try Stream.cut(first.rest + hex("00 00 00 00 00 00 0c"))
  try Test.eq(second.frames, [hex("08 03 00 0a 00 00 00 00 00 00")])
  Test.eq(second.rest, hex("0c"))
end

def test_an_id_that_the_server_does_not_send_is_an_error() -> Result[Void] = Test.error?(Stream.cut(hex("01 63")))
