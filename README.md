# agentica-cube

A Minecraft Classic server written in [Agentica](https://github.com/agentica-lang/agentica), a statically typed,
Ruby-like language with tasks and channels that compiles to bytecode.

Players connect with the ClassiCube client, build in one level, flat or with terrain, see each other move and chat.
The level is saved in a SQLite file and loaded again at start. Rules for contributors: [AGENTS.md](AGENTS.md).

The purpose is to show what Agentica can do for networking: many TCP connections, each with its own tasks, one owner
for the shared world, bounded queues, and a server that stays responsive when a client is slow.

## Scope

The first version speaks Minecraft Classic 0.30, protocol version 7: connect, receive a generated world, move,
place and break blocks, see other players, chat, keep the world across restarts, and be measured under many clients.
Not in it: CPE (Classic Protocol Extensions), public authentication and the server list, web client support (see
"Later" in [ROADMAP.md](ROADMAP.md), which has the phases). Never in scope: graphics code (the client does that) and
anti-cheat.

## Connecting

You need `make`, the system SQLite (`libsqlite3.so.0`) and
[Agentica 0.45.2](https://github.com/agentica-lang/agentica/releases/tag/0.45.2): unpack the archive of your system and
put its `bin` folder on your `PATH`.

Run `make install` once on a fresh clone, then `make run`: the server listens on `127.0.0.1:25565`
(`make run OPTS="--help"` lists the options, among them the port and the level size). In the unmodified
[ClassiCube](https://github.com/ClassiCube/ClassiCube) launcher choose Direct Connect, enter `127.0.0.1:25565`, any
username and an empty mppass.

The world is saved in `world.db` in the working folder (`--world FILE` chooses another; `--world :memory:` saves
nothing), a few seconds after a change and when the server stops. One server holds the file: a second one on it does
not start. To start again from a new world, stop the server and delete the file. The world saved wins over
`--width`, `--height`, `--length`, `--generator` and `--seed`.

A new world is flat by default. `--generator classic` makes one with hills, caves, ore, water, lava, beaches, flowers and
trees by the generator of ClassiCube, written in C: the first run builds it, so it needs a C compiler. `--seed N`
(an integer of 32 bits; a random one without it, and the log says which) gives the same world for the same size, and
the log line "world created" has the generator and the seed. A classic world of the default size takes about 0.1
seconds to make and its level is about 200 KiB compressed, against 5 KiB for the flat one.

What a player gets:

- A flat level or one with terrain (256 x 64 x 256 by default), the spawn at its middle, above the highest block there.
- Names are 1 to 16 letters, digits or `_`, and unique ignoring case.
- Blocks 1 to 49 can be placed and any block broken except the bottom layer; the server puts back a refused edit and
  every change reaches all players.
- Players appear, move and leave in front of each other, and talk: a line reaches all of them as `Name: text`, and
  each arrival and departure is announced.
- A client that stops reading is dropped.

The tests send hand-written bytes, and the main paths were checked with ClassiCube 1.4.0 (what is left to check by
hand is in [ROADMAP.md](ROADMAP.md)).

## References

But for the terrain generator, the code in this repository is written from the protocol, not from these projects.
Their licences were read in December 2026 in the default branch of each repository.

| Reference | Used for | Licence |
| --- | --- | --- |
| [ClassiCube](https://github.com/ClassiCube/ClassiCube) (C client) | the client we test with; its source shows how a real client reads and writes the protocol; its map generator is copied in `native/classicube/` | BSD 3-clause text in `license.txt` (GitHub shows "Other") |
| [cserver](https://github.com/igor725/cserver) (C server) | a second view of a small server's structure; not tested for interoperability with this project | MIT |
| [MCGalaxy](https://github.com/ClassiCube/MCGalaxy) (C# server) | a view of a complete server's features | GPL 3 (`LICENSE`); `LICENSE.txt` adds MIT-style terms of MCForge and the BSD 3-clause licence of fNbt |
| [Classic server protocol](https://minecraft.wiki/w/Classic_server_protocol) | the protocol specification | text under CC BY-NC-SA 3.0 |

All of them may be read and studied. Do not copy code or text from them: the MCGalaxy code is GPL, the wiki text is
share-alike and non-commercial, and this project is MIT. ClassiCube and cserver permit copying with their
notices, but the only thing copied is the terrain generator of ClassiCube in `native/classicube/` (its source, commit
and changes are in the README there, its licence is kept beside it); the rest of this project's behaviour is its own.
The facts used from them are cited in [ROADMAP.md](ROADMAP.md).

## Not affiliated

This project is not affiliated with, endorsed by or connected to Mojang or Microsoft. Minecraft is their trademark.

## Licence

MIT, see [LICENSE](LICENSE).
