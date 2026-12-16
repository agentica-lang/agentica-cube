## The world in a SQLite file: the size in one row of `world`, the blocks in the rows of `level_rows`.

import Binary from "std/binary"
import Db from "pkg/db/db"
import Sqlite from "pkg/db/sqlite"
import {Row, Value} from "pkg/db/support/value"
import World from "../world/world"

## The `user_version` of the file, which a change of the tables raises.
SCHEMA_VERSION = 1

## Opens the file, which SQLite makes when it does not exist, in the rollback journal mode, so that the world is the
## one file. A file that is not a world of this schema is refused from its header, before SQLite touches it.
def open(path: String) -> Result[World.Store]
  try named(path, check_header(path))
  conn = try named(path, Db.open("sqlite:#{path}?journal_mode=delete", [Sqlite.driver()]))
  ok(
    World.Store(
      load: -> { named(path, load(conn)) },
      create: ->(level) { create(conn, level) },
      save: ->(rows) { save(conn, rows) },
      close: -> { Db.close(conn) },
    ),
  )
end

private

CREATE_WORLD = (
  "CREATE TABLE world (id INTEGER PRIMARY KEY CHECK (id = 1), width INTEGER NOT NULL, " +
  "height INTEGER NOT NULL, length INTEGER NOT NULL)"
)
CREATE_ROWS = "CREATE TABLE level_rows (number INTEGER PRIMARY KEY, blocks BLOB NOT NULL)"
INSERT_WORLD = "INSERT INTO world (id, width, height, length) VALUES (1, ?, ?, ?)"
UPSERT_ROW = (
  "INSERT INTO level_rows (number, blocks) VALUES (?, ?) " +
  "ON CONFLICT(number) DO UPDATE SET blocks = excluded.blocks"
)

HEADER_BYTES = 100
MAGIC = "SQLite format 3".bytes
USER_VERSION_AT = 60
MEMORY = ":memory:"

def named[T](path: String, result: Result[T]) -> Result[T]
  case result
    ok(value) -> ok(value)
    error(e) -> error("world file #{path}: #{e.message}")
  end
end

def check_header(path: String) -> Result[Void]
  return ok() if path == MEMORY or not File.stat(path).ok?

  size = (try File.stat(path)).size_bytes
  return ok() if size == 0

  head = try File.open(path) do |file| File.read_bytes(file, HEADER_BYTES) end
  return error("not a world: it is not a SQLite file") if not sqlite_header?(head)

  version = (try Binary.read_u32_be(head, USER_VERSION_AT)).to_i
  return error("not a world of this server (schema version #{version})") if version != SCHEMA_VERSION

  ok()
end

def sqlite_header?(head: Bytes) -> Bool = head.length == HEADER_BYTES and head.slice(0, MAGIC.length) == MAGIC

def load(conn: Db.Connection) -> Result[Optional[World.Level]]
  tables = try Db.query(conn, "SELECT count(*) AS n FROM sqlite_master", [])
  return ok(none) if try int_of(tables[0], "n") == 0

  level = try read_level(conn)
  ok(some(level))
end

def read_level(conn: Db.Connection) -> Result[World.Level]
  size = try Db.query(conn, "SELECT width, height, length FROM world", [])
  return error("the file is not a world: it has #{size.length} sizes") if size.length != 1

  width = try int_of(size[0], "width")
  height = try int_of(size[0], "height")
  length = try int_of(size[0], "length")
  stored = try Db.query(conn, "SELECT number, blocks FROM level_rows ORDER BY number", [])
  rows: Map[Int, Bytes] = {}
  for row in stored
    rows = rows.put(try int_of(row, "number"), try bytes_of(row, "blocks"))
  end

  World.restore(width, height, length, rows)
end

def int_of(row: Row, column: String) -> Result[Int]
  case row.get(column)
    some(Value.Int(n)) -> ok(n)
    _ -> error("the file is not a world: #{column} is not a number")
  end
end

def bytes_of(row: Row, column: String) -> Result[Bytes]
  case row.get(column)
    some(Value.Blob(bytes)) -> ok(bytes)
    _ -> error("the file is not a world: #{column} is not a blob")
  end
end

def create(conn: Db.Connection, level: World.Level) -> Result[Void]
  Db.transaction(conn, ->(c) { write_all(c, level) })
end

def write_all(conn: Db.Connection, level: World.Level) -> Result[Void]
  try Db.execute(conn, CREATE_WORLD, [])
  try Db.execute(conn, CREATE_ROWS, [])
  try Db.execute(conn, INSERT_WORLD, [Value.Int(level.width), Value.Int(level.height), Value.Int(level.length)])
  try write_rows(conn, level.rows)
  _ = try Db.execute(conn, "PRAGMA user_version = #{SCHEMA_VERSION}", [])
  ok()
end

def save(conn: Db.Connection, rows: Map[Int, Bytes]) -> Result[Void]
  Db.transaction(conn, ->(c) { write_rows(c, rows) })
end

def write_rows(conn: Db.Connection, rows: Map[Int, Bytes]) -> Result[Void]
  for number in rows.keys
    _ = try Db.execute(conn, UPSERT_ROW, [Value.Int(number), Value.Blob(rows.get(number).unwrap!)])
  end

  ok()
end
