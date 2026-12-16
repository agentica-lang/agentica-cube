import Protocol from "../../../src/protocol/protocol"

def test_a_block_centre_is_the_block_times_32_plus_half_a_block() -> Result[Void]
  try Test.eq(Protocol.centre(0), 16)
  Test.eq(Protocol.centre(128), 4_112)
end

def test_the_eye_stands_51_units_above_the_floor_of_its_block() -> Result[Void]
  try Test.eq(Protocol.eye(0), 51)
  Test.eq(Protocol.eye(32), 1_075)
end
