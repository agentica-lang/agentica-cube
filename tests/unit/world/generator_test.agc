import Classic from "../../../src/world/classic"
import Flat from "../../../src/world/flat"
import World from "../../../src/world/world"

def test_flat_makes_the_flat_level() -> Result[Void]
  Test.eq(World.generate(World.Generator.Flat, 5, 10, 7), Flat.generate(5, 10, 7))
end

def test_classic_makes_the_classic_level_of_its_seed() -> Result[Void]
  try Test.eq(World.generate(World.Generator.Classic(8), 16, 32, 16), Classic.generate(8, 16, 32, 16))
  Test.assert(World.generate(World.Generator.Classic(8), 16, 32, 16) != Flat.generate(16, 32, 16), "classic is flat")
end
