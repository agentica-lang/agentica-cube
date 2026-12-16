## The world in a SQLite file: the size in one row of `world`, the blocks in the rows of `level_rows`.

import Binary from "std/binary"
import Db from "pkg/db/db"
import Sqlite from "pkg/db/sqlite"
import World from "../world/world"

## The `user_version` of the file, which a change of the tables raises.
SCHEMA_VERSION = 1

## Opens the file, which SQLite makes when it does not exist, in the rollback journal mode, so that the world is the
## one file, and holds its lock until `close`: a second server on the file does not start. A file that is not a world
## of this server is refused from its header, before SQLite touches it; a file with a journal that a crash left is
## checked once SQLite has rolled that back.
def open(path: String) -> Result[World.Store]
  recovering = path != MEMORY and File.stat("#{path}-journal").ok?
  if not recovering
    try named(path, check_header(path))
  end

  conn = try named(path, claim(path))
  if recovering
    try named(path, rolled_back(path, conn))
  end

  ok(
    World.Store(
      load: -> { named(path, load(conn)) },
      create: ->(level) { named(path, create(conn, level)) },
      save: ->(rows) { named(path, save(conn, rows)) },
      close: -> { Db.close(conn) },
    ),
  )
end

private

APPLICATION_ID = 1_296_384_076
LOCK_WAIT_MS = 1_000
BUSY = "sqlite error 5:"
LOCKED = "sqlite error 6:"

CREATE_WORLD = (
  "CREATE TABLE world (id INTEGER PRIMARY KEY CHECK (id = 1), width INTEGER NOT NULL, " +
  "height INTEGER NOT NULL, length INTEGER NOT NULL)"
)
CREATE_ROWS = "CREATE TABLE level_rows (number INTEGER PRIMARY KEY, blocks BLOB NOT NULL)"
INSERT_WORLD = "INSERT INTO world (id, width, height, length) VALUES (1, ?, ?, ?)"
INSERT_ROW = "INSERT INTO level_rows (number, blocks) VALUES (?, ?)"
UPDATE_ROW = "UPDATE level_rows SET blocks = ? WHERE number = ?"

HEADER_BYTES = 100
MAGIC = "SQLite format 3".bytes
USER_VERSION_AT = 60
APPLICATION_ID_AT = 68
MEMORY = ":memory:"

def named[T](path: String, result: Result[T]) -> Result[T]
  case result
    ok(value) -> ok(value)
    error(e) -> error("world file #{path}: #{e.message}")
  end
end

# The file is taken for good: in exclusive locking mode the lock of the first transaction stays until the close, and a
# rollback writes nothing, where a commit would make a new file an empty database of 4 KiB.
def claim(path: String) -> Result[Db.Connection]
  case Db.open("sqlite:#{path}?journal_mode=delete&busy_timeout=#{LOCK_WAIT_MS}", [Sqlite.driver()])
    error(e) -> error(not_taken(e))
    ok(conn) ->
      case lock(conn)
        ok(_) -> ok(conn)
        error(e) ->
          Db.close(conn)
          error(not_taken(e))
      end
  end
end

def not_taken(e: Error) -> String
  if e.message.start_with?(BUSY) or e.message.start_with?(LOCKED)
    "cannot open and lock the file, is another server using it? #{e.message}"
  else
    "cannot open and lock the file: #{e.message}"
  end
end

def rolled_back(path: String, conn: Db.Connection) -> Result[Void]
  checked = check_header(path)
  if not checked.ok?
    Db.close(conn)
  end

  checked
end

def lock(conn: Db.Connection) -> Result[Void]
  _ = try Db.query(conn, "PRAGMA locking_mode = EXCLUSIVE", [])
  _ = try Db.execute(conn, "BEGIN EXCLUSIVE", [])
  _ = try Db.execute(conn, "ROLLBACK", [])
  ok()
end

def check_header(path: String) -> Result[Void]
  return ok() if path == MEMORY or not File.stat(path).ok?

  size = (try File.stat(path)).size_bytes
  return ok() if size == 0

  head = try File.open(path) do |file| File.read_bytes(file, HEADER_BYTES) end
  return error("not a world: it is not a SQLite file") if not sqlite_header?(head)

  version = (try Binary.read_u32_be(head, USER_VERSION_AT)).to_i
  application = (try Binary.read_u32_be(head, APPLICATION_ID_AT)).to_i
  if application != APPLICATION_ID or version != SCHEMA_VERSION
    return error("not a world of this server (application #{application}, schema version #{version})")
  end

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

def int_of(row: Db.Row, column: String) -> Result[Int]
  case row.get(column)
    some(Db.Value.Int(n)) -> ok(n)
    _ -> error("the file is not a world: #{column} is not a number")
  end
end

def bytes_of(row: Db.Row, column: String) -> Result[Bytes]
  case row.get(column)
    some(Db.Value.Blob(bytes)) -> ok(bytes)
    _ -> error("the file is not a world: #{column} is not a blob")
  end
end

def create(conn: Db.Connection, level: World.Level) -> Result[Void]
  Db.transaction(conn, ->(c) { write_all(c, level) })
end

def write_all(conn: Db.Connection, level: World.Level) -> Result[Void]
  try Db.execute(conn, CREATE_WORLD, [])
  try Db.execute(conn, CREATE_ROWS, [])
  try Db.execute(
    conn,
    INSERT_WORLD,
    [Db.Value.Int(level.width), Db.Value.Int(level.height), Db.Value.Int(level.length)],
  )

  for number in level.rows.keys
    _ = try Db.execute(conn, INSERT_ROW, [Db.Value.Int(number), Db.Value.Blob(level.rows.get(number).unwrap!)])
  end

  _ = try Db.query(conn, "PRAGMA application_id = #{APPLICATION_ID}", [])
  _ = try Db.query(conn, "PRAGMA user_version = #{SCHEMA_VERSION}", [])
  ok()
end

def save(conn: Db.Connection, rows: Map[Int, Bytes]) -> Result[Void]
  Db.transaction(conn, ->(c) { update_rows(c, rows) })
end

def update_rows(conn: Db.Connection, rows: Map[Int, Bytes]) -> Result[Void]
  for number in rows.keys
    changed = try Db.execute(conn, UPDATE_ROW, [Db.Value.Blob(rows.get(number).unwrap!), Db.Value.Int(number)])
    return error("the world has no row #{number}") if changed != 1
  end

  ok()
end
