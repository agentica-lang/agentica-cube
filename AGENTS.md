# minecraft-classic

A Minecraft Classic 0.30 server (protocol 7) in Agentica. What it is and its scope: [README.md](README.md). The phases,
the wire facts and the packet table: [ROADMAP.md](ROADMAP.md).

## Status

Implemented: the project skeleton (manifest, Makefile, CI on the organisation's runner, the coverage gate in
`scripts/`), the `protocol` context without `movement.agc` and `level_stream.agc`, and phase 1: `config.agc`,
`main.agc`, the name rule of `players`, `admission.agc` of `app`, and `net` without the writer and the bucket. A client
connects, identifies and is disconnected with "no world yet". The manual check with ClassiCube is not done. Everything
else is a plan: `world`, `storage`, the rest of `players`, `app` and `net`, the `movement` and `level_stream` modules,
and what is marked (planned) below. Do not describe a plan as existing. When a phase lands, remove the mark from what
it made, in the same change.

## Map

Folders and files marked (planned) do not exist yet.

```text
agentica.toml        manifest: name, the Agentica version, the package `dock`, [style] max_line_width 119 and
                     blank_line_after_end
agentica.lock        the exact commit and hash of the packages; deps/ (ignored by git) is made by `make install`
main.agc             the composition root: config, server, signals (store and room: planned); the only file that sees
                     all parts
Makefile             check, fmt-check, test, coverage, coupling, run (bench: planned)
.github/workflows/ci.yml  coupling, check, fmt-check and coverage on the runner [self-hosted, agentica-lang]
CHANGELOG.md         (planned) added with the first release, not before
scripts/             tools written in Agentica: coverage.agc (the gate), coverage_gate.agc and its tests
src/config.agc       command-line options into one typed Config with every limit; no I/O (environment: not used)
src/protocol/        context: the Classic wire format, pure, imports nothing of src
  protocol.agc         the facade: what other folders may import
  packets.agc          the packet records and the two enums (client packets, server packets)
  text.agc             64-byte space-padded strings and the printable-ASCII rule
  numbers.agc          the integers of the wire: shorts and bytes, read and written (fixed point is planned)
  frame.agc            client packet sizes by id and the incremental reader over a byte buffer
  decode.agc, encode.agc  bytes to client packet, server packet to bytes
  movement.agc         (planned) the smallest packet for a pose change (0x09, 0x0a, 0x0b or 0x08)
  level_stream.agc     (planned) block bytes to length prefix, gzip and chunks of 1024
src/world/           (planned) context: blocks and the level, pure
  world.agc            facade
  block.agc            ids 0 to 49 and which a player may create
  level.agc            Level: dimensions and rows of blocks; get, set, flat bytes, version
  flat.agc             the flat generator and the spawn point
  store.agc            the Store port: a struct of load and save functions
src/players/         context: who is online, pure (roster, pose and chat: planned)
  players.agc          facade
  name.agc             the name rule
  roster.agc           (planned) ids 0 to 126, join, leave, lookup
  pose.agc             (planned) position and orientation, bounds, "did it change"
  chat.agc             (planned) cleaning and splitting of text into lines of 64
src/app/             use cases; the only run-time owner of the level and the roster (the room: planned)
  app.agc              facade
  admission.agc        who may join: the version and the name of an identification
  room.agc             (planned) the room actor: join, leave, move, set_block, say, snapshot, tick
  outbox.agc           (planned) a bounded channel per client and send-or-fail without waiting
  saver.agc            (planned) the task that saves snapshots when the level changed
src/net/             driving adapter: TCP (writer and bucket: planned)
  net.agc              facade: start, stop and wait of the server, and its type
  server.agc           starts dock (accept loop, one task per client, outbox and writer) with our handler
  connection.agc       the handler, one client: handshake, then (planned) read and dispatch to the room
  bucket.agc           (planned) token bucket (pure, takes the clock): packet, edit and chat rates
src/storage/         (planned) driven adapter: the Store port filled
  storage.agc          facade
  memory.agc           a store in memory, for tests and for running without saving
  file.agc             the file format and the atomic write
tests/               mirrors src/ and the roles of tests
  unit/<context>/      *_test.agc of the pure logic: many cases, fixed byte vectors
  functional/          a few tests over a real TCP client, one per key behaviour
  support/             hex.agc (vectors as hex), vectors.agc (packets with their bytes), wire.agc (the client side of
                       the wire: client packets to bytes, server packets from bytes); client.agc (a real TCP client
                       and the server on port 0)
bench/               (planned) the benchmark program and its clients (phase 8)
```

## Architecture

Hexagonal inside bounded contexts. The three contexts are pure: no sockets, files, tasks, clock or randomness. `app`
turns them into a running room. The adapters hold all I/O.

| Context | Owns (state and rules) | Changes when |
| --- | --- | --- |
| protocol | the byte layout of every packet, framing, level stream, deltas | the wire format or a CPE phase |
| world | blocks, the level and its edit rules, generation, the Store port | the game rules or the file format |
| players | roster and ids, names, poses, chat text rules | who may join, move, speak |

Boundaries, and what was rejected:

- `protocol` knows no game rule and `world` and `players` know no packet. `net` translates between them in a few
  lines. Rejected: packets that carry domain types, which make every wire change a domain change.
- Chat is a module of `players`, not a context: it has no state and two small functions. It becomes a context when it
  gets commands, channels or history.
- Persistence is a port in `world` plus the `storage` adapter, not a context: it has no rules of its own, and the one
  thing that varies is where bytes go (file or memory, which tests need). Rejected: a `persistence` context that
  would hold one file.
- There is no `session` context. Connection state is a task's local variables; the shared part is the roster.
- Ports only where something varies: the `Store` (two adapters) and the clock (a function passed in, so tests set
  time). TCP is not behind a port: nothing else will speak this protocol, and tests use real sockets. A `Store` is a
  struct of functions, as the `agentica-programming` skill says.
- `app` imports `protocol` so the room encodes a broadcast once and sends the same bytes to everyone. Rejected: the
  room sending domain events and each writer encoding them, which repeats the work for every recipient. This is the
  one place where the application knows the wire; a second wire format would change it.

### Dependency rule (`make coupling`)

```text
protocol, world, players    import nothing from src (only std/)
config                      imports nothing from src
app                         imports protocol, world, players
net                         imports app, protocol, config, and the package dock (only net imports it)
storage                     imports world
main.agc, tests/            may import everything
```

- A folder imports another only through its facade: `import World from "../world/world"`, never `../world/level`.
  A facade re-exports with `export`. Agentica has no folder privacy (only `private` inside a file), so `make
  coupling` enforces this with `rg -P` searches in the Makefile, each of which must find nothing: a cross-folder
  import that is not the facade, an import out of `src`, a pure folder importing a sibling, `config.agc` importing
  anything but `std/`, and `app`, `net` and `storage` importing a folder outside their row, and the package dock
  imported outside `src/net`. `config` is a leaf with no import from `src`, so `net` may import it: a copy of its
  struct for `net` would repeat every field.
- I/O stays at the edge: `TCP` only in `src/net` and `bench/`; `File`, `Dir`, `Path` only in `src/storage` and
  `bench/`; `Actor`, `Channel`, `Task` and `ATS` only in `src/app`, `src/net` and `main.agc`; `Time.now_ms` only in
  `main.agc`. `make coupling` greps for these names.
- The rules and the checks change in the same change.

## Who owns what at run time (the room, the outbox and the file are planned)

| State | Context | Owner while running | Others reach it by |
| --- | --- | --- | --- |
| the level | world | the room actor | messages; `snapshot` returns a value |
| roster, ids, poses | players | the room actor | messages |
| each client's outbox | app | its writer task (reads); room (sends) | `Channel.send` with timeout 0 |
| a socket | dock | dock, which closes it once when the handler ends | the handler and its helper task, through `Dock.recv`, `Dock.send` and `Dock.close` |
| a client's rate buckets | net | the connection task | none |
| the live connections and their limit | dock | dock's accept loop (`max_connections`; one over it is closed without a reason) | `Dock.stats` |
| the file on disk | storage | the saver task | none |

Why the room owns both the level and the roster: a join must read the level and register for later changes in one
step, and one mailbox gives that order for free. Two actors would need a protocol between them. The level is an
immutable value, so a snapshot costs nothing to take and nobody can change it under a reader.

### Concurrency rules (the writer, the room and the saver are planned)

- Built: dock owns the listener and the sockets, and runs our handler (`connection.agc`) in one task per client. Writes
  go through `Dock.send`, dock's outbox, never to the socket. The whole identification has one deadline: a helper task
  reads it with `Dock.recv` and the handler waits for it with `Task.await(task, deadline_ms)`, so the pace of the
  bytes cannot extend it, and cancels the helper when time is up. A failure of the socket ends the session with a log
  line and no reason packet; only a refusal worded by our code is sent. `Dock.stop` ends the handlers and their
  helpers; `Dock.wait` makes `main` end when the server ends.
- Per client two tasks: the connection task (reads, parses, calls the room) and the writer task (drains the outbox).
  The socket's read and write sides do not block each other. The writer is started with `Task.spawn_link` and, when
  it ends, cancels the connection task, so neither is left behind. A crash of the room fails the server: restart
  would leave connections that believe they are in a room that is gone. Rejected: a supervisor that restarts the
  room.
- Moves do not wait for each other: a connection casts its pose into the room and goes on; a full room mailbox
  drops the move (poses are soft state), never blocks the reader. The room does O(1) work per move, and at each tick
  builds one packet batch per recipient and sends it to that recipient's outbox with timeout 0.
- Slow client: the outbox is bounded. When a send finds it full the room removes the player (despawn to the rest)
  and closes the outbox; the writer ends, the connection task is cancelled, the socket closes. The writer also gives
  every socket write a timeout, so a client that stops reading is dropped even with an empty outbox. Memory per
  client is bounded by the outbox capacity.
- Join: one room call registers the outbox and returns the snapshot, the roster and the id. The connection sends the
  level from the snapshot (compression and writes run in its own task, off the room), then the spawn packets, then
  starts the writer, which delivers what queued meanwhile, in order. No update is lost or repeated.
- Shutdown (a signal from `System.subscribe`): close the listener; the room sends a disconnect packet to every
  outbox; `Actor.stop` lets it finish its inbox; the saver saves the last snapshot; then the process exits. The same
  path runs in tests through `stop`. Saving writes a temporary file, syncs it and renames it over the old one with
  `Path.replace`, so a crash leaves the old file or the new one.

### Untrusted input (framing, handshake and connection limits are built; the rest is planned)

Every number here is a field of `Config`, not a constant in code; the defaults are decided in the phases of the
roadmap.

- Framing: a packet's length is fixed by its id, so no length from the wire sizes an allocation. An unknown id
  cannot be skipped and ends the connection. The pending buffer never exceeds one read plus one packet.
- Handshake: a deadline for the whole identification, then an idle limit. The version must be 7, the name must
  pass the rule, the key is ignored (and never logged). Connection limit in total (dock);
  players at most 127 (ids 0 to 126).
- Values: block coordinates are checked against the level, the mode is 0 or 1, the block id against the allowed set;
  a pose is bounded; the id field of 0x08 is ignored (identity is the connection's). Text is printable ASCII only.
  A refused edit is answered with the real block; a refused pose with a teleport.
- Rates: a token bucket per client for packets, edits and chat; over the limit is a warning once, then a disconnect.
- A disconnect always sends a reason packet when it can, and logs the reason with the id, never the key.

### Agentica facts that shaped this (checked on 0.45.2 in a throwaway)

- The layout works: `agentica.toml` and `main.agc` at the root, modules in `src/` folders imported by relative path,
  tests in `tests/` importing `../src/...`, run with `agentica test tests`. A facade re-exports with `export`.
- `Bytes` is immutable, so setting one block in a 4 MiB array copies 4 MiB. The level is rows of one `(y, z)` pair
  each (256 bytes), in a `Map[Int, Bytes]`: 100,000 sets took about 0.27 s on this machine, and joining the rows
  into the wire order took about 9 ms. A native mutable buffer was faster per set but needs a copy to snapshot and
  makes readers race the writer; it stays an experiment for phase 8.
- `Zlib.gzip` refuses input over 1 MiB; a level is 4 MiB, so the level goes through the `Lazy` `gzip` step.
- `Codec` and `Time` are reserved names and cannot be import aliases; so use `Packets`, `Wire` and the like.

## Tests

- Many unit tests, few functional. The pure logic (codec, framing, fixed point, names, level index, splitting) gets
  many unit tests in `tests/unit/<context>/`, edge cases and refusals included. Functional tests are few, one per key
  behaviour of a phase: they start the server on port 0 in the process and talk to it over a real TCP client
  (`tests/support/`). Hermetic: 127.0.0.1, no network, no keys, files only in a folder the test makes and removes.
- Line coverage of `src/` is at least 80%, enforced by `make coverage` in CI, which runs the tests once. A source file
  that no test loads counts as uncovered, never as absent. The gate is never lowered and no file is excluded to pass
  it.
- No sleeps. A test waits on an event: a receive with a timeout, a channel it closes, `Task.await`. A duration
  that a test needs short (handshake deadline, idle limit, autosave period, tick) is a `Config` field, and anything
  that reads the time takes it as a function.
- Fixed byte vectors, written by hand from the wire table and not from the encoder's output: one named case per
  vector (`tests/support/vectors.agc`). Every packet has a round trip test (decode of encode, and encode of decode)
  over the same vectors. Compressed bytes are never compared; decompress and compare the blocks.
- The handshake functional test sends hand-written bytes, not the project's encoder, so the codec cannot hide its
  own mistake.
- Do not test the standard library or an installed package. A test that starts a server stops it and leaves no
  task running.
- The consistent-join test and the slow-client test are required by phase 5. `make bench-smoke` runs in `make test`;
  `make bench` does not.

## Code rules

- Load the `agentica-programming` and `agentica-code-guidelines` skills before writing `.agc`. Search with `rg`, not
  `grep`. Lines are at most 119 characters; `agentica fmt --check` passes; `blank_line_after_end` is on.
- Comments are minimal: self-explaining code, a comment only for an algorithm that is not clear at first sight. A
  doc `##` only on public names that need one.
- Failures of outside input are `Result`; halting forms (`!`) for a bug. Validate a value once, where it enters, then
  trust it: the frame reader proves the id and size, the decoder only checks text, the encoder halts on a bad value.
  Values from the wire are `Int` until checked, and sized types (`Binary.write_u16_be`) appear only at the codec's
  edge.
- Name modules after the domain (`roster`, `level`), never `utils` or `helpers`.
- Helper scripts are written in Agentica, in `scripts/`, with their own unit tests; no Python or shell logic.
- Small pull requests, one phase step each, with its tests and its AGENTS or ROADMAP change. No attribution lines in
  commit messages. Never commit a key, a token or a world file.
- A user-visible change adds a line under `## [Unreleased]` of `CHANGELOG.md` once that file exists (with the first
  release).
- Do not copy code or text from the references (see the licences in README). Facts about the protocol are cited,
  not pasted.

## Commands

- `make coupling` (the dependency rule), `make check` (`coupling` first, then `agentica check main.agc src tests
  scripts`),
  `make fmt-check` (`agentica fmt --check`), `make test` (`agentica test tests scripts`), `make coverage` (the tests
  with `--coverage`, then `scripts/coverage.agc` fails under 80% of `src/` and prints the figure per file). They need
  `agentica` and `rg` with PCRE2 on PATH; `AGC=path` picks another Agentica binary.
- CI (`.github/workflows/ci.yml`) runs `coupling`, `check`, `fmt-check` and `coverage` on the organisation's runner
  (`runs-on: [self-hosted, agentica-lang]`, no GitHub-hosted runner), with the Agentica version of `agentica.toml`
  installed by `agentica-lang/setup-agentica`. The version is pinned in both places and changes in both together.
- `make install` (`agentica install`: the packages of `agentica.lock` into `deps/`) runs first, in CI too; `deps/` is
  not part of check, fmt or coverage.
- `make run`: the server on `127.0.0.1:25565`; options after `OPTS=`, such as `make run OPTS="--port 0"` (`--help`
  lists them). It stops cleanly on SIGINT and SIGTERM.
- Planned: `make bench` and `make bench-smoke`, phase 8.
