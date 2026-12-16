import World from "../../../src/world/world"
import Memory from "../../support/memory_store"
import Contract from "../../support/store_contract"

def fresh() -> Fn[Result[World.Store]]
  place = Memory.new_place()
  -> { ok(Memory.open(place)) }
end

def test_nothing_saved_loads_none() -> Result[Void] = Contract.a_place_with_nothing_saved_loads_none(fresh())

def test_a_level_created_loads_the_same() -> Result[Void]
  Contract.a_level_created_loads_the_same_with_its_rows_in_order(fresh())
end

def test_only_the_rows_saved_change() -> Result[Void] = Contract.only_the_rows_saved_change(fresh())

def test_what_load_gives_can_be_saved_back() -> Result[Void]
  Contract.what_load_gives_can_be_saved_and_loads_the_same(fresh())
end

def test_what_was_saved_is_there_after_opening_again() -> Result[Void]
  Contract.what_was_saved_is_there_after_closing_and_opening_again(fresh())
end

def test_the_smallest_level_is_kept() -> Result[Void] = Contract.the_smallest_level_is_kept(fresh())

def test_the_default_level_is_kept() -> Result[Void] = Contract.the_default_level_of_four_mebibytes_is_kept(fresh())

def test_a_classic_level_is_kept() -> Result[Void] = Contract.a_classic_level_is_kept(fresh())

def test_a_world_cannot_be_created_over_another() -> Result[Void]
  Contract.a_world_cannot_be_created_over_another_and_the_first_stays(fresh())
end

def test_a_save_with_an_unknown_row_saves_nothing() -> Result[Void]
  Contract.a_save_with_a_row_the_level_lacks_saves_none_of_its_rows(fresh())
end
