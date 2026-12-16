## The level: its dimensions and its blocks as rows of one (y, z) pair.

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

def row_of(level: Level, y: Int, z: Int) -> Int = y * level.length + z
