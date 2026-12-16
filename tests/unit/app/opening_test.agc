import App from "../../../src/app/app"
import World from "../../../src/world/world"
import Memory from "../../support/memory_store"

def test_a_store_without_a_world_gets_the_flat_level_of_the_options_and_keeps_it() -> Result[Void]
  place = Memory.new_place()
  level = try App.level(Memory.open(place), 4, 10, 6)
  try Test.eq(level, World.generate(4, 10, 6))
  Test.eq(Memory.open(place).load.call(), ok(some(level)))
end

def test_a_saved_world_wins_over_the_size_of_the_options() -> Result[Void]
  place = Memory.new_place()
  saved = World.generate(2, 4, 3).with(rows: World.generate(2, 4, 3).rows.put(0, "ab".bytes))
  try Memory.open(place).create.call(saved)
  try Test.eq(App.level(Memory.open(place), 4, 10, 6), ok(saved))
  Test.eq(Memory.open(place).load.call(), ok(some(saved)))
end

def test_a_store_that_cannot_load_fails_the_start_and_is_not_written() -> Result[Void]
  created: Channel[Bool] = Channel.new(1)
  store = World.Store(
    load: -> { error("not a world") },
    create: ->(_level) { created.send(true, 0) },
    save: ->(_rows) { ok() },
    close: -> { nil },
  )

  try Test.eq(App.level(store, 4, 10, 6).message, "not a world")
  Test.eq(created.recv(0).ok?, false)
end
