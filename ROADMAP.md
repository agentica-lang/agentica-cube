# Roadmap

The phases of the first version (Minecraft Classic 0.30, protocol version 7), in order. Done so far: the skeleton, the
CI, the codec of the `protocol` context (every packet of the table below, whole) and phases 1 to 6. What the
project is: [README.md](README.md). How to run it, its conventions and its files: [AGENTS.md](AGENTS.md).

Each phase ends with something that runs and is tested. A phase adds to the code only what it needs. No dates and no
estimates. The design that spans phases is kept in the phase that builds it.

Planned layout of what later phases add (the files that exist are in AGENTS.md):

```text
src/world/    block.agc (ids 0 to 49, which may be created), level.agc (get, set, version), store.agc (the Store port)
src/app/      saver.agc (saves snapshots when the level changed)
src/storage/  storage.agc (facade), memory.agc (tests, and running without saving), file.agc (format, atomic write)
bench/        the benchmark program and its clients
```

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

## Phase 1: TCP connection and handshake (done)

Goal: ClassiCube connects, the two identification packets are exchanged, and the server ends the session with a
readable reason.

- Includes: the project skeleton (manifest, Makefile); the listener on a configurable address (default
  `127.0.0.1:25565`, port 0 for tests), which is `dock` (one task per connection; no listener of our own); the
  incremental frame reader (a packet may arrive in pieces or several at once); decoding of 0x00; encoding of 0x00,
  0x0e, 0x01; the checks of the version, of the name and of the handshake deadline; the connection limit.
- Leaves out: the level, other packets, players, chat.
- Packets: 0x00 both ways, 0x0e, 0x01.
- Automated: a TCP client on port 0 sends the 131-byte vector and gets the 131-byte reply with padded name and MOTD,
  then a disconnect; the same bytes sent one at a time give the same reply; a wrong version, an unknown id and an
  invalid name each get 0x0e with a reason; a silent connection is closed at the deadline (set to milliseconds in the
  test); the connection over the limit is closed (dock gives no reason); the listener and every task are gone after
  `stop`.
- Manual: ClassiCube, Direct Connect, `127.0.0.1:25565`, any name, empty mppass, shows the server's reason text.
- Risks: the last identification byte is 0x42 from ClassiCube and unused otherwise: it must be ignored, not
  rejected. Only version 7 is accepted (ClassiCube's own comment says version 5 sends 130 bytes).
- Done: the name rule is `[A-Za-z0-9_]{1,16}` (uniqueness comes with the roster, phase 3). The defaults are a
  handshake deadline of 10 seconds, 200 connections in total (no limit per address); the name is `minecraft-classic`.
  Phase 2 replaced the reason sent after a valid identification, "no world yet". ClassiCube 1.4.0 connected with
  these bytes (the check is under phase 2).
- Design: dock owns the listener, the sockets (closed once when the handler ends) and the live connections
  (`max_connections`, `Dock.stats`); the handler and its helper task use a socket only through `Dock.recv`, `Dock.send`
  and `Dock.close`. A client's rate buckets belong to its connection task.

## Phase 2: generate and send a flat world (done)

Goal: the client loads a flat level and stands on it.

- Includes: the `world` context (blocks, level, flat generator, default 256 x 64 x 256); the level stream (length
  prefix, gzip, chunks of 1024 bytes, percent); the sequence 0x02, 0x03 repeated, 0x04, then the spawn of the player
  itself (0x07 with id 255 at the spawn point); a ping every few seconds so the client never hits its 30 seconds; an
  idle limit for a client that sends nothing after the handshake; framing of 0x05, 0x08 and 0x0d so the stream stays
  in step (their content is ignored for now, and not decoded).
- Leaves out: any effect of what the client sends; other players.
- Packets: 0x02, 0x03, 0x04, 0x07, 0x01; 0x05, 0x08, 0x0d framed only.
- Automated: a client reads packets to 0x04, joins the chunk data by the length fields, gunzips it and checks the
  prefix equals width * height * length, the ground rows, the air above, the dimensions of 0x04, that every chunk
  packet is 1028 bytes and that the percent never decreases. Compressed bytes are not compared (they depend on the
  zlib build). Unit: the block index, with fixed vectors for corners.
- Manual: the level appears, the loading bar fills, the player stands on the ground without falling, and stays
  connected for a minute without moving.
- Risks: one-shot `Zlib.gzip` refuses input over 1 MiB and the level is 4 MiB, so the stream goes through the
  `Lazy` gzip (checked). Compression happens once per join: a join storm repeats it.
- Design: `Bytes` is immutable, so one set in a flat 4 MiB array copies 4 MiB. The level is rows of one `(y, z)` pair
  (256 bytes) in a `Map[Int, Bytes]`: 100,000 sets took about 0.27 s and joining the rows into wire order about 9 ms.
  A native mutable buffer was faster per set but needs a copy to snapshot and makes readers race the writer; it stays
  an experiment for phase 8. The level is an immutable value, so a snapshot costs nothing and nobody changes it under
  a reader.
- Done: the default level is 256 x 64 x 256 (each side at most 256), grass at y 31, three layers of dirt under it,
  stone below, the spawn at the middle on the grass, the eye at 51 units above the block. A ping every 5 seconds (at
  most 25 s, under the 30 s of ClassiCube) and an idle limit of 60 seconds, both options; a client that sends 0x00
  again or an unknown id is closed with a reason. The level is made once at start and shared; each join compresses it
  again: one join took about 25 ms and 20 at once about 140 ms wall on 8 cores, and one at 256 x 256 x 256 (16 MiB)
  about 125 ms, so the compressed level is not cached. Whether to cache it per level version stays open for phase 4.
- Manual, done with ClassiCube 1.4.0: the level loads, the player stands at (128, 32, 128) and stays connected for
  about 50 seconds without moving.

## Phase 3: player movement (done)

Goal: the server follows one player's position.

- Includes: the `players` context (ids, names, pose); the room actor, the one owner of the roster and the level;
  validation of 0x08 (the id field is ignored, the connection's own id is used); a teleport back (0x08 to the
  player) when a pose is outside the allowed bounds; a limit on packets per second.
- Design: the room actor owns the level and the roster. Why both: a join must read the level and register for later
  changes in one step, and one mailbox gives that order for free; two actors would need a protocol between them.
  Others reach them by messages; `snapshot` returns a value. A connection casts its pose into the room and goes on; a
  full room mailbox drops the move (poses are soft state), never blocks the reader. The room does O(1) work per move.
  Rates: one token bucket per connection (owned by the connection task, the clock passed in) for all its packets.
- Leaves out: showing the player to anyone else.
- Packets: 0x08 from the client; 0x08 teleport to the client.
- Automated: through the in-process room handle, a join gives the id, the level and the spawn, a name in use is
  refused, a leave frees the name and the id once, a move replaces the pose and a room that is gone does not take one;
  over real TCP, a second connection with the same name in another case is refused and the name is free after the
  first leaves abruptly, a pose far outside gets the teleport to the spawn (after the room has taken a valid one), a
  flood is a kick, and the server ends when the room does. Unit: the roster (127 players, reuse of ids, names by case,
  a late leave), the pose bounds at each edge, the bucket with an injected clock.
- Manual, with ClassiCube 1.4.0: done for walking and jumping (no correction from (128, 32, 128) to (132, 32, 106)),
  for a second client with the same name in another case, shown "name already in use", and for the edge: on a 16 x 16
  x 16 level the client itself stops at the edge (walking on for 15 s stays at (8, 8, 0)), so a player cannot walk
  into the void and the server's bounds matter only for flying far or for another client. To do: flying shows no
  rubber-banding.
- Risks: ClassiCube sends a position every tick even when idle, so equal poses are dropped by the connection without
  a message to the room. A client that reconnects in the milliseconds before the leave of its old connection reaches
  the room is refused as "name already in use".
- Done: a pose may be up to 128 blocks outside the level on any side, above and below included, in wire units
  (-4096 to (side + 128) * 32; at most 12,288 with a side of 256, inside the shorts of the wire). Beyond that the
  answer is a teleport to the spawn, not to the last good pose, so a player who falls into the void cannot loop; the
  room takes the spawn as the pose too. One bucket per connection counts every frame, equal poses included:
  `--packet-rate` 100 a second by default with a burst of as many, five times what ClassiCube sends in poses (20 a
  second) with room for edits and chat; an empty bucket is a kick ("too many packets"), with no warning step and no
  separate buckets for edits and chat, so phases 4 and 6 add no rate of their own. Names are unique ignoring case. The
  roster entry belongs to dock's connection id: `Dock.on_close` sends the leave, which covers a normal end, a kick, a
  crash of the handler and `Dock.stop`, and a late or repeated leave never frees a newer player of the same name or
  id. `Dock.watch` ends the server with an error when the room ends. The clock is `Time.monotonic_ms`, passed from
  `main` to `Net.start`.

## Phase 4: place and break blocks (done)

Goal: the client edits the level and the server has the last word.

- Includes: 0x05 handling in the room: bounds, mode (0 or 1), block id (1 to 49 to create; destroy always makes air;
  the block field is ignored for destroy; layer y=0 cannot be broken); the server answers the sender with 0x06 holding
  the real block, which also reverts a refused edit on the client; edits count in the packet bucket of phase 3. A
  refused edit is answered with the real block, a refused pose with a teleport.
- Leaves out: telling other players.
- Packets: 0x05 from the client; 0x06 to the sender.
- Automated: a place is confirmed by 0x06; a second connection joining later receives it in its level; out of range,
  mode 2 and block 200 are refused and answered with the unchanged block. Unit:
  `World.set_block` cases with fixed vectors.
- Manual: placing and breaking work, a block placed on the bottom layer or outside the level is put back.
- Risks: the client applies an edit before the server answers, so a refusal must always be answered.
- Decided: blocks 1 to 49 may be created and that layer y=0 cannot be broken.
- Done: `World.apply` assumes a position inside the level (the room checked it) and returns the same level when the
  edit is refused: y=0 (neither broken nor built on), mode other than 0 or 1, block outside 1 to 49 to create; a destroy makes air and ignores the block; placing over a block
  is allowed. At join the connection gives the room a function that sends bytes to its client, and the room answers
  an edit through it with 0x06 holding the block that is really there, for an accepted and a refused edit alike; an
  edit outside the level has no block to answer and is ignored. The next phase broadcasts through the same function.
  The cast of an edit waits for a place in the inbox (5 seconds): a room that does not take it is a kick "server busy",
  so an edit is never dropped silently. A later join gets the edited level, since the welcome holds the level of the
  room. Edits only cost a token of the packet bucket. 100,000 edits through the room on the default level, each
  answered with 0x06, took about 0.5 s. The compressed level is still not cached.
- Manual, done with ClassiCube 1.4.0: breaking a block and placing a stone both stay on the screen, and a second
  player who joins after the first left sees the hole and the stone. To do by hand: an edit of the bottom layer is put
  back.

## Phase 5: multiplayer and broadcast (done)

Goal: several players see each other and the same level.

- Includes: a join that is consistent (below); spawn (0x07) and despawn (0x0c) of the other players, which have their
  roster id 0 to 126 (255 stays the player itself); block changes (0x06) to everyone; movement of the others as the
  absolute 0x08, collected per tick; removal of a slow or closed client; the player limit. The outbox, the writer and
  the socket are `dock`'s (`Dock.send`): the room keeps one send function per connection and writes no outbox of our
  own.
- Design, join: `join` is one room call that registers the connection and returns the level snapshot and the id. The
  player is then loading: nothing from the room may reach it until the connection has handed the level to dock's outbox
  (compression and the write run in the connection's task, off the room) and cast `ready`, which is never lost, as an
  edit. The room keeps the block changes of a loading player, in order. On `ready` it sends the notice of the arrival
  (phase 6), the kept changes, then a 0x07 for each other player that is ready, at its current pose, in one
  `Dock.send`, and sends the 0x07 of this player and the notice to the others that are ready. Poses are not kept for a
  loading player. A player that leaves while loading was never shown, so nobody gets its despawn. The room is one
  actor, so a despawn goes out before the spawn that reuses its id. Which packets go to whom is `app/crowd.agc`: pure,
  with the roster, the loading players and the movers, and it returns deliveries (bytes for a connection); the room
  only sends them. A broadcast is encoded once and the same bytes go to everyone.
- Design, block changes: an edit that changes a block is sent as 0x06 to every ready player, the sender included, and
  kept for the loading ones. An edit that does not (refused, or the same block over itself) is answered to the sender
  only, as in phase 4 (kept for it while it loads).
- Design, movement: only the absolute 0x08, never 0x09, 0x0a or 0x0b. It is 10 bytes against 7 at most for the
  smallest delta, but ClassiCube smooths an absolute position of another player already (`Protocol.c`, see the wire
  facts), no baseline has to be kept per mover (a delta needs the pose each recipient has, and a lost or reordered
  one drifts), and a joining player is placed by the 0x07 from the current pose. This replaces the smallest packet
  that fits. The poses are collected in the room and sent every 50 ms (`tick_ms` of `Config`, an actor timeout of
  kind Deadline, so no timer task and nothing in the inbox): each ready player gets one send with the latest pose of
  each other player that moved since the last tick, and none when nobody moved. Nobody gets its own pose back. The y is
  relayed as the client sent it (see the wire facts).
- Slow client: dock's outbox has one cap in bytes (`max_outbox_bytes`, 8 MiB by default, not an option here), counted
  per connection, not per message. A client that does not read is dropped (its socket closed) once more than the cap
  waits, and a write that takes 5 seconds closes the socket; memory per client is bounded by the cap. The room ignores
  a failed send and adds nothing of its own: `Dock.on_close` sends the leave, which despawns the player for the rest;
  the abrupt close of the multiplayer test covers that path. The drop itself is dock's behaviour and is not tested
  here: the system takes about a megabyte for a client that does not read before dock's writer blocks, so a test needs
  about 100,000 edits. It was checked by hand: 5 clients that never read were dropped with the default cap, and the
  edits of the others took 2 ms at most. A crash of the room fails the server: a restart would leave connections that
  believe they are in a room that is gone. Rejected: a supervisor that restarts the room.
- Leaves out: chat.
- Packets: 0x07, 0x0c, 0x06, 0x08.
- Automated: unit tests of the crowd (loading and ready, the order of what was kept, a leave while loading, a reused
  id, a refused edit, a tick with none, one and several movers, nobody gets its own pose, no pose for a player that
  loads) and of the room; over real TCP, two clients see each other spawn, move and leave (and the freed id is reused),
  a block changed by A reaches B once and a refused edit only A; B joins while A builds without pause, applies the
  0x06 it receives to the level it got, and ends equal to the level of the room (the consistent join test: A starts
  after the room has B, so B gets changes after its level whatever the timing, and the test asserts it).
- Manual, done with two ClassiCube 1.4.0 clients: each appears to the other, walks on the ground with its name over
  it, looks around, places a block that the other sees, and disappears when it leaves.
- Risks: the room keeps what a loading player must get, without a bound, until the connection says `ready` or the
  connection ends (`on_close` drops the entry): the time is the compression of the level, 25 ms by default. With a
  `--packet-rate` raised far above the default, a full inbox drops poses, and a client that does not repeat them is
  shown at its old pose.
- Done: a pose is shown 50 ms later at most. 100 clients that each sent 20 poses a second for 10 seconds were all kept,
  none dropped; the room's inbox was empty in all samples of 100 ms but three, and a call to the room took 2 ms at most
  (352 ms during the join storm of 100 level compressions); the server used about 0.3 core while they moved,
  and 480 to 700 MB after the 100 joins (each builds a 4 MiB level), flat afterwards. Phase 8 measures it properly. The
  cap of 8 MiB holds the default level (4 MiB, even if it did not compress) and what comes meanwhile, so there is no
  larger limit during the download: one cap for everybody.
- Open: whether the room has to be split if a join storm blocks it (phase 8); immediate fan-out against collecting per
  tick (phase 8 compares them).

## Phase 6: chat (done)

Goal: players talk to each other.

- Includes: 0x0d from the client; the text of a message cleaned; lines of at most 64 characters, long text split;
  a broadcast with the sender's id; notices for a join and a leave with id 255; messages count in the packet bucket of
  phase 3.
- Design: chat is a module of `players` (`chat.agc`), not a context: no state, two small functions. It becomes a
  context with commands, channels or history. The room holds no chat state: `Crowds.say` turns a message into
  deliveries.
- Leaves out: commands, private messages, history.
- Packets: 0x0d both ways.
- Decided: a line is `Name: text` as 0x0d with the sender's roster id, to every ready player, the sender included. A
  loading player misses it: chat is not kept for it. `&` colour codes are stripped from client chat (ClassiCube sends a
  typed `&c` as `%c`, which is ordinary text here, as in "100% de"): each `&` goes with the hex digit after it, in one
  pass, so `&c`, `&&cc` and a lone `&` leave no `&`; the text is then trimmed and an empty one sends nothing. A byte of
  a message that is not printable ASCII becomes `?` and the player is not kicked: a ClassiCube player who types an
  accent must not lose the connection (this replaces "are refused"; names keep the strict rule). A line over 64
  characters is cut in pieces of 64 bytes, in order, with no word wrapping and no prefix on the later ones; they go in
  one send. Notices use id 255, which the client paints yellow itself, so no `&e` of ours: `Name joined` goes to every
  ready player, the new one included, when it is ready, and `Name left` to the others when a player that was shown
  leaves. The unused byte of the client's 0x0d is ignored and a text starting with `/` is plain text. A message is cast
  like an edit: never lost, and a room that does not take it is "server busy". It costs a token of the packet bucket as
  every frame, with no other limit. The text of a message is not logged.
- Automated: unit tests of the text rule (colour codes, `&&cc`, a lone `&`, only spaces, the bytes that become `?`),
  of the split (64, 65 and the longest case), of the decoder and of the crowd (who gets a line and a notice: the
  loading, the sender, a player never shown); over real TCP, A says "hello" and B receives the 66 bytes written by
  hand, and a byte above 0x7E arrives as `?` with the sender still connected. The functional helpers now read the
  notice of the player's own arrival.
- Manual, done with two ClassiCube 1.4.0 clients: messages show with names in both directions, and `Alex left` shows
  in yellow. To do by hand: a typed accent shows as `?` (the bytes it sends are not verified), and a message that
  starts with `/` is shown as text.
- Risks: a client that writes accents in another encoding shows `?` for each byte of it.
- Done: the decoder of the client's packets is cut to what the server uses (`decode_identification`, `decode_edit`,
  `decode_pose`, `decode_chat`); the one-for-all `decode_client` and the client packet enum moved to the test support,
  where the vectors and the round trips use them.

## Phase 7: world persistence

Goal: the level survives a restart.

- Includes: the `Store` port with the memory and file adapters; the file format (header, then the blocks, gzip);
  loading at start (refusing a corrupt file, never overwriting it); autosave when the level changed; save on
  shutdown after the room stopped; atomic replace; the signal handling in `main`.
- Design: `Store` is a struct of load and save functions in `world`, with the adapters in `storage`; it has no rules of
  its own, so it is not a context. The saver task owns the file and takes the immutable snapshot, so a 4 MiB write
  never runs in the room. Saving writes a temporary file, syncs it and renames it over the old one with `Path.replace`,
  so a crash leaves the old file or the new one. Shutdown (a signal from `System.subscribe`): the room sends a
  disconnect packet to every client; `Dock.stop` stops accepting, writes what is queued within its `grace_ms` and
  closes the sockets; `Actor.stop` lets the room finish its inbox; the saver saves the last snapshot; the process
  exits. The same path runs in tests through `stop`.
- Leaves out: several worlds, backups, import of other formats.
- Automated: the level round trip through both adapters; a server stopped and started again over the same folder
  serves an edited block; a store that fails leaves the previous file intact and the server running; a corrupt file
  stops the start with a message; stop saves once and disconnects the players with a reason.
- Manual: place a block, stop the server with Ctrl-C, start it, join: the block is there.
- Risks: a 4 MiB write must never run inside the room, so saving takes the immutable snapshot and writes elsewhere.
- Open: our own format or ClassicWorld (NBT, which other tools read); keeping the previous file; the autosave period.

## Phase 8: concurrency benchmarks

Goal: measure what the design claims, and report it with the machine and the Agentica version.

- Includes: a `bench/` program with synthetic clients over real TCP; scenarios: join storm, 100 clients moving at 20
  packets a second, block edit rate, one stalled client among many, 100 idle clients, `--schedulers 1` against the
  default; metrics: latency from send to receive at another client (median, p99), room inbox depth, memory,
  CPU. Both fan-out designs of phase 5, and the position store inside the room against a shared `ATS` table.
- Leaves out: targets promised in advance; comparison with other servers.
- Automated: `make bench-smoke` (10 clients, no numbers asserted) runs in `make test`; `make bench` does not and prints
  a table. Neither target exists yet.
- Manual: one real ClassiCube client stays smooth beside 100 synthetic ones.
- Risks: the generator and the server share the machine and the VM, so results are relative.
- Open: the targets, set after the first run; whether the room has to be split (by region) if it saturates.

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
