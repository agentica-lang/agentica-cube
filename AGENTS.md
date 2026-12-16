# agentica-cube

A ClassiCube server (Classic 0.30, protocol 7) in Agentica. What it is: [README.md](README.md). Why it is built this
way: [docs/design.md](docs/design.md). The packets and the wire facts: [docs/protocol.md](docs/protocol.md).

## Run

- Needs Agentica 0.45.2 (pinned in `agentica.toml`, in `.github/workflows/ci.yml`, and in the `Dockerfile` as
  `AGENTICA_VERSION` with the SHA-256 of its two archives, `AGENTICA_SHA256_AMD64` and `AGENTICA_SHA256_ARM64`, from
  the `SHA256SUMS` of the release; change all of them together; after a bump, re-check what Agentica's
  `native_build.agc` puts in the native key, because the stub compiler of the `Dockerfile` answers only `--version` and
  `-dumpmachine`), `make` and `rg` with PCRE2 on PATH, the system SQLite (`libsqlite3.so.0`) and a C compiler (Agentica
  builds `native/` the first time it runs and keeps the result); `AGC=path` makes `make` use another Agentica binary.
- `make install` (`agentica install`) fetches the packages of `agentica.lock` into `deps/` (ignored by git, not part of
  check, fmt or coverage). Run it first on a fresh clone; CI does too.
- `make run` starts the server on `127.0.0.1:25565`. Options go in `OPTS`: `make run OPTS="--help"` lists them
  (`--host`, `--port`, `--name`, `--motd`, `--handshake-ms`, `--max-connections`, `--width`, `--height`, `--length`,
  `--generator`, `--seed`, `--ping-ms`, `--idle-ms`, `--packet-rate`, `--world`, `--save-ms`); `make run OPTS="--port 0"` takes a free port.
  Ctrl-C or SIGTERM stops it.
- `docker compose up -d` runs the server from the `Dockerfile` (`docs/running.md`); the image builds `native/` ahead,
  so it has no compiler, and the CI job `docker` joins it with `.github/docker_handshake.py`. A new top-level file or
  folder that `main.agc` needs at runtime needs a `COPY` in the `Dockerfile` (today `main.agc`, `src/` and `native/`).
- The world is saved in `--world FILE` (`world.db`, ignored by git; `:memory:` saves nothing, so the benchmark and any
  run that must leave no file use it).
- `make bench` runs the benchmark of the server and prints a table (`OPTS` goes to it: `--help` lists `--smoke`,
  `--runs`, `--only`, `--generator`, `--profile`, `--folded`, and `--server`, `--server-path`, `--work`, `--dotnet` to
  run cserver or MCGalaxy instead, see [docs/benchmarks.md](docs/benchmarks.md)); it is not a test, and no number is compared with a target. Linux only:
  it reads `/proc`. `make bench-smoke` runs few players for a second and fails when a scenario does not finish or
  measures nothing; CI runs it. Run `make bench` alone on the machine: the server and the players share its cores.

## Tests and checks

- `make check`: the coupling rules, then `agentica check`. `make fmt-check`: `agentica fmt --check`. `make test`:
  `agentica test tests scripts`. `make coupling`: the dependency rule alone. `make coverage`: runs the tests once and
  fails under 80% line coverage of `src/`; a source file no test loads counts as uncovered, never as absent; the report
  prints the figure per file. Never lower the gate or exclude files to pass it.
- CI (`.github/workflows/ci.yml`) runs `make install`, `check` (coupling first), `fmt-check` and `coverage` on
  `ubuntu-latest`, never on a self-hosted runner: a pull request from a fork would run its code on that machine.
  `agentica-lang/setup-agentica` installs Agentica.
- Unit tests of the pure logic, many, with edge cases, in `tests/unit/<context>/`, mirroring `src/`; fixed byte
  vectors written by hand from the wire table, not from the encoder's output (`tests/support/vectors.agc`), one named
  case per vector. Every packet has a round trip test (decode of encode) over the same vectors. Compressed
  bytes are never compared: decompress and compare the blocks.
- Functional tests, few, one per key behaviour, in `tests/functional/`: the test starts the server on port 0 in the
  process and talks to it over a real TCP client from `tests/support/`. Hermetic: 127.0.0.1, no network, no keys,
  files only in a folder the test makes and removes. The handshake test sends hand-written bytes, not the project's
  encoder, so the codec cannot hide its own mistake.
- No sleeps: a test waits on an event (a receive with a timeout, a channel it closes, `Task.await`). A duration a test
  needs short (handshake deadline, idle limit, autosave period, tick) is a `Config` field; anything that reads the
  time takes it as a function.
- A test that starts a server stops it and leaves no task running. Do not test the standard library or a package.

## Files

```text
README.md                      what the project is and how to run it, short; the detail is in docs/
docs/
├── running.md                 the options, worlds and seeds, the rules of the game
├── design.md                  the decisions and why
├── protocol.md                the packet table and the wire facts
├── benchmarks.md              the measures, and what could be faster
├── limits.md                  the known limits, what was not checked by hand, ideas
├── references.md              the sources and their licences
└── classic-world.png          the picture of the README
agentica.toml, agentica.lock   manifest (Agentica version, dock, db, [style]) and the lock of the packages
Makefile                       install, check, fmt-check, test, coverage, coupling, run, bench, bench-smoke
main.agc                       composition root, the only file that sees all parts: options, signals, the server
.github/workflows/ci.yml       CI (the job `docker` builds the image and joins it with docker_handshake.py)
Dockerfile, compose.yaml       the image of the server and its compose file; .dockerignore
.gitattributes                 line endings (LF but in native/classicube), and how GitHub shows the languages
native/                        the C of the classic generator, built by Agentica (`[native.terrain]` in agentica.toml)
├── terrain.c                  the binding: one level of ClassiCube's generator as bytes
└── classicube/                code of ClassiCube (BSD 3-clause): the only place where code of a reference is copied
    ├── Generator.c            their generator, as it is but for its includes
    ├── BlockID.h              their block ids, as it is but for an include
    ├── Generator.h            what the generator needs of the game, written for this project
    ├── support.c              their random numbers and the size of the level being made
    ├── license.txt            their licence
    └── README.md              the source, the commit and what was changed
src/
├── config.agc                 command-line options into one typed Config; no I/O but reading them
├── protocol/                  Classic wire format, pure
│   ├── protocol.agc           facade
│   ├── packets.agc            packet records and the two enums (client, server)
│   ├── decode.agc             the identification, edits, poses and the text of a message from their frames
│   ├── encode.agc             server packet to bytes
│   ├── fixed.agc              fixed-point positions: block centre, eye height
│   ├── frame.agc              client packet sizes by id, incremental reader
│   ├── level_stream.agc       blocks to count, gzip (through Lazy) and chunks of 1024 with the percent
│   ├── numbers.agc            the wire's shorts and bytes, read and written
│   └── text.agc               64-byte space-padded strings; a name is printable ASCII, a message shows others as `?`
├── world/                     blocks and the level, pure (the native call of the classic generator apart)
│   ├── world.agc              facade
│   ├── block.agc              the block ids that the code names, air, the range a player may create
│   ├── level.agc              Level: dimensions, one row of blocks per (y, z) in wire order; inside?, get, put,
│   │                          row_of, rows_at, restore (a level read from outside, checked)
│   ├── edit.agc               Edit and apply: the rules of a block edit, a new level or a refusal
│   ├── flat.agc               the flat generator
│   ├── classic.agc            the classic generator: the only `extern`, the native call and the rows of a Level
│   ├── generator.agc          Generator (Flat, or Classic with its seed) and generate
│   ├── spawn.agc              the spawn point: the middle column, above its highest block that is not air
│   └── store.agc              Store: the port that keeps the level between runs (load, create, save rows, close)
├── players/                   who is online, pure
│   ├── players.agc            facade
│   ├── name.agc               the name rule
│   ├── chat.agc               the text of a message without colour codes, and its lines of 64 with the name
│   ├── pose.agc               position and orientation of a player
│   └── roster.agc             ids 0 to 126, names unique ignoring case, join, leave, find, move
├── app/                       use cases
│   ├── app.agc                facade
│   ├── admission.agc          who may join: the version and the name of an identification
│   ├── changes.agc            the final state of the blocks changed since some moment: the last 0x06 of each position
│   ├── snapshot.agc           the compressed level of a join and the changes since: when a new one is due, what it keeps
│   ├── join.agc               the level packets (made once per snapshot), the packet of the own spawn
│   ├── movement.agc           the spawn pose, the bounds of a pose in a level, the teleport packet
│   ├── crowd.agc              who is online, loading or shown, and the bytes each one gets for an event, pure
│   ├── opening.agc            the level of a start: the saved one, or a new one made and created in the store
│   ├── saver.agc              the saver task: asks the room for the changed rows, saves them, once more at stop
│   └── room.agc               the room actor, owner of the level and the crowd: join, ready, leave, move, edit, say,
│                              handover
├── storage/                   the stores of the world, the only importer of pkg/db
│   ├── storage.agc            facade: open
│   └── sqlite.agc             Store in a SQLite file: tables world and level_rows, user_version, header check
└── net/                       TCP adapter, the only importer of dock
    ├── net.agc                facade: start, stop, wait
    ├── server.agc             starts the room and dock (accept loop, task per client, outbox) with our handler
    ├── connection.agc         the handler, one client: handshake, join, ping task, frames until it leaves
    └── bucket.agc             token bucket of a connection's packets, pure, takes the time as an argument
bench/                         the benchmark of the server, in Agentica; may use tests/support
├── bench.agc                  the program: options, scenarios in rounds, the table
├── plan.agc                   the scenarios: players, load (idle, poses, edits), seconds
├── server.agc                 the server as a child process (free port, SIGTERM at the end, profile environment)
├── peers.agc                  the server under test: ours, or cserver or MCGalaxy in a fresh folder with their config
├── peer_addr_shim.c           loaded into cserver only: each connection gets an address of its own (C)
├── crowd.agc                  the players over real TCP: latency and lag in ATS tables, windows of CPU time
├── stamp.agc                  the send time inside a pose (x) or an edit (x and z), and the latency read back
├── stream.agc                 the bytes of the server cut into packets by the size of each id
├── usage.agc                  CPU time and memory of a process from /proc
├── machine.agc                the Agentica version, the CPU model and the cores
├── stats.agc                  percentiles of counts by value, the median and spread of runs
└── report.agc                 the metrics of a run, the markdown table, the warnings
tests/
├── unit/                      mirrors src/ and bench/: app, bench, net, players, protocol, storage, world,
│                              config_test.agc
├── functional/                handshake_test.agc, session_test.agc, room_test.agc, edit_test.agc,
                               multiplayer_test.agc, consistent_join_test.agc, chat_test.agc, persistence_test.agc,
                               terrain_test.agc: real TCP on port 0
└── support/                   client.agc (real TCP client, server on port 0, log waits), wire.agc (the
                               client packets as a test type, to bytes and back; server packets from bytes; the level
                               stream), hex.agc (hex bytes, the 0x0d packet of a message or notice), vectors.agc
                               (packets with their bytes), memory_store.agc (a Store in memory, and ones that fail
                               to save or count their closes),
                               store_contract.agc (what every store does: run by the memory and the SQLite store),
                               folder.agc (a folder under coverage/ that a test makes and removes)
scripts/                       tools in Agentica: coverage.agc (the gate), coverage_gate.agc and its test
```

A PR that adds a folder or file adds it here.

## Conventions

Hexagonal inside bounded contexts. The contexts are pure: no sockets, files, tasks, clock or randomness. `app` turns
them into a running server; adapters hold all I/O.

| Context | Owns | Changes when |
| --- | --- | --- |
| protocol | the byte layout of every packet, framing, level stream | the wire format or an extension (CPE) |
| world | blocks, the level and its edit rules, generation | the game rules or the file format |
| players | roster and ids, names, poses, chat text rules | who may join, move, speak |

- `protocol` knows no game rule; `world` and `players` know no packet. `net` translates between them in a few lines.
  Rejected: packets that carry domain types, which make every wire change a domain change.
- No `session` context: connection state is a task's local variables; the shared part is the roster.
- Ports only where something varies, such as the clock (a function passed in, so tests set time). TCP is not behind a
  port: nothing else speaks this protocol and tests use real sockets.
- `app` imports `protocol`, so the room encodes a broadcast once and sends the same bytes to everyone. Rejected: the
  room sending domain events and each writer encoding them. This is the one place where the application knows the
  wire; a second wire format would change it.

Dependency rule, enforced by `make coupling` (an `rg` search per rule that must find nothing; a rule and its check
change in the same change):

```text
protocol, world, players    import nothing from src (only std/)
config                      imports nothing from src
app                         imports protocol, world, players
net                         imports app, protocol, config
storage                     imports world
bench                       imports the protocol facade and tests/support
main.agc, tests/            may import everything
```

- A folder imports another only through its facade: `import World from "../world/world"`, never `../world/level`. A
  facade re-exports with `export`. Agentica has no folder privacy (only `private` inside a file), so `make coupling`
  searches the imports and the I/O names. `config` is a leaf with no import from `src`, so `net` may import it: a copy
  of its struct for `net` would repeat every field.
- I/O stays at the edge: `dock` only in `src/net`; `pkg/db` only in `src/storage`; `TCP` only in `src/net` and
  `bench/`; `File`, `Dir`, `Path` only in `src/storage` and `bench/`; `Actor`, `Channel`, `Task`, `ATS` only in
  `src/app`, `src/net`, `bench/` and `main.agc`;
  the clock (`Time.monotonic_ms`) only in `main.agc` (and `bench/`), which passes it to `Net.start` as a function;
  `extern` only in `src/world/classic.agc`. The pure folders may not name any of them.
- Reuse the organisation's packages (github.com/agentica-lang/packages): TCP goes through `dock`, with no listener,
  writer or outbox of our own. Before building generic infrastructure, look there for a package that does it.
- Validate a value once, where it enters (wire bytes, options, files), then trust it. Inner functions do not re-check
  what their caller proved and do not return `Result` for a failure only a bug could cause: that is a halting form
  (`!`). No handling of impossible cases, no tests for them.
- The frame reader proves the id and size, the decoder only checks text, the encoder halts on a bad value.
- Net, session: the whole identification has one deadline: a helper task reads with `Dock.recv` and the handler waits
  with `Task.await(task, deadline_ms)`, so the pace of the bytes cannot extend it, and cancels the helper at the
  deadline. Writes go through `Dock.send`, never to the socket. A failure of the socket ends the session with a log
  line and no reason packet; only a refusal worded by our code is sent, never an OS or library error text. Dock closes
  a connection over `max_connections` without a reason. `Dock.stop` ends handlers and helpers; `Dock.wait` makes
  `main` end with the server.
- Net, after the identification: its trailing bytes pass to the session with the reader state. One ping task per
  client, cancelled when the session ends; tests check `Task.pending_count` after the end. `--idle-ms` is dock's
  `idle_ms`; `--ping-ms` stays under the 30 s after which ClassiCube drops a silent server.
- Room: one actor owns the level and the crowd (roster, who is loading, who moved). The connection reaches it through
  `App.Room`: `join` is a call, `ready`, `move`, `edit`, `say` and `leave` are casts. At join the connection gives the
  room a function that writes to its client (`Dock.send`, never waits): the room does not know dock. A refused join
  (name taken, roster full) is a kick with our words. The roster entry belongs to dock's connection id and
  `Dock.on_close` sends the leave, so every way out frees it once, and a late or second leave finds nothing, also after
  a new connection took the same name or id. `Dock.watch` ties the server to the room task: a crash of the room ends
  the server with an error (rejected: a supervisor restart, which would leave connections in a room that is gone).
  `Net.stop` has the room send every player that joined a kick "Server stopped", then ends dock (with a grace, so that
  the queued bytes are written), the saver, the room and the store.
- Deliveries: which packets go to whom is `app/crowd.agc`, pure, returning deliveries; the room only sends them, each
  broadcast encoded once. The send functions ignore a failed send: dock closes a client whose outbox passes its cap
  (8 MiB, one cap for everybody, also during the download) or whose write takes 5 seconds, and `on_close` sends the
  leave.
- Join: the room keeps a snapshot, the level packets (0x02, 0x03, 0x04) made at start, and the changes since: the final
  state of each block, the last 0x06 of its position, never a log (`app/snapshot.agc`, `app/changes.agc`). A join takes
  the packets and those changes as they are; the room compresses nothing for it. At 512 changed blocks (4 KiB of
  8-byte packets, under the 5 KiB of the compressed flat level, the smallest snapshot) the room builds a new snapshot
  from its immutable level in a task and gets it back as a message: the changes made meanwhile are the changes since the new one, and only one build runs; a
  build that finds the room gone ends. A joined player is loading, and nothing from the room reaches it until the
  connection has handed the identification, the snapshot and its own spawn to dock and cast `ready` (never lost, like
  an edit); the changes since its snapshot and those made meanwhile are kept as one final state per block, and sent
  first after its own spawn (`app/crowd.agc` has the rest). Others have their roster id (0 to 126),
  255 is the player itself. One actor, so a despawn (0x0c, sent only for a player that was shown) goes out before the
  spawn that reuses its id.
- Movement of others: only the absolute 0x08, with the y the client sent. The room collects poses and, every `tick_ms`
  (50, a `Config` field without option; `Actor.Timeout` of kind Deadline, no timer task), sends each ready player one
  packet with the latest pose of every other player that moved; nobody gets its own pose, and nothing is sent when
  nobody moved.
- Pose (0x08): the id field is ignored. The connection drops a pose equal to the last one and casts the others (a
  full mailbox drops the move: poses are soft state, and a dropped pose is not remembered as the last). A pose more
  than 128 blocks outside the level, on any side, is answered with a teleport (0x08, id 255) to the spawn, not to the
  last good pose, and the room takes the spawn as the pose.
- Rate: every frame costs a token of the connection's bucket (`--packet-rate` a second, a burst of as many); an empty
  bucket is a kick, with no warning. It is the only limit on edits and chat.
- Edit (0x05): never lost, unlike a pose: the connection waits for a place in the inbox, and a room that does not take
  it in 5 seconds is a kick ("server busy"). A change is sent as 0x06 to every ready player, the sender included, and
  kept for the loading ones; one that does not change a block (refused, or the same block) is answered to the sender
  only, with the block that is really there; one outside the level is ignored. The rules (mode 0 or 1, block 1 to 49 to
  create, layer y=0 never changes, a destroy makes air) are `World.apply`, which returns the same level for a refusal.
- Chat: cast like an edit (never lost, "server busy"); sent as 0x0d with the sender's id to every ready player, the
  sender included, and not kept for the loading ones. The text rule is `players/chat.agc`: `&` colour codes are
  stripped, a line over 64 characters is cut in pieces in one `Dock.send`. The decoder turns a byte that is not
  printable ASCII into `?` and the player stays (names keep the strict rule); a text starting with `/` is plain text.
  `Name joined` (to every ready player, the new one included) and `Name left` (to the others, for a shown player) are
  0x0d with id 255, which the client paints yellow. The text of a message is never logged.
- Store: `world.Store` is a struct of functions that speaks only of the level: `load` (the level, or none when nothing
  was saved), `create` (a whole level, the first time; over a world it fails and keeps it), `save` (rows by number;
  all or nothing, and a number the level lacks fails the whole batch) and `close`. No SQL, path or connection in it,
  so that a key-value store fits it as a table does: a new store runs the contract in
  `tests/support/store_contract.agc`. `storage` builds one and `main.agc` opens it and hands it to `Net.start`, which
  owns it and closes it once, at stop or when the start fails. A level read from outside is checked once, by
  `World.restore` (size, rows, width of each row, block ids 0 to 49).
- Saving: the room keeps the numbers of the rows that changed since the last hand-over (`Room.handover`: the immutable
  level and the numbers, which it then forgets); the saver (`app/saver.agc`) is one task that asks every `--save-ms`
  and saves only when rows changed; a failed save is logged and its rows go with the next ones, the server goes on. No
  disk work runs in the room. `Net.stop`: dock stops (no more edits), the saver hands over and saves a last time, once,
  the room stops, the store closes; `main` waits for it. If that last save fails, or the saver crashed, the saver
  ends with an error that says how many rows were not saved, `Net.stop` returns it after it has ended the rest, and
  `main` logs it and exits 1 without logging "stopped".
- The file: at start a saved world wins over `--width`, `--height` and `--length` (an info line says so). The SQLite
  store holds the lock of the file until `close` (exclusive locking mode, taken at open), so a second server on the
  same file, or a file that cannot be written, stops the start. It reads the header before SQLite opens a file that
  has no journal beside it, and refuses a file that is not ours (`application_id` and `user_version`) without
  touching it; unless a journal is beside it: then SQLite opens the file first, to roll the journal back, and the
  check comes after. Anything else that is not a world of this server stops the start; none is written. `--world :memory:` keeps
  the world in memory only.
- The level is made once at start and shared; it is an immutable value.
- Generator: `--generator flat` (the default) or `classic`, ClassiCube's generator in C through an `extern module`
  (`native/`; hills, caves, ore, water, lava, beaches, flowers and trees), with `--seed N`, an integer of 32 bits (a
  random one without it; refused with `flat`). The same seed and size give the same level, and the log line "world
  created" says the generator and the seed. The seed is not stored: a saved world wins over the generator, the seed and
  the size (an info line says so for a classic start). The C keeps its state in globals, so one generation runs at a
  time: the server makes one, at start. The spawn is the middle column, above its highest block that is not air (over
  water when that is water; at the height of the level when the column is full).
- Untrusted input: a packet's length is fixed by its id, so no length from the wire sizes an allocation; an unknown id
  ends the connection. Text is printable ASCII only. The key is ignored and never logged. A disconnect sends a reason
  packet when it can and logs the reason.
- KISS and YAGNI: write only what this PR's behaviour needs. No function, field, constant, option or abstraction
  without a caller in `src/` now; no code for later ideas.

Code rules:

- Load the `agentica-programming` and `agentica-code-guidelines` skills before writing `.agc`
  ([agentica/.agents/skills](https://github.com/agentica-lang/agentica/tree/master/.agents/skills)). Search with `rg`,
  not `grep`. Lines are at most 119 characters; `agentica fmt --check` passes; `blank_line_after_end` is on.
- Comments are minimal: self-explaining code, a comment only for an algorithm not clear at first sight. A doc `##` only
  on public names that need one.
- Failures are `Result`; halting forms (`!`) only for a bug. Values from the wire are `Int` until checked; sized types
  (`Binary.write_u16_be`) appear only at the codec's edge.
- Name modules after the domain (`roster`, `level`), never `utils` or `helpers`.
- Do not copy code or text from the references (licences in [docs/references.md](docs/references.md)). Facts about the
  protocol are cited, not pasted.
  The one exception is `native/classicube/`, ClassiCube's generator (BSD 3-clause), with its notices.
- Helper scripts are written in Agentica, in `scripts/`, with their own unit tests; no Python or shell logic.
- Never commit a key, a token or a world file.

PR rules: small pull requests, one change each, with its tests and its change in AGENTS or `docs/`. No attribution
lines in commit messages. A user-visible change adds a line under `## [Unreleased]` of `CHANGELOG.md` once that file
exists (it is added with the first release).

## Agentica facts

- `Codec` and `Time` are reserved names and cannot be import aliases: use `Packets`, `Wire` and the like.
- `Bytes` is immutable: setting one byte of a large array copies it. `Zlib.gzip` refuses input over 1 MiB, so a
  level of 4 MiB goes through the `Lazy` `gzip` step.
