# Roadmap

The phases of the first version (Minecraft Classic 0.30, protocol version 7), in order. Done so far: the skeleton, the
CI, the codec of the `protocol` context and phase 1 (the server and the handshake). The codec of all the phases,
every packet of the table below, landed whole in the first pull request. What the project is:
[README.md](README.md). How it is built and the rules for agents: [AGENTS.md](AGENTS.md).

Each phase ends with something that runs and is tested. A phase adds to the code only what it needs; the tree in
AGENTS.md is the target, not a list of files to create at once. No dates and no estimates.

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
- Block ids of the original Classic are 0 to 49 (`BLOCK_MAX_ORIGINAL` in ClassiCube's `BlockID.h`).
- ClassiCube sends one position packet per physics tick once it has received a first position, also when idle. It
  puts 0x42 in the last byte of the identification when its CPE support is on. It starts the CPE exchange only after
  the server's `ExtInfo`, so a server that never sends one stays on plain Classic (`CPE_SendCpeExtInfoReply`). It
  disconnects after 30 seconds without data from the server (`src/Server.c`), so the server must ping.

Where the sources disagree:

- Strings: the Minecraft Wiki says US-ASCII; the wiki.vg rendering says UTF-8. The first version sends and accepts
  printable ASCII (0x20 to 0x7E) only. How ClassiCube encodes other characters on the wire is not verified.
- Block order: the Minecraft Wiki does not say; the wiki.vg rendering and ClassiCube agree (x fastest, then z, then y).
- Chat sender id: the Minecraft Wiki says ids of 127 or more get a yellow prefix; ClassiCube without CPE does this
  only for 255. Players get ids 0 to 126 and server notices use 255, which satisfies both.
- Self id: the wiki.vg rendering says some clients accept any negative id. The server uses 255 only.
- Angles: the Minecraft Wiki says a byte value of 255 is 360 degrees; ClassiCube divides the circle in 256 steps.
  The server keeps the byte it receives and never converts, so the difference does not matter.
- Last chunk: the wiki.vg rendering says to strip trailing zeros; the length field is exact, and ClassiCube uses it.

## Phase 1: TCP connection and handshake

Goal: ClassiCube connects, the two identification packets are exchanged, and the server ends the session with a
readable reason.

- Includes: the project skeleton (manifest, Makefile with `check`, `fmt-check`, `test`, `coupling`); the listener on a
  configurable address (default `127.0.0.1:25565`, port 0 for tests); one task per connection; the incremental frame
  reader (a packet may arrive in pieces or several at once); decoding of 0x00; encoding of 0x00, 0x0e, 0x01; the
  checks of the version, of the name and of the handshake deadline; the connection limit.
- Leaves out: the level, other packets, players, chat.
- Packets: 0x00 both ways, 0x0e, 0x01.
- Automated: a TCP client on port 0 sends the 131-byte vector and gets the 131-byte reply with padded name and MOTD,
  then a disconnect; the same bytes sent one at a time give the same reply; a wrong version, an unknown id and an
  invalid name each get 0x0e with a reason; a silent connection is closed at the deadline (set to milliseconds in the
  test); the connection over the limit is closed (dock gives no reason); the listener and
  every task are gone after `stop`.
- Manual: ClassiCube, Direct Connect, `127.0.0.1:25565`, any name, empty mppass, shows the server's reason text.
- Risks: the last identification byte is 0x42 from ClassiCube and unused otherwise: it must be ignored, not
  rejected. Only version 7 is accepted (ClassiCube's own comment says version 5 sends 130 bytes).
- Open: the name rule (letters, digits and `_`, 1 to 16, unique ignoring case, is the proposal; is `.` allowed?);
  the server name and MOTD; the default limits (handshake deadline, connections in total).
- Done: the name rule is `[A-Za-z0-9_]{1,16}` (uniqueness comes with the roster, phase 3). The defaults are a
  handshake deadline of 10 seconds, 200 connections in total (no limit per address); the name is `minecraft-classic`.
  The reason sent after a valid identification is "no world yet". The manual check with ClassiCube is not done.

## Phase 2: generate and send a flat world

Goal: the client loads a flat level and stands on it.

- Includes: the `world` context (blocks, level, flat generator, default 256 x 64 x 256); the level stream (length
  prefix, gzip, chunks of 1024 bytes, percent); the sequence 0x02, 0x03 repeated, 0x04, then the spawn of the
  player itself (0x07 with id 255 at the spawn point); a ping every few seconds so the client never hits its 30
  seconds; decoding of 0x05, 0x08 and 0x0d so the stream stays in step (their content is ignored for now).
- Leaves out: any effect of what the client sends; other players.
- Packets: 0x02, 0x03, 0x04, 0x07, 0x01; 0x05, 0x08, 0x0d decoded only.
- Automated: a client reads packets to 0x04, joins the chunk data by the length fields, gunzips it and checks the
  prefix equals width * height * length, the ground rows, the air above, the dimensions of 0x04, that every chunk
  packet is 1028 bytes and that the percent never decreases. Compressed bytes are not compared (they depend on the
  zlib build). Unit: the block index, with fixed vectors for corners.
- Manual: the level appears, the loading bar fills, the player stands on the ground without falling, and stays
  connected for a minute without moving.
- Risks: one-shot `Zlib.gzip` refuses input over 1 MiB and the level is 4 MiB, so the stream goes through the
  `Lazy` gzip (checked). Compression happens once per join: a join storm repeats it.
- Open: default dimensions and layer depths; whether to cache the compressed level per level version.

## Phase 3: player movement

Goal: the server follows one player's position.

- Includes: the `players` context (ids, names, pose); the room actor, the one owner of the roster and the level;
  validation of 0x08 (the id field is ignored, the connection's own id is used); a teleport back (0x08 to the
  player) when a pose is outside the allowed bounds; a limit on position packets per second.
- Leaves out: showing the player to anyone else.
- Packets: 0x08 from the client; 0x08 teleport to the client.
- Automated: through the in-process room handle, valid poses are stored and read back; a pose far outside the level
  stays unchanged and gets a teleport to the last good one; an invalid id field is ignored; a flood of 0x08 ends in
  a disconnect. Unit: pose bounds with fixed vectors, the limit with an injected clock.
- Manual: walking, jumping and flying in ClassiCube show no rubber-banding; walking off the edge is handled by the
  chosen bounds policy.
- Risks: ClassiCube sends a position every tick even when idle, so equal poses must be cheap to detect and drop.
- Open: bounds policy (strict level box, or a margin around it); the position packet limit.

## Phase 4: place and break blocks

Goal: the client edits the level and the server has the last word.

- Includes: 0x05 handling in the room: bounds, mode, block id (1 to 49 to create; destroy always makes air; the
  block field is ignored for destroy); the server answers the sender with 0x06 holding the real block, which also
  reverts a refused edit on the client; a limit on edits per second.
- Leaves out: telling other players.
- Packets: 0x05 from the client; 0x06 to the sender.
- Automated: a place is confirmed by 0x06; a second connection joining later receives it in its level; out of range,
  mode 2 and block 200 are refused and answered with the unchanged block; an edit flood is a disconnect. Unit:
  `World.set_block` cases with fixed vectors.
- Manual: placing and breaking work, a block placed on the bottom layer or outside the level is put back.
- Risks: the client applies an edit before the server answers, so a refusal must always be answered.
- Open: which ids a client may create (all of 1 to 49, or the ones in its inventory); whether the lowest layer can be
  broken.

## Phase 5: multiplayer and broadcast

Goal: several players see each other and the same level.

- Includes: join as one room call that registers the player's outbox and returns the level snapshot, the roster and
  the id; spawn (0x07) and despawn (0x0c) broadcasts; block changes (0x06) to everyone; movement as the smallest
  packet that fits (0x09, 0x0a, 0x0b or absolute 0x08), collected per tick; the bounded outbox and the writer task;
  removal of a slow or closed client; ids 0 to 126 and the player limit.
- Leaves out: chat.
- Packets: 0x07, 0x0c, 0x06, 0x08, 0x09, 0x0a, 0x0b.
- Automated: two clients see each other spawn, move and leave, also on an abrupt close; a block changed by A reaches
  B once; B joins while A edits without pause, then applies the updates it receives to its level and ends equal to
  the room's snapshot (the consistent join test); a client that never reads, with a tiny outbox set by option, is
  removed and the others see no delay; 20 clients join and move at once with no packet lost or repeated.
- Manual: two ClassiCube windows with two names see each other walk and build.
- Risks: a delta packet needs the pose the recipients already have, so the baseline is kept per mover; a reused id
  must not let a despawn arrive after the next spawn; a joining client's outbox fills while it still downloads the
  level, so on a slow link the slow-client rule could remove it before it plays.
- Open: how a joining client is kept through the download (a larger limit until the level is sent, or only block
  changes queued and poses sent fresh at the end); the tick period; immediate fan-out against collecting per tick
  (phase 8 compares them); what a full outbox does exactly (proposal: remove the player and close).

## Phase 6: chat

Goal: players talk to each other.

- Includes: 0x0d from the client; cleaning of the text (printable ASCII); lines of at most 64 characters, long text
  split; broadcast with the sender's id; notices for join and leave with id 255; a limit on messages per second.
- Leaves out: commands, private messages, history.
- Packets: 0x0d both ways.
- Automated: A says "hello" and B receives the 66-byte packet with `A: hello` padded; a long message arrives as
  several packets in order; bytes below 0x20 and above 0x7E are refused; a flood gets a warning, then a disconnect.
  Unit: the splitting with fixed vectors.
- Manual: messages show with names; join and leave notices are yellow; a message starting with `/` is treated as
  text.
- Risks: `&` colour codes in client text.
- Open: allow, strip or escape `&` codes from clients; the line format.

## Phase 7: world persistence

Goal: the level survives a restart.

- Includes: the `Store` port with the memory and file adapters; the file format (header, then the blocks, gzip);
  loading at start (refusing a corrupt file, never overwriting it); autosave when the level changed; save on
  shutdown after the room stopped; atomic replace; the signal handling in `main`.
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
- Automated: `make bench-smoke` (10 clients, no numbers asserted) runs in `make test`; `make bench` prints a table.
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
- Block physics, commands and operators (user type 0x64), several worlds, a configuration file, metrics, IPv6,
  other level formats.
