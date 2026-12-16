## The time a client sent goes in the packet itself: a pose has it in x, an edit in x and z, so whoever receives the
## packet reads how long it took. Both clocks are the one of the process of the benchmark. A latency over the period
## (8.2 s for a pose, 65 s for an edit) reads as a shorter one.

import Binary from "std/binary"

POSE_PERIOD = 8_192
EDIT_SIDE = 256
EDIT_PERIOD = 65_536

## The time to stamp: never the one before it, for the server drops a pose equal to the last and answers an edit that
## changes nothing to its sender only, and a player that is late sends two packets in one millisecond.
def stamped_ms(now_ms: Int, previous_ms: Int) -> Int
  if now_ms > previous_ms
    now_ms
  else
    previous_ms + 1
  end
end

def pose_x(sent_ms: Int) -> Int = sent_ms % POSE_PERIOD

def edit_x(sent_ms: Int) -> Int = sent_ms % EDIT_SIDE

def edit_z(sent_ms: Int) -> Int = (sent_ms / EDIT_SIDE) % EDIT_SIDE

## The milliseconds since the sender stamped the 0x08 it sent, at `now_ms`.
def pose_latency(frame: Bytes, now_ms: Int) -> Int = wrap(now_ms - short(frame, 2), POSE_PERIOD)

## The same for the 0x06 of an edit.
def edit_latency(frame: Bytes, now_ms: Int) -> Int
  wrap(now_ms - short(frame, 5) * EDIT_SIDE - short(frame, 1), EDIT_PERIOD)
end

## The block that a player puts, so that it knows its own edits among the changes it receives.
def player_block(index: Int) -> Int = 1 + index % 48

private

def wrap(value: Int, period: Int) -> Int = (value % period + period) % period

def short(frame: Bytes, offset: Int) -> Int = Binary.read_i16_be(frame, offset).unwrap!.to_i
