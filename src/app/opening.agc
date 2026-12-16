## The level a server starts with.

import Logger from "std/logger"
import Join from "join"
import World from "../world/world"

## The saved level, whatever its size; or the flat level of this size, which is saved at once when nothing was.
def level(store: World.Store, width: Int, height: Int, length: Int) -> Result[World.Level]
  saved = try store.load.call()
  case saved
    some(kept) ->
      Logger.info("world loaded", {"size": size(kept)})
      if differs?(kept, width, height, length)
        Logger.warning("the saved size wins over the options", {"options": "#{width}x#{height}x#{length}"})
      end

      ok(kept)
    none ->
      made = Join.flat_level(width, height, length)
      try store.create.call(made)
      Logger.info("world created", {"size": size(made)})
      ok(made)
  end
end

private

def size(level: World.Level) -> String = "#{level.width}x#{level.height}x#{level.length}"

def differs?(level: World.Level, width: Int, height: Int, length: Int) -> Bool
  level.width != width or level.height != height or level.length != length
end
