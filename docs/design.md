# Design

Why the server is built this way. The rules that the code follows, and its files, are in [AGENTS.md](../AGENTS.md).

## One room

- One actor owns the level and the players. A join must read the level and register for later changes in one step, and
  one mailbox gives that order for free; two actors would need a protocol between them.
- A crash of the room ends the server. A supervisor that restarts it would leave connections that believe they are in
  a room that is gone.
- Deciding who gets which packet is pure code (`app/crowd.agc`); the room only sends, and encodes a broadcast once.

## The level

- An immutable value, so a snapshot costs nothing and nobody changes it under a reader. Setting one byte of a flat 4
  MiB array copies it, so the level is a map of rows of 256 blocks: 100,000 edits took about 0.27 s, and joining the
  rows in wire order about 9 ms. A native mutable buffer was faster for each edit, but it needs a copy for a snapshot
  and makes readers race the writer.
- A join gets one compressed snapshot, shared by all, and the final state of each block changed since: not a log, so
  what is kept is bounded. After 512 changed blocks a task makes a new snapshot outside the room. Before this, each
  join compressed the level again: 100 at once took 3.9 s of CPU, and now take
  0.25 s.

## Players

- Others are moved only with the absolute packet 0x08. The relative ones save 3 bytes, but need the pose that each
  receiver has, and a lost one drifts. ClassiCube already smooths absolute moves.
- Poses are collected and sent every 50 ms. A pose may be dropped, an edit or a message never: if the room does not
  take it in 5 seconds, the player is disconnected ("server busy").
- The client applies an edit before the server answers, so every refusal is answered with the block that is really
  there.
- A player far outside the level goes back to the spawn, not to its last good place, so that a fall into the void
  ends.
- A character of a message that is not ASCII becomes `?`: a player who types an accent must not lose the connection.
  Names keep the strict rule.
- A client may send 100 packets a second: ClassiCube sends 20 poses, so there is room for edits and chat.
- Memory is bounded for a slow client: 8 MiB queued, or one write of 5 seconds, closes it.

## Saving

- SQLite through [agentica-db](https://github.com/agentica-lang/agentica-db), behind `World.Store`, a port that speaks
  only of the level: another store runs the same contract tests and takes its place.
- Only the rows that changed are saved, by a task apart, so the room never waits for the disk. Rows whose save failed
  go with the next ones.
- The file is checked before anything is written, and locked while the server runs, so two servers never overwrite
  each other's rows.
- The seed is not saved: a saved world does not need it.

## The terrain generator

- ClassiCube's own, in C, called through an `extern module`: not a port, and not one of our own. Its blocks were
  compared with a build of ClassiCube's code at 30 seeds of the default size, and at 7 seeds in each of 10 other
  sizes: no difference on Linux x86-64.
- In a level lower than 20 blocks its mushroom planting could write past the memory of the level. `Generator.h`
  allocates 5 layers more, which is always enough: a patch starts at `y <= height - 1` and climbs at most 5.
- Its state is in C globals, so one generation runs at a time. The server makes one, at start.
