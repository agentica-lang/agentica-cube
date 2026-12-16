## Positions are fixed point with 5 fractional bits: the wire holds the coordinate times 32.

BLOCK_UNITS = 32
EYE_HEIGHT_UNITS = 51

## A distance in blocks.
def units(blocks: Int) -> Int = blocks * BLOCK_UNITS

## The middle of a block, for x and z.
def centre(block: Int) -> Int = block * BLOCK_UNITS + BLOCK_UNITS / 2

## Standing on top of the block below: the y a client reports for its eyes.
def eye(block: Int) -> Int = block * BLOCK_UNITS + EYE_HEIGHT_UNITS
