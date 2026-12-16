## A player's position and orientation in wire units: a position is the coordinate times 32.

BLOCK_UNITS = 32
MARGIN_BLOCKS = 128

struct Pose
  x: Int
  y: Int
  z: Int
  yaw: Int
  pitch: Int
end

## Whether the position is at most 128 blocks outside a level of this size, on any side, above and below included.
def inside?(pose: Pose, width: Int, height: Int, length: Int) -> Bool
  within?(pose.x, width) and within?(pose.y, height) and within?(pose.z, length)
end

private

def within?(units: Int, blocks: Int) -> Bool
  units >= -MARGIN_BLOCKS * BLOCK_UNITS and units <= (blocks + MARGIN_BLOCKS) * BLOCK_UNITS
end
