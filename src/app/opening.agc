## The level a server starts with.

import Logger from "std/logger"
import World from "../world/world"

## The saved level, whatever its size and how it was made; or a new level of the generator and of this size, which is
## saved at once when nothing was.
def level(store: World.Store, generator: World.Generator, width: Int, height: Int, length: Int) -> Result[World.Level]
  saved = try store.load.call()
  case saved
    some(kept) ->
      Logger.info("world loaded", {"size": size(kept)})
      if differs?(kept, width, height, length)
        Logger.info("the saved size wins over the options", {"options": "#{width}x#{height}x#{length}"})
      end

      if classic?(generator)
        Logger.info("the saved world wins over --generator and --seed")
      end

      ok(kept)
    none ->
      made = World.generate(generator, width, height, length)
      try store.create.call(made)
      Logger.info("world created", created(generator, made))
      ok(made)
  end
end

private

def classic?(generator: World.Generator) -> Bool
  case generator
    World.Generator.Flat -> false
    World.Generator.Classic(_) -> true
  end
end

def created(generator: World.Generator, level: World.Level) -> Map[String, String]
  case generator
    World.Generator.Flat -> {"size": size(level), "generator": "flat"}
    World.Generator.Classic(seed) -> {"size": size(level), "generator": "classic", "seed": "#{seed}"}
  end
end

def size(level: World.Level) -> String = "#{level.width}x#{level.height}x#{level.length}"

def differs?(level: World.Level, width: Int, height: Int, length: Int) -> Bool
  level.width != width or level.height != height or level.length != length
end
