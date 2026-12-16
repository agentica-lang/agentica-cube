## The level: its dimensions and its blocks as rows of one (y, z) pair.

struct Level
  width: Int
  height: Int
  length: Int
  rows: Map[Int, Bytes]
end

## The blocks in wire order, x fastest, then z, then y. The rows are inserted in that order.
def blocks(level: Level) -> Bytes = Bytes.concat(level.rows.values)
