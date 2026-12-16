## The level: its dimensions and its blocks as rows of one (y, z) pair.

import Regex from "std/regex"

struct Level
  width: Int
  height: Int
  length: Int
  rows: Map[Int, Bytes]
end

## The blocks in wire order, x fastest, then z, then y. The rows are inserted in that order.
def blocks(level: Level) -> Bytes = Bytes.concat(level.rows.values)

## Whether the position is a block of the level.
def inside?(level: Level, x: Int, y: Int, z: Int) -> Bool
  x >= 0 and x < level.width and y >= 0 and y < level.height and z >= 0 and z < level.length
end

## The number of the row that holds the blocks at height y and depth z.
def row_of(level: Level, y: Int, z: Int) -> Int = y * level.length + z

## The rows of those numbers.
def rows_at(level: Level, numbers: Set[Int]) -> Map[Int, Bytes]
  rows: Map[Int, Bytes] = {}
  for number in numbers
    rows = rows.put(number, level.rows.get(number).unwrap!)
  end

  rows
end

## The level of these dimensions and rows read from outside, or why they are not a level: the rows are numbered 0 to
## height * length - 1 and hold width blocks each, of ids that a level has.
def restore(width: Int, height: Int, length: Int, rows: Map[Int, Bytes]) -> Result[Level]
  size = "#{width}x#{height}x#{length}"
  return error("the size #{size} is not a level") if not sized?(width, height, length)
  return error("the #{rows.size} rows of #{size} are not #{height * length}") if rows.size != height * length

  ordered: Map[Int, Bytes] = {}
  for number in 0...(height * length)
    row = try rows.get(number).to_result("row #{number} of #{size} is missing")
    return error("row #{number} of #{size} has #{row.length} blocks, not #{width}") if row.length != width

    return error("row #{number} of #{size} has a block that does not exist") if not known?(row)

    ordered = ordered.put(number, row)
  end

  ok(Level(width: width, height: height, length: length, rows: ordered))
end

## The block at a position inside the level.
def get(level: Level, x: Int, y: Int, z: Int) -> Int = level.rows.get(row_of(level, y, z)).unwrap![x]

## A new level with the block at a position inside the level changed; the old level is untouched.
def put(level: Level, x: Int, y: Int, z: Int, block: Int) -> Level
  key = row_of(level, y, z)
  row = level.rows.get(key).unwrap!
  changed = row.slice(0, x) + String.from_code(block).bytes + row.slice(x + 1, level.width - x - 1)
  level.with(rows: level.rows.put(key, changed))
end

private

MAX_SIDE = 256

# The pattern is every id above Block.LAST_PLACEABLE (49): a scan block by block costs too many steps.
def known?(row: Bytes) -> Bool = not Regex.match?(row.decode("latin-1").unwrap!, /[\x32-\xff]/)

def sized?(width: Int, height: Int, length: Int) -> Bool
  width >= 1 and width <= MAX_SIDE and height >= 2 and height <= MAX_SIDE and length >= 1 and length <= MAX_SIDE
end
