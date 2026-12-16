import Net from "../../src/net/net"
import World from "../../src/world/world"
import {connect, identify_as, read_join, send, start} from "../support/client"
import {level_stream} from "../support/wire"

def test_a_client_joins_a_classic_world_of_the_seed_of_the_options() -> Result[Void]
  server = start(["--generator", "classic", "--seed", "7", "--width", "16", "--height", "32", "--length", "16"])
  client = connect(server)
  try send(client, identify_as("Steve"))
  stream = try level_stream(try read_join(client))
  expected = World.blocks(World.generate(World.Generator.Classic(7), 16, 32, 16))
  try Test.eq(stream.drop(4), expected)
  try Test.assert(expected != World.blocks(World.generate(World.Generator.Flat, 16, 32, 16)), "the level is flat")
  Net.stop(server)
end
