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

## The same store, whose save halts.
def crashing(inner: World.Store) -> World.Store = inner.with(save: ->(rows) { halted(rows) })

## The same store, whose load fails.
def unreadable(inner: World.Store) -> World.Store = inner.with(load: -> { error("not a world") })

## The same store, which counts its closes in `closes` under the key 0.
def counting(inner: World.Store, closes: ATS[Int, Int]) -> World.Store
  inner.with(close: -> { counted(inner, closes) })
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
  return error("the place has a world already") if place.has_key?(LEVEL_KEY)

  place.put(LEVEL_KEY, level)
  ok()
end

def replaced(place: Place, rows: Map[Int, Bytes]) -> Result[Void]
  level = try place.get(LEVEL_KEY)
  for number in rows.keys
    return error("the world has no row #{number}") if not level.rows.has_key?(number)
  end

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

def counted(inner: World.Store, closes: ATS[Int, Int]) -> Void
  _ = closes.add(0, 1)
  inner.close.call()
end

def halted(rows: Map[Int, Bytes]) -> Result[Void]
  _ = rows.get(-1).unwrap!
  ok()
end
