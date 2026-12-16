## A store in memory, so that the tests that need no file need no SQLite. A place is reopened by `open` as a file is.

import World from "../../src/world/world"

type Place = ATS[Int, World.Level]

def new_place() -> Place = ATS.new()

def open(place: Place) -> World.Store
  World.Store(
    load: -> { loaded(place) },
    create: ->(level) { kept(place, level) },
    save: ->(rows) { replaced(place, rows) },
    close: -> { nil },
  )
end

## The store of the same place, which fails to save while `broken` holds a value.
def breaking(inner: World.Store, broken: ATS[Int, Bool]) -> World.Store
  inner.with(save: ->(rows) { refused(inner, broken, rows) })
end

private

LEVEL_KEY = 0

def loaded(place: Place) -> Result[Optional[World.Level]]
  case place.get(LEVEL_KEY)
    ok(level) -> ok(some(level))
    error(_) -> ok(none)
  end
end

def kept(place: Place, level: World.Level) -> Result[Void]
  place.put(LEVEL_KEY, level)
  ok()
end

def replaced(place: Place, rows: Map[Int, Bytes]) -> Result[Void]
  level = try place.get(LEVEL_KEY)
  merged = level.rows
  for number in rows.keys
    merged = merged.put(number, rows.get(number).unwrap!)
  end

  place.put(LEVEL_KEY, level.with(rows: merged))
  ok()
end

def refused(inner: World.Store, broken: ATS[Int, Bool], rows: Map[Int, Bytes]) -> Result[Void]
  return error("the disk is full") if broken.has_key?(0)

  inner.save.call(rows)
end
