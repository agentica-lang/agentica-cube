## What every store does, as functions over a store that gives the same place each time it is opened: the stores of
## the tests call them, and so will a store of another engine.

import World from "../../src/world/world"
import {hex} from "hex"

def small() -> World.Level = World.generate(World.Generator.Flat, 4, 10, 6)

def a_place_with_nothing_saved_loads_none(open: Fn[Result[World.Store]]) -> Result[Void]
  store = try open.call()
  try Test.eq(store.load.call(), ok(none))
  store.close.call()
  ok()
end

def a_level_created_loads_the_same_with_its_rows_in_order(open: Fn[Result[World.Store]]) -> Result[Void]
  store = try open.call()
  try store.create.call(small())
  loaded = try store.load.call()
  store.close.call()
  try Test.eq(loaded, some(small()))
  Test.eq(World.blocks(loaded.unwrap!), World.blocks(small()))
end

def only_the_rows_saved_change(open: Fn[Result[World.Store]]) -> Result[Void]
  store = try open.call()
  try store.create.call(small())
  try store.save.call({3: hex("07 07 07 07"), 59: hex("01 02 03 04")})
  loaded = try store.load.call()
  store.close.call()
  expected = small().rows.put(3, hex("07 07 07 07")).put(59, hex("01 02 03 04"))
  Test.eq(loaded.unwrap!.rows, expected)
end

def what_load_gives_can_be_saved_and_loads_the_same(open: Fn[Result[World.Store]]) -> Result[Void]
  store = try open.call()
  try store.create.call(small())
  try store.save.call({0: hex("09 09 09 09")})
  first = (try store.load.call()).unwrap!
  try store.save.call(first.rows)
  second = try store.load.call()
  store.close.call()
  Test.eq(second, some(first))
end

def what_was_saved_is_there_after_closing_and_opening_again(open: Fn[Result[World.Store]]) -> Result[Void]
  first = try open.call()
  try first.create.call(small())
  try first.save.call({5: hex("04 04 04 04")})
  first.close.call()
  second = try open.call()
  loaded = try second.load.call()
  second.close.call()
  Test.eq(loaded.unwrap!.rows.get(5), some(hex("04 04 04 04")))
end

def the_smallest_level_is_kept(open: Fn[Result[World.Store]]) -> Result[Void]
  store = try open.call()
  smallest = World.generate(World.Generator.Flat, 1, 2, 1)
  try store.create.call(smallest)
  try Test.eq(store.load.call(), ok(some(smallest)))
  try store.save.call({1: hex("05")})
  try Test.eq((try store.load.call()).unwrap!.rows, {0: hex("02"), 1: hex("05")})
  store.close.call()
  ok()
end

def the_default_level_of_four_mebibytes_is_kept(open: Fn[Result[World.Store]]) -> Result[Void]
  store = try open.call()
  level = World.generate(World.Generator.Flat, 256, 64, 256)
  try store.create.call(level)
  loaded = try store.load.call()
  store.close.call()
  Test.eq(loaded, some(level))
end

def a_classic_level_is_kept(open: Fn[Result[World.Store]]) -> Result[Void]
  store = try open.call()
  level = World.generate(World.Generator.Classic(3), 128, 64, 128)
  try store.create.call(level)
  loaded = try store.load.call()
  store.close.call()
  Test.eq(loaded, some(level))
end

def a_world_cannot_be_created_over_another_and_the_first_stays(open: Fn[Result[World.Store]]) -> Result[Void]
  store = try open.call()
  try store.create.call(small())
  try Test.error?(store.create.call(World.generate(World.Generator.Flat, 2, 4, 3)))
  loaded = try store.load.call()
  store.close.call()
  Test.eq(loaded, some(small()))
end

def a_save_with_a_row_the_level_lacks_saves_none_of_its_rows(open: Fn[Result[World.Store]]) -> Result[Void]
  store = try open.call()
  try store.create.call(small())
  try Test.error?(store.save.call({3: hex("07 07 07 07"), 60: hex("01 02 03 04")}))
  loaded = try store.load.call()
  store.close.call()
  Test.eq(loaded, some(small()))
end
