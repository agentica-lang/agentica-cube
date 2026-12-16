## The ways to make the level of a new world.

import Classic from "classic"
import Flat from "flat"
import {Level} from "level"

## Flat is the same everywhere; Classic has terrain, and its seed is an integer of 32 bits.
enum Generator
  Flat
  Classic(Int)
end

## A new level of this size, which is one that a level may have.
def generate(generator: Generator, width: Int, height: Int, length: Int) -> Level
  case generator
    Generator.Flat -> Flat.generate(width, height, length)
    Generator.Classic(seed) -> Classic.generate(seed, width, height, length)
  end
end
