# Roadmap

The phases of the first version (Minecraft Classic 0.30, protocol version 7), in order; all of them are done. What the
project is: [README.md](README.md). How to run it, its conventions and its files: [AGENTS.md](AGENTS.md).

Each phase ends with something that runs and is tested, and adds to the code only what it needs. No dates and no
estimates.

## Wire facts

What the phases rely on. Checked in December 2026 against the Minecraft Wiki page
[Classic server protocol](https://minecraft.wiki/w/Classic_server_protocol) (the specification), a second rendering of
the old wiki.vg page (<https://wikivg.booky.dev/Classic_Protocol>), and the source of ClassiCube
([`src/Protocol.c`](https://github.com/ClassiCube/ClassiCube/blob/master/src/Protocol.c),
[`src/World.h`](https://github.com/ClassiCube/ClassiCube/blob/master/src/World.h),
[`src/Server.c`](https://github.com/ClassiCube/ClassiCube/blob/master/src/Server.c)), read as data.

| Id   | Packet                | Dir | Size | Fields (after the id byte)                                  |
| ---- | --------------------- | --- | ---- | ----------------------------------------------------------- |
| 0x00 | Identification        | C>S | 131  | version, name (64), key (64), unused                        |
| 0x05 | Set Block             | C>S | 9    | x, y, z (shorts), mode (1 create, 0 destroy), block         |
| 0x08 | Position, orientation | C>S | 10   | player id (always 255), x, y, z (shorts), yaw, pitch        |
| 0x0d | Message               | C>S | 66   | unused (0xFF), text (64)                                    |
| 0x00 | Server Identification | S>C | 131  | version, name (64), MOTD (64), user type (0x64 op, 0x00)    |
| 0x01 | Ping                  | S>C | 1    | none                                                        |
| 0x02 | Level Initialize      | S>C | 1    | none                                                        |
| 0x03 | Level Data Chunk      | S>C | 1028 | length (short), data (1024, zero padded), percent (byte)    |
| 0x04 | Level Finalize        | S>C | 7    | x size, y size (height), z size (shorts)                    |
| 0x06 | Set Block             | S>C | 8    | x, y, z (shorts), block                                     |
| 0x07 | Spawn Player          | S>C | 74   | id (signed), name (64), x, y, z (shorts), yaw, pitch        |
| 0x08 | Teleport              | S>C | 10   | id (signed; negative: the receiver), x, y, z, yaw, pitch    |
| 0x09 | Position+orientation  | S>C | 7    | id, dx, dy, dz (signed bytes), yaw, pitch                   |
| 0x0a | Position update       | S>C | 5    | id, dx, dy, dz (signed bytes)                               |
| 0x0b | Orientation update    | S>C | 4    | id, yaw, pitch                                              |
| 0x0c | Despawn Player        | S>C | 2    | id                                                          |
| 0x0d | Message               | S>C | 66   | id (signed), text (64)                                      |
| 0x0e | Disconnect            | S>C | 65   | reason (64)                                                 |
| 0x0f | Update User Type      | S>C | 2    | user type                                                   |

- Sizes include the id byte. Neither page states totals; they are the sum of the fields. For the server packets,
  every size matches the table of `Net_Set` calls in ClassiCube. The client packets and the 131 of the handshake are
  derived from the fields (the 131 is also in a comment of `Protocol.c`).
- Strings are 64 bytes padded with spaces (0x20) on the right. Integers are big-endian (ClassiCube reads them with
  its `_BE` helpers). Positions are fixed point with 5 fractional bits: the short is the coordinate times 32.
  Angles are one byte; ClassiCube uses 256 steps for a full turn (`ExtMath.h`).
- Coordinates go x, y, z with y up. The block array is `(y * length + z) * width + x` (ClassiCube `World_Pack`).
- A player's own id is 255, which is -1 as a signed byte. The server never tells a client its own id.
  The codec holds every player id as the byte 0 to 255, so the id of a notice or of the player itself is 255.
- The level is a gzip stream of a 4-byte big-endian block count followed by the blocks, cut in chunks of at most
  1024 bytes. A chunk's length field gives its real size; the rest is zero padding.
- A client reports its eye height: ClassiCube sends `y * 32 + 51`, and the page says a standing teleport is
  `y * 32 + 51`.
- The y of another player means the same: for a 0x07 or 0x08 about a player that is not the receiver, ClassiCube
  subtracts the same 51 (`Classic_ReadAbsoluteLocation`, on absolute updates only) and the result is the feet. Only the
  receiver's own id (255) gets 22 more, to match what the original client does. So the server relays the y a client
  sent as it is, and a player stands on the ground for the others. ClassiCube also smooths an absolute 0x08 of another
  player over a few ticks (`LU_POS_ABSOLUTE_SMOOTH`, `Classic_EntityTeleport`), and puts the entity at once for 0x07.
- Block ids of the original Classic are 0 to 49 (`BLOCK_MAX_ORIGINAL` in ClassiCube's `BlockID.h`).
- ClassiCube sends one position packet per physics tick once it has received a first position, also when idle. It
  puts 0x42 in the last byte of the identification when its CPE support is on. It starts the CPE exchange only after
  the server's `ExtInfo`, so a server that never sends one stays on plain Classic (`CPE_SendCpeExtInfoReply`). It
  disconnects after 30 seconds without data from the server (`src/Server.c`), so the server must ping.

Where the sources disagree:

- Strings: the Minecraft Wiki says US-ASCII; the wiki.vg rendering says UTF-8. The first version sends printable ASCII
  (0x20 to 0x7E) only and accepts only that in a name; in a message any other byte becomes `?` (phase 6). How
  ClassiCube encodes other characters on the wire is not verified.
- Block order: the Minecraft Wiki does not say; the wiki.vg rendering and ClassiCube agree (x fastest, then z, then y).
- Chat sender id: the Minecraft Wiki says ids of 127 or more get a yellow prefix; ClassiCube without CPE does this
  only for 255. Players get ids 0 to 126 and server notices use 255, which satisfies both.
- Self id: the wiki.vg rendering says some clients accept any negative id. The server uses 255 only.
- Angles: the Minecraft Wiki says a byte value of 255 is 360 degrees; ClassiCube divides the circle in 256 steps.
  The server keeps the byte it receives and never converts, so the difference does not matter.
- Last chunk: the wiki.vg rendering says to strip trailing zeros; the length field is exact, and ClassiCube uses it.

## Phases 1 to 6 (done)

What the finished phases decided and why, the risks that remain and the checks still to do by hand. What they built is
in the code and in [AGENTS.md](AGENTS.md); manual checks were done with ClassiCube 1.4.0 unless said otherwise.

### Phase 1: TCP connection and handshake

- `dock` owns the listener, the sockets and the live connections; a handler and its helper task use a socket only
  through dock. A client's rate bucket belongs to its connection task.
- The name rule is `[A-Za-z0-9_]{1,16}` (owner). Defaults: handshake deadline 10 seconds, 200 connections in total, no
  limit per address (see "Later").
- Only version 7 is accepted (ClassiCube's own comment says version 5 sends 130 bytes). The last byte of the
  identification is 0x42 from ClassiCube and unused otherwise: it is ignored, never rejected.
- A connection over the limit is closed by dock without a reason.

### Phase 2: a flat world

- The level is an immutable value, so a snapshot costs nothing and nobody changes it under a reader. `Bytes` is
  immutable and one set in a flat 4 MiB array copies 4 MiB, so the level is rows of one `(y, z)` pair (256 bytes) in a
  `Map[Int, Bytes]`: 100,000 sets took about 0.27 s and joining the rows into wire order about 9 ms. A native mutable
  buffer was faster per set but needs a copy to snapshot and makes readers race the writer; it stays an experiment that
  phase 8 does not run.
- One-shot `Zlib.gzip` refuses input over 1 MiB and the level is 4 MiB, so the stream goes through the `Lazy` gzip.
  Compressed bytes are never compared in tests (they depend on the zlib build).
- Measured then, before the snapshot of phase 8: each join compressed the level again, about 25 ms, 20 at once about
  140 ms wall on 8 cores, a 256 x 256 x 256 level (16 MiB) about 125 ms.
- A ping every 5 seconds (at most 25, under the 30 of ClassiCube) and an idle limit of 60 seconds, both options. A
  client that sends 0x00 again or an unknown id is closed with a reason.

### Phase 3: player movement

- The room actor owns the level and the roster. Why both: a join must read the level and register for later changes in
  one step, and one mailbox gives that order for free; two actors would need a protocol between them. The room does
  O(1) work per move.
- One token bucket per connection (owned by its task, the clock passed in) counts every frame, equal poses included:
  `--packet-rate` 100 a second with a burst of as many, five times what ClassiCube sends in poses (20 a second) with
  room for edits and chat. An empty bucket is a kick ("too many packets"), with no warning step and no separate
  buckets for edits and chat.
- The bound of a pose is 128 blocks outside the level on any side, in wire units -4096 to (side + 128) * 32 (at most
  12,288 with a side of 256, inside the shorts of the wire). The answer is a teleport to the spawn, not to the last
  good pose, so a player who falls into the void cannot loop.
- Names are unique ignoring case. The roster entry belongs to dock's connection id and `Dock.on_close` sends the
  leave, which covers a normal end, a kick, a crash of the handler and `Dock.stop`. The clock is `Time.monotonic_ms`,
  passed from `main` to `Net.start`.
- Risks: ClassiCube sends a position every tick even when idle, so equal poses are dropped by the connection without a
  message to the room. A client that reconnects in the milliseconds before the leave of its old connection reaches the
  room is refused as "name already in use" (known limit).
- Manual: on a 16 x 16 x 16 level the client itself stops at the edge, so the server's bounds matter only for flying
  far or for another client. To do: flying shows no rubber-banding.

### Phase 4: place and break blocks

- Decided (owner): blocks 1 to 49 may be created and layer y=0 cannot be broken (neither broken nor built on). The
  rest of the rules are `World.apply`: mode 0 or 1, a destroy makes air and ignores the block field, placing over a
  block is allowed.
- The client applies an edit before the server answers, so every refusal must be answered with the block that is
  really there. An edit outside the level has no block to answer and is ignored.
- An edit is never dropped silently: the cast waits for a place in the inbox (5 seconds), and a room that does not
  take it is a kick ("server busy"). Edits only cost a token of the packet bucket.
- A later join gets the edited level, since the welcome holds the level of the room. 100,000 edits through the room on
  the default level, each answered with 0x06, took about 0.5 s.
- Manual, to do: an edit of the bottom layer is put back.

### Phase 5: multiplayer and broadcast

- Join. The player is loading from `join` until the connection has handed the level to dock and cast `ready`; the room
  keeps the block changes meanwhile, one per block, until `ready` or `on_close`. A player that leaves while loading was
  never shown, so nobody gets its despawn. Poses are not kept for a loading player.
- Broadcast: `app/crowd.agc` is pure, returns deliveries, and the room only sends them, so a broadcast is encoded once.
  The outbox, the writer and the socket are `dock`'s: the room keeps one send function per connection.
- Movement of others is the absolute 0x08 only, never 0x09, 0x0a or 0x0b. It is 10 bytes against 7 at most, but
  ClassiCube already smooths an absolute position of another player (see the wire facts), no baseline has to be kept
  per mover (a delta needs the pose each recipient has, and a lost or reordered one drifts), and a joining player is
  placed by the 0x07 from the current pose. Poses are collected and sent every 50 ms (`tick_ms`, an actor timeout of
  kind Deadline, so no timer task and nothing in the inbox), so a pose is shown 50 ms later at most.
- Slow client: dock's outbox has one cap in bytes (`max_outbox_bytes`, 8 MiB, counted per connection, not an option
  here) and a write that takes 5 seconds closes the socket, so memory per client is bounded. The cap holds the default
  level (4 MiB, even if it did not compress) and what comes meanwhile, so there is no larger limit during the
  download. The drop is dock's behaviour and is not tested here (the system takes about a megabyte for a client that
  does not read, so a test needs about 100,000 edits); checked by hand: 5 clients that never read were dropped, and the
  edits of the others took 2 ms at most.
- A crash of the room fails the server: a restart would leave connections that believe they are in a room that is
  gone. Rejected: a supervisor that restarts the room.
- Measured by hand: 100 clients that each sent 20 poses a second for 10 seconds were all kept, none dropped; a call to
  the room took 2 ms at most (352 ms during the join storm of 100 level compressions); about 0.3 core while they
  moved; 480 to 700 MB after the 100 joins (each builds a 4 MiB level), flat afterwards (phase 8 measured 283 to 414
  MiB after 100 joins).
- Risks: with a `--packet-rate` raised far above the default, a full inbox drops poses, and a client that does not
  repeat them is shown at its old pose.
- Open: whether the room has to be split if a join storm blocks it, and immediate fan-out against collecting per tick:
  phase 8 does not measure them.

### Phase 6: chat

- Chat is a module of `players` (`chat.agc`), not a context: no state, two small functions. It becomes a context with
  commands, channels or history. The room holds no chat state: `Crowds.say` turns a message into deliveries.
- `&` colour codes are stripped from client chat (owner). ClassiCube sends a typed `&c` as `%c`, which is ordinary text
  here, as in "100% de".
- A byte of a message that is not printable ASCII becomes `?` and the player is not kicked: a ClassiCube player who
  types an accent must not lose the connection. Names keep the strict rule.
- A line over 64 characters is cut in pieces of 64 bytes, with no word wrapping and no prefix on the later ones.
  Notices use id 255, which the client paints yellow itself, so there is no `&e` of ours.
- A message costs a token of the packet bucket like every frame, with no other limit.
- Risks: a client that writes accents in another encoding shows `?` for each byte of it.
- Manual, to do: a typed accent shows as `?` (the bytes it sends are not verified), and a message that starts with `/`
  is shown as text.

## Phase 7: world persistence (done)

Goal: what players build survives a restart.

- Decided (owner): SQLite through `agentica-db`, behind an interchangeable `Store`, because a RocksDB package is being
  written elsewhere; no engine option now. Done: `Store` is a struct of functions in `world` that speaks only of the
  level (`load`, `create`, `save` of rows by number, `close`; `create` and `save` are all or nothing);
  `src/storage/sqlite.agc` is its adapter and the only importer of `pkg/db`. The file has `world` (the size) and
  `level_rows` (row number, blocks); `PRAGMA application_id` says it is ours and `user_version` is the schema version;
  the journal mode is `delete`, so the world is the one file.
- Done: the room keeps the numbers of the rows that changed since the last hand-over; the saver task (`app/saver.agc`)
  asks for them with the immutable level every `--save-ms` (5 s) and saves them, so no write of a disk runs in the
  room. Rows whose save failed stay in the saver and go with the next ones. At start the file's level wins over
  `--width`, `--height` and `--length`; a file that is not ours, has another schema version, lacks rows, has a row of
  another width or a block id above 49 stops the start and is never written (the header is read before SQLite opens
  a file; one with a journal that a crash left is opened first, so that SQLite rolls it back, and checked after).
  `Net.stop` (SIGTERM, Ctrl-C): dock stops, the saver saves the last rows once, the room ends, the store closes. A last
  save that fails, or a room that does not answer for it, is an error that says so: `main` logs it and exits 1.
  `--world FILE` (`world.db`; `:memory:` keeps nothing). The memory store of the tests is in `tests/support`.
- The file is locked by the store until it closes: a second server on it, or a file that cannot be written, stops the
  start with a message, so no two servers overwrite each other's rows.
- Done: `Net.stop` first has the room send every player that joined, a loading one too, a kick "Server stopped"; dock
  runs with a 1 s grace, so that it writes what is queued before it closes a socket.
- Leaves out: tables for players, several worlds, backups,
  other formats, the file deleted while the server runs (the saves go on to the unlinked file).
- Automated: one set of contract tests (`tests/support/store_contract.agc`) run by the memory and the SQLite store, the
  files that are refused (a hot journal included), a second store on the file, a restart that serves the edited block,
  an autosave while running, a failing store that leaves the server running and saves the rows when it works again,
  a stop that cannot save and says so, the store closed once.
- Manual (done): place a block, SIGTERM, start, join: the block is there; `kill -9` after a save keeps it.

## Phase 8: concurrency benchmarks (done)

Goal: measure what the design claims, and report it with the machine and the Agentica version.

- Done (8a): `bench/` starts the server as a child process (CPU and memory from `/proc`, so Linux only, apart from the
  players) and runs synthetic players over real TCP, each scenario on a fresh server: `join` (1, 20, 100), `move` (100
  players, 20 poses a second, 10 s), `edit` (20 players, 20 edits a second, 10 s), `idle` (100 players, 10 s) and
  `build+join` (20 players edit for 10 s while 100 more join, one every 100 ms; the latency is that of the 20). The
  send time is inside the packet (x of a pose, x and z of an edit), so the receiver reads the latency; the players
  count their own lateness and the CPU of the benchmark, and a warning says when they, not the server, are the limit.
  A load that receives nothing is an error, and in `edit` and `build+join` the count of edits received is exactly the
  one due to the other players. `make bench` prints the table; `make bench-smoke` runs in CI. `--profile FILE` (with
  `--folded`, one scenario and one run) writes the VM profile of the server.
- Not measured: a stalled client among many; a room that a join storm blocks (the 100 joins of `build+join` come one
  at a time); the `ATS` position table; the two fan-out designs; `--schedulers 1`. The targets are not set: the numbers
  below are the baseline.
- Open: the improvements below, each its own PR; whether the room has to be split if it saturates (at 100 players
  moving the server used 34% of a core).
- Manual: one real ClassiCube client stays smooth beside 100 synthetic ones.
- Risks: the players and the server share the machine, so results are relative; memory varies a lot between runs (the
  collector runs when it runs), so read the median of three together with the range.

Baseline of 8a, commit of `src/` 99ac520: median of 3 runs of `make bench`, with the build lock held so that no other
build or test job of the machine ran (its usual idle services did). The rows other than `build+join` come from the
earlier full run, at the same `src/`; `rss at start` is the memory of the server a moment after it started and it can
still hold the memory of the compilation (99 MiB in one run of `join 1`). `build+join` was measured again, three runs,
after its players were changed, in the A/B of the snapshot below (the main column, a load average of 3 to 5 on 8
cores, where the first measure had 13): it is not comparable with the rows above.

Agentica 0.45.2, AMD Ryzen 5 3550H with Radeon Vega Mobile Gfx, 8 cores, median of 3 runs

| scenario | metric | median | least | most |
|---|---|---:|---:|---:|
| join 1 | level median (ms) | 29 | 25 | 30 |
| join 1 | level max (ms) | 29 | 25 | 30 |
| join 1 | server cpu (ms) | 30 | 20 | 30 |
| join 1 | rss at start (MiB) | 27 | 26 | 99 |
| join 1 | rss (MiB) | 35 | 35 | 100 |
| join 1 | peak rss (MiB) | 35 | 35 | 100 |
| join 1 | rss after leaving (MiB) | 35 | 35 | 100 |
| join 20 | level median (ms) | 137 | 94 | 142 |
| join 20 | level max (ms) | 185 | 135 | 203 |
| join 20 | server cpu (ms) | 760 | 730 | 840 |
| join 20 | rss at start (MiB) | 25 | 25 | 26 |
| join 20 | rss (MiB) | 199 | 158 | 204 |
| join 20 | peak rss (MiB) | 199 | 158 | 204 |
| join 20 | rss after leaving (MiB) | 199 | 158 | 204 |
| join 100 | level median (ms) | 440 | 431 | 494 |
| join 100 | level max (ms) | 761 | 728 | 818 |
| join 100 | server cpu (ms) | 3760 | 3590 | 3840 |
| join 100 | rss at start (MiB) | 26 | 25 | 26 |
| join 100 | rss (MiB) | 394 | 283 | 414 |
| join 100 | peak rss (MiB) | 394 | 283 | 414 |
| join 100 | rss after leaving (MiB) | 397 | 288 | 418 |
| move 100 | server cpu (%) | 34 | 33 | 35 |
| move 100 | bench cpu (%) | 110 | 108 | 114 |
| move 100 | rss (MiB) | 354 | 322 | 417 |
| move 100 | peak rss (MiB) | 354 | 322 | 417 |
| move 100 | latency median (ms) | 30 | 29 | 31 |
| move 100 | latency p99 (ms) | 56 | 54 | 61 |
| move 100 | latency max (ms) | 81 | 75 | 102 |
| move 100 | received | 1856844 | 1825956 | 1879416 |
| move 100 | sent (% of expected) | 100 | 100 | 100 |
| move 100 | send lag p99 (ms) | 12 | 6 | 16 |
| edit 20 | server cpu (%) | 46 | 42 | 49 |
| edit 20 | bench cpu (%) | 45 | 44 | 53 |
| edit 20 | rss (MiB) | 231 | 228 | 261 |
| edit 20 | peak rss (MiB) | 231 | 228 | 261 |
| edit 20 | latency median (ms) | 1 | 1 | 1 |
| edit 20 | latency p99 (ms) | 2 | 2 | 6 |
| edit 20 | latency max (ms) | 7 | 6 | 23 |
| edit 20 | received | 76000 | 76000 | 76000 |
| edit 20 | sent (% of expected) | 100 | 100 | 100 |
| edit 20 | send lag p99 (ms) | 2 | 2 | 3 |
| idle 100 | server cpu (%) | 0 | 0 | 1 |
| idle 100 | bench cpu (%) | 0 | 0 | 0 |
| idle 100 | rss (MiB) | 382 | 359 | 432 |
| idle 100 | peak rss (MiB) | 382 | 359 | 432 |
| build+join 20+100 | server cpu (%) | 127 | 125 | 137 |
| build+join 20+100 | bench cpu (%) | 103 | 101 | 105 |
| build+join 20+100 | rss (MiB) | 304 | 297 | 362 |
| build+join 20+100 | peak rss (MiB) | 304 | 297 | 362 |
| build+join 20+100 | joiners level median (ms) | 31 | 31 | 34 |
| build+join 20+100 | joiners level max (ms) | 69 | 62 | 69 |
| build+join 20+100 | latency median (ms) | 1 | 1 | 1 |
| build+join 20+100 | latency p99 (ms) | 7 | 5 | 8 |
| build+join 20+100 | latency max (ms) | 33 | 30 | 36 |
| build+join 20+100 | received | 76000 | 76000 | 76000 |
| build+join 20+100 | sent (% of expected) | 100 | 100 | 100 |
| build+join 20+100 | send lag p99 (ms) | 2 | 2 | 2 |

What it says. A join takes 30 ms of CPU of the server for one player and 3.8 s for 100 at once, the slowest level
arriving after 761 ms; the memory after 100 joins is 283 to 414 MiB and had not dropped one second after the players
left. 100 players moving cost a third of a core and a latency that is the 50 ms tick (median 30 ms, p99 56 ms); 400
edits a second cost 46% of a core and arrive in 1 ms (median); 100 idle players cost under 1% of a core. During
`build+join` (same load as `edit 20`, plus 100 joins one every 100 ms) the server used 127% of a core against 46%, the
joiners got the level in 31 ms (median) and 69 ms (slowest), and the 20 builders saw each other's edits at 1 ms median
and 7 ms p99; every edit arrived (76,000, as in `edit 20`).

Where the time goes: the profile of the server (`make bench OPTS="--only move --runs 1 --profile FILE"`, with
`--folded` for stacks) counts VM steps, on one scheduler and with no JIT, so read proportions, not times; the move
window is the profile of `move 100` minus that of `idle 100`, which has the same joins. Ranked, with what each change
is expected to give (expectations, not results, but for item 1, which is done):

1. Done (the table after this list). A join built and gzipped the 4 MiB level again, with three 4 MiB copies of it. By
   hand, once (a throwaway script that called the join packet builder in one process, timed each step with
   `Time.monotonic_ns` and read `/proc` between rounds): 41 ms a join (`blocks` 4 ms, the u32 prefix and its copy 8 ms,
   gzip 28 ms), and 400 joins in a loop took the process to 620 MiB; `join 100` took 3.8 s of CPU. Now the room keeps
   the packets of the level and, for each block changed since, its last 0x06 (the final state, not a log). A join gets
   both; a loading player keeps one 0x06 per block too, so what the room holds for it is bounded by distinct blocks. At
   512 changed blocks the room builds a new snapshot in a task from its immutable level, and what changes meanwhile is
   kept for the new one. The 512 is the size of the compressed flat level (about 5 KiB) in packets of 8 bytes, so what a
   join sends besides the snapshot stays of the same order. Result: `join 100` takes 250 ms of CPU, its level median
   76 ms, and it peaks at 43 MiB. Steady building costs a gzip of the level (41 ms of CPU) each 512 distinct blocks,
   outside the room.
2. `Crowds.tick` takes 45% of the steps of the move window; `poses_for` alone takes 33% because it filters the list of
   poses once for each player, n by n. Change: join the poses once and give each player that slice minus its own 10
   bytes. Expected: about a third of the server CPU while players move, and a cost that stops growing with the square
   of the players (the limit is 200 connections). Small, low risk.
3. Decoding a pose takes about 300 steps (`decode_pose` is 20% of the move window; it reads each short through
   `Binary.read_i16_be`). Change: read the two bytes directly. Expected: about 15% of the server CPU while
   players move. Small, low risk; the decoder vectors cover it.
4. Every `Dock.send` costs about 180 steps in dock's outbox and a write system call (`TCP.send_bytes` took 32 us a call
   in the profile of `edit 20`). An edit sent to 20 players is 20 of them, 8,000 a second, which is why 400 edits a
   second take 46% of a core (`World.apply` took 3 us an edit in a loop by hand). Change: gather what the room sends to
   one player in a turn or a tick into one send, as poses already are. Expected: a large part of that CPU, at the price
   of up to a tick of latency for edits (now 1 ms); only worth it with more players or edits. Medium size and risk: not
   before 1 to 3.

A/B of improvement 1: the commit of `src/` before it (main) and after it (snapshot), alternated A B A B A B in one
session with the build lock held, a load average of 3 to 5 on 8 cores, median of 3 runs with the range. The moving
players cost about 4 points of a core more with the snapshot (36 against 40, and 34 against 38 in a first round); the
profile counts fewer VM steps, so the likely cause is that the collector runs more often with a heap of 60 MiB than
with one of 400 (28 collections against 40 in the profile of `move 100`). Edits and `build+join` are not worse.

| scenario | metric | main | snapshot |
|---|---|---:|---:|
| join 1 | level median (ms) | 26 (24 to 28) | 1 (0 to 1) |
| join 1 | server cpu (ms) | 30 (20 to 30) | 0 (0 to 0) |
| join 20 | level median (ms) | 124 (116 to 127) | 4 (4 to 5) |
| join 20 | level max (ms) | 169 (148 to 184) | 8 (7 to 9) |
| join 20 | server cpu (ms) | 810 (800 to 890) | 20 (20 to 40) |
| join 20 | peak rss (MiB) | 192 (157 to 195) | 38 (38 to 39) |
| join 100 | level median (ms) | 439 (379 to 446) | 76 (72 to 80) |
| join 100 | level max (ms) | 736 (651 to 777) | 91 (90 to 99) |
| join 100 | server cpu (ms) | 3890 (3810 to 3950) | 250 (220 to 280) |
| join 100 | peak rss (MiB) | 366 (347 to 451) | 43 (42 to 43) |
| build+join 20+100 | server cpu (%) | 127 (125 to 137) | 104 (94 to 110) |
| build+join 20+100 | peak rss (MiB) | 304 (297 to 362) | 85 (85 to 85) |
| build+join 20+100 | joiners level median (ms) | 31 (31 to 34) | 2 (1 to 2) |
| build+join 20+100 | joiners level max (ms) | 69 (62 to 69) | 42 (38 to 50) |
| build+join 20+100 | latency median (ms) | 1 (1 to 1) | 1 (1 to 1) |
| build+join 20+100 | latency p99 (ms) | 7 (5 to 8) | 6 (4 to 12) |
| build+join 20+100 | latency max (ms) | 33 (30 to 36) | 38 (34 to 38) |
| edit 20 | server cpu (%) | 47 (41 to 53) | 49 (45 to 59) |
| edit 20 | latency p99 (ms) | 1 (1 to 2) | 1 (1 to 4) |
| edit 20 | peak rss (MiB) | 262 (233 to 293) | 59 (59 to 60) |
| move 100 | server cpu (%) | 36 (35 to 37) | 40 (35 to 40) |
| move 100 | latency p99 (ms) | 54 (54 to 55) | 54 (54 to 54) |
| move 100 | peak rss (MiB) | 417 (394 to 499) | 67 (59 to 67) |

The owner decided not to do improvements 2 to 4 now: with the protocol's limit of 127 players there is room to spare,
and they stay listed.

Fine, no work needed: `idle` (no CPU), the room (every one of the 76,000 edits of `edit 20` arrived), the latency of
poses (median 30 ms and p99 56 ms are the 50 ms tick by design), and the benchmark itself (110% of a core with 100
players moving, the players on time: 100% sent, lag p99 12 ms).

## Terrain from a seed (done)

Goal: a new world with hills, caves, ore, water, lava, beaches, flowers and trees, the same for the same seed.

- Decided (owner): ClassiCube's generator, in C through an `extern module` written by hand (no native-gen), not a
  port and not one of our own; a minimal `Generator.h`; flat stays the default. Its code is in `native/classicube/`
  (BSD 3-clause, commit `47cca1b`), the one exception to "copy no code from the references".
- Done: `--generator flat|classic` and `--seed N` (32 bits, random without it, refused with `flat`). `world/classic.agc`
  makes the rows of a `Level` from the bytes of the native call, `world/generator.agc` chooses, `app/opening.agc` logs
  the generator and the seed at "world created". The seed is not saved; a saved world wins. The spawn is now the first
  place above the highest block that is not air in the middle column (the flat one is where it was).
- Checked: the blocks are the same as those of ClassiCube's own `Generator.c` and `ExtMath.c` built apart, at 70
  seeds and sizes; the C files ran under `-fsanitize=address,undefined` at the smallest and largest sizes, with
  seeds 0, -1, the largest and the smallest, widths different from lengths and sizes that are not powers of two.
- Found: in a low level ClassiCube's mushroom planting reads (and may write) up to 4 layers above the blocks: in a
  64 x 64 level with 40 seeds it failed up to a height of 19, and not at 20 or more in the runs made. Generator.c is
  not changed: `Generator.h` allocates the blocks with 5 layers more, zeroed, and the caller keeps the first
  `width * height * length` bytes, so the same blocks come out in every size.
- Limits: the C keeps its state in globals, so one generation runs at a time (the server makes one, at start); no
  water that flows, other generators, biomes, choosing the spawn or commands.
- Measured (256 x 64 x 256, seed 1, this machine, median of 3 runs; the same binary, `make bench OPTS="--only join
  --generator classic"`):

| scenario | metric | flat | classic |
|---|---|---:|---:|
| join 1 | level median (ms) | 1 | 2 |
| join 20 | level median (ms) | 3 | 8 |
| join 100 | level median (ms) | 51 | 66 |
| join 100 | level max (ms) | 70 | 89 |
| join 100 | server cpu (ms) | 240 | 260 |
| join 100 | peak rss (MiB) | 57 | 83 |

  The level is 5,148 bytes compressed for the flat world and about 196,000 for the classic one; the generation takes
  110 ms in the process, and the server accepts connections after about 320 ms (flat) or 520 ms (classic) from its start.

## Later

Not in the first version, in no order:

- CPE: `ExtInfo` and `ExtEntry`, then single extensions; the list ClassiCube supports is in its `Protocol.c`
  ([specification](https://cpe-wg.github.io/wiki.vg-spec/)).
- Public authentication (the mppass check, which the Minecraft Wiki describes as an MD5 of a salt and the name) and
  the heartbeat to a server list.
- Web client support, which needs a WebSocket front for the same protocol.
- A limit of connections per address (dock limits only the total):
  [packages#547](https://github.com/agentica-lang/packages/issues/547).
- Block physics, commands and operators (user type 0x64), several worlds, a configuration file, metrics, IPv6,
  other level formats.
