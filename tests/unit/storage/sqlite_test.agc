import Db from "pkg/db/db"
import Sqlite from "pkg/db/sqlite"
import Storage from "../../../src/storage/storage"
import World from "../../../src/world/world"
import {within} from "../../support/folder"
import {hex} from "../../support/hex"
import Contract from "../../support/store_contract"

def over_a_file(name: String, body: Fn[Fn[Result[World.Store]], Result[Void]]) -> Result[Void]
  within(name) do |folder| body.call(-> { Storage.open("#{folder}/world.db") }) end
end

def test_nothing_saved_loads_none() -> Result[Void]
  over_a_file("sqlite-none") do |open| Contract.a_place_with_nothing_saved_loads_none(open) end
end

def test_a_level_created_loads_the_same() -> Result[Void]
  over_a_file("sqlite-create") do |open| Contract.a_level_created_loads_the_same_with_its_rows_in_order(open) end
end

def test_only_the_rows_saved_change() -> Result[Void]
  over_a_file("sqlite-save") do |open| Contract.only_the_rows_saved_change(open) end
end

def test_what_load_gives_can_be_saved_back() -> Result[Void]
  over_a_file("sqlite-roundtrip") do |open| Contract.what_load_gives_can_be_saved_and_loads_the_same(open) end
end

def test_what_was_saved_is_there_after_opening_again() -> Result[Void]
  over_a_file("sqlite-reopen") do |open| Contract.what_was_saved_is_there_after_closing_and_opening_again(open) end
end

def test_the_smallest_level_is_kept() -> Result[Void]
  over_a_file("sqlite-small") do |open| Contract.the_smallest_level_is_kept(open) end
end

def test_the_default_level_is_kept() -> Result[Void]
  over_a_file("sqlite-default") do |open| Contract.the_default_level_of_four_mebibytes_is_kept(open) end
end

def test_a_classic_level_is_kept() -> Result[Void]
  over_a_file("sqlite-classic") do |open| Contract.a_classic_level_is_kept(open) end
end

# What the store says of a file that is not a world; the file is the same afterwards.
def refused(path: String) -> Result[String]
  before = try File.sha256(path)
  failure = loading(path)
  try Test.eq(File.sha256(path), ok(before))
  ok(failure)
end

def loading(path: String) -> String
  case Storage.open(path)
    error(e) -> e.message
    ok(store) ->
      loaded = store.load.call()
      store.close.call()
      case loaded
        error(e) -> e.message
        ok(_) -> "loaded"
      end
  end
end

def raw(path: String, statements: List[String]) -> Result[Void]
  conn = try Db.open("sqlite:#{path}?journal_mode=delete", [Sqlite.driver()])
  for sql in statements
    _ = try Db.execute(conn, sql, [])
  end

  Db.close(conn)
  ok()
end

def test_a_file_that_is_not_a_database_is_refused_and_left_alone() -> Result[Void]
  within("sqlite-random") do |folder|
    path = "#{folder}/world.db"
    try File.write_text(path, "not a sqlite file, but text that is long enough to be taken for a header " * 4)
    message = try refused(path)
    Test.assert(message.include?("not a SQLite file"), message)
  end
end

def test_a_database_of_another_application_is_refused_and_left_alone() -> Result[Void]
  within("sqlite-foreign") do |folder|
    path = "#{folder}/world.db"
    try raw(path, ["CREATE TABLE notes (id INTEGER PRIMARY KEY, text TEXT)", "INSERT INTO notes (text) VALUES ('a')"])
    message = try refused(path)
    Test.assert(message.include?("not a world of this server"), message)
  end
end

def test_a_world_of_another_schema_version_is_refused_and_left_alone() -> Result[Void]
  within("sqlite-version") do |folder|
    path = "#{folder}/world.db"
    store = try Storage.open(path)
    try store.create.call(World.generate(World.Generator.Flat, 4, 10, 6))
    store.close.call()
    try raw(path, ["PRAGMA user_version = 2"])
    message = try refused(path)
    Test.assert(message.include?("schema version 2"), message)
  end
end

def test_a_world_with_a_missing_or_short_row_is_refused_and_left_alone() -> Result[Void]
  within("sqlite-rows") do |folder|
    path = "#{folder}/world.db"
    store = try Storage.open(path)
    try store.create.call(World.generate(World.Generator.Flat, 4, 10, 6))
    store.close.call()
    try raw(path, ["DELETE FROM level_rows WHERE number = 7"])
    missing = try refused(path)
    try Test.assert(missing.include?("rows of 4x10x6"), missing)
    try raw(path, ["INSERT INTO level_rows (number, blocks) VALUES (7, x'0102')"])
    short = try refused(path)
    Test.assert(short.include?("row 7 of 4x10x6 has 2 blocks, not 4"), short)
  end
end

def test_a_folder_is_not_a_world() -> Result[Void]
  within("sqlite-folder") do |folder|
    try Test.assert(not Storage.open(folder).ok?, "a folder cannot be opened as a world")
    ok()
  end
end

def test_an_empty_file_is_a_world_not_made_yet() -> Result[Void]
  within("sqlite-empty") do |folder|
    path = "#{folder}/world.db"
    try File.write_text(path, "")
    store = try Storage.open(path)
    try Test.eq(store.load.call(), ok(none))
    store.close.call()
    ok()
  end
end

def test_a_world_cannot_be_created_over_another() -> Result[Void]
  over_a_file("sqlite-twice") do |open| Contract.a_world_cannot_be_created_over_another_and_the_first_stays(open) end
end

def test_a_save_with_an_unknown_row_saves_nothing() -> Result[Void]
  over_a_file("sqlite-unknown") do |open| Contract.a_save_with_a_row_the_level_lacks_saves_none_of_its_rows(open) end
end

def test_a_second_store_on_the_file_does_not_open_and_the_first_goes_on() -> Result[Void]
  within("sqlite-two") do |folder|
    path = "#{folder}/world.db"
    first = try Storage.open(path)
    try first.create.call(World.generate(World.Generator.Flat, 4, 10, 6))
    second = Storage.open(path)
    try Test.assert(not second.ok?, "the file is taken")
    try Test.assert(second.message.include?("is another server using it?"), second.message)
    try first.save.call({0: hex("09 09 09 09")})
    first.close.call()
    reopened = try Storage.open(path)
    loaded = try reopened.load.call()
    reopened.close.call()
    Test.eq(loaded.unwrap!.rows.get(0), some(hex("09 09 09 09")))
  end
end

def test_the_database_of_another_application_with_our_version_is_refused_and_left_alone() -> Result[Void]
  within("sqlite-wal") do |folder|
    path = "#{folder}/world.db"
    conn = try Db.open("sqlite:#{path}", [Sqlite.driver()])
    _ = try Db.query(conn, "PRAGMA user_version = 1", [])
    _ = try Db.execute(conn, "CREATE TABLE notes (id INTEGER PRIMARY KEY)", [])
    Db.close(conn)
    message = try refused(path)
    Test.assert(message.include?("not a world of this server"), message)
  end
end

# A transaction that creates a world, copied while it is open and spilling pages to the file: what a kill leaves.
def test_a_world_that_a_crash_left_with_a_hot_journal_is_rolled_back_and_opens() -> Result[Void]
  within("sqlite-hot") do |folder|
    live = "#{folder}/live.db"
    copy = "#{folder}/copy.db"
    conn = try Db.open("sqlite:#{live}?journal_mode=delete", [Sqlite.driver()])
    _ = try Db.query(conn, "PRAGMA cache_size = 10", [])
    try Db.execute(conn, "BEGIN", [])
    try Db.execute(conn, "CREATE TABLE level_rows (number INTEGER PRIMARY KEY, blocks BLOB NOT NULL)", [])
    for number in 0...600
      _ = try Db.execute(
        conn,
        "INSERT INTO level_rows (number, blocks) VALUES (?, ?)",
        [Db.Value.Int(number), Db.Value.Blob(hex("01" * 512))],
      )
    end

    try File.copy(live, copy)
    try File.copy("#{live}-journal", "#{copy}-journal")
    _ = try Db.execute(conn, "ROLLBACK", [])
    Db.close(conn)
    store = try Storage.open(copy)
    loaded = try store.load.call()
    store.close.call()
    Test.eq(loaded, none)
  end
end

def test_a_file_of_another_program_with_a_journal_beside_it_is_refused_and_the_lock_is_let_go() -> Result[Void]
  within("sqlite-journal") do |folder|
    path = "#{folder}/world.db"
    try raw(path, ["CREATE TABLE notes (id INTEGER PRIMARY KEY)"])
    try File.write_text("#{path}-journal", "")
    before = try File.sha256(path)
    first = Storage.open(path).message
    try Test.assert(first.include?("not a world of this server"), first)
    try Test.eq(File.sha256(path), ok(before))
    second = Storage.open(path).message
    Test.assert(second.include?("not a world of this server"), second)
  end
end
