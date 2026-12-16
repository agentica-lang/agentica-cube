import Logger from "std/logger"
import App from "../../../src/app/app"
import World from "../../../src/world/world"
import Memory from "../../support/memory_store"

def flat_level(width: Int, height: Int, length: Int) -> World.Level
  World.generate(World.Generator.Flat, width, height, length)
end

def test_a_store_without_a_world_gets_a_new_level_of_the_options_and_keeps_it() -> Result[Void]
  place = Memory.new_place()
  level = try App.level(Memory.open(place), App.Generator.Flat, 4, 10, 6)
  try Test.eq(level, flat_level(4, 10, 6))
  Test.eq(Memory.open(place).load.call(), ok(some(level)))
end

def test_a_saved_world_wins_over_the_size_of_the_options() -> Result[Void]
  place = Memory.new_place()
  flat = flat_level(2, 4, 3)
  saved = flat.with(rows: flat.rows.put(0, "ab".bytes))
  try Memory.open(place).create.call(saved)
  try Test.eq(App.level(Memory.open(place), App.Generator.Flat, 4, 10, 6), ok(saved))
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

  try Test.eq(App.level(store, App.Generator.Flat, 4, 10, 6).message, "not a world")
  Test.eq(created.recv(0).ok?, false)
end

def test_a_store_without_a_world_gets_the_classic_level_of_the_seed_and_keeps_it() -> Result[Void]
  place = Memory.new_place()
  level = try App.level(Memory.open(place), App.Generator.Classic(9), 16, 32, 16)
  try Test.eq(level, World.generate(World.Generator.Classic(9), 16, 32, 16))
  try Test.assert(level != flat_level(16, 32, 16), "the classic level is flat")
  Test.eq(Memory.open(place).load.call(), ok(some(level)))
end

def test_a_saved_world_wins_over_the_generator_and_the_seed() -> Result[Void]
  place = Memory.new_place()
  saved = flat_level(2, 4, 3)
  try Memory.open(place).create.call(saved)
  try Test.eq(App.level(Memory.open(place), App.Generator.Classic(9), 16, 32, 16), ok(saved))
  Test.eq(Memory.open(place).load.call(), ok(some(saved)))
end

# The lines that the log gets while the body runs.
def logged(body: Fn[Result[World.Level]]) -> Result[List[String]]
  events: Channel[String] = Channel.new()
  try Logger.attach("opening-test", Logger.Level.Info) do |event| _ = events.send(Logger.format_text(event), 0) end
  result = body.call()
  _ = Logger.detach("opening-test")
  try result
  lines: List[String] = []
  reading = true
  while reading
    case events.recv(0)
      ok(line) -> lines = lines.push(line)
      error(_) -> reading = false
    end
  end

  ok(lines)
end

def said?(lines: List[String], parts: List[String]) -> Bool
  lines.any? { |line| parts.all? { |part| line.include?(part) } }
end

def test_the_log_says_the_generator_and_the_seed_of_a_new_world() -> Result[Void]
  lines = try logged(-> { App.level(Memory.open(Memory.new_place()), App.Generator.Classic(-123_456), 4, 10, 6) })

  try Test.assert(said?(lines, ["world created", "generator=classic", "seed=-123456"]), "no line of the classic world")
  other = try logged(-> { App.level(Memory.open(Memory.new_place()), App.Generator.Flat, 4, 11, 6) })
  try Test.assert(said?(other, ["world created", "generator=flat", "size=4x11x6"]), "no line of the flat world")
  Test.assert(not said?(other, ["seed="]), "a flat world has no seed")
end

def test_the_log_says_when_a_saved_world_wins_over_the_generator_and_the_seed() -> Result[Void]
  place = Memory.new_place()
  try Memory.open(place).create.call(flat_level(2, 4, 3))
  classic = try logged(-> { App.level(Memory.open(place), App.Generator.Classic(5), 2, 4, 3) })
  try Test.assert(said?(classic, ["the saved world wins over --generator and --seed"]), "no line")
  flat = try logged(-> { App.level(Memory.open(place), App.Generator.Flat, 2, 4, 3) })
  Test.assert(not said?(flat, ["wins over --generator"]), "a flat start says it")
end
