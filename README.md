# minecraft-classic

A Minecraft Classic server written in [Agentica](https://github.com/agentica-lang/agentica), a statically typed,
Ruby-like language with tasks and channels that compiles to bytecode.

Status: the project skeleton, the CI, the codec of the Classic wire format and the first six phases are implemented:
the server accepts connections, exchanges the identification, sends a flat level, where the client stands and stays
connected, follows the client's position, and several players see each other move and build in the same level, and talk.
The plan is in [ROADMAP.md](ROADMAP.md), the rules in [AGENTS.md](AGENTS.md). Everything below that says "will"
describes the goal, not the code.

The purpose is to show what Agentica can do for networking: many TCP connections, each with its own tasks, one owner
for the shared world, bounded queues, and a server that stays responsive when a client is slow.

## Scope

The first version speaks Minecraft Classic 0.30, protocol version 7: connect, receive a generated flat world, move,
place and break blocks, see other players, chat, and keep the world across restarts, then measure how it behaves
under many clients. The phases are in [ROADMAP.md](ROADMAP.md).

Not in the first version: CPE (Classic Protocol Extensions), public authentication and the server list, web client
support. These are listed under "Later" in the roadmap. Never in scope: graphics code (the client does that) and
anti-cheat.

## Connecting

The client is [ClassiCube](https://github.com/ClassiCube/ClassiCube), unmodified. The server runs with `make run` and
listens on `127.0.0.1:25565` (`make run OPTS="--help"` lists the options); a fresh clone runs `make install` first. In
the ClassiCube launcher choose Direct Connect, enter `127.0.0.1:25565`, any username and an empty mppass. The client
loads a flat level of 256 x 64 x 256 (`--width`, `--height`, `--length` change it, at most 256 each), stands on the
grass at its middle and stays connected while it is idle. The name must be free (case ignored). The server keeps the
client's position and sends it back to the spawn when it goes more than 128 blocks outside the level; blocks 1 to 49
can be placed and any block broken except the bottom layer, and the server puts back a refused one. Players see each
other appear, move (the poses go out 20 times a second) and leave, and every change of a block reaches all of them;
a client that stops reading is dropped by dock. Players talk: a line reaches all of them as `Name: text` (a `&` is removed
with the hex digit after it, and a typed `&c` reaches the server as `%c`, which stays as text; a byte that is not ASCII
shows as `?`; a line over 64 characters is cut in pieces), and each arrival and departure is announced. The first four
phases were
checked with ClassiCube 1.4.0 (what is left is in [ROADMAP.md](ROADMAP.md)) and all of them, in the tests, with
hand-written bytes.

## References

The code in this repository is written from the protocol, not from these projects. Their licences were read in
December 2026 in the default branch of each repository.

| Reference | Used for | Licence |
| --- | --- | --- |
| [ClassiCube](https://github.com/ClassiCube/ClassiCube) (C client) | the client we test with; its source shows how a real client reads and writes the protocol | BSD 3-clause text in `license.txt` (GitHub shows "Other") |
| [cserver](https://github.com/igor725/cserver) (C server) | a second view of a small server's structure; not tested for interoperability with this project | MIT |
| [MCGalaxy](https://github.com/ClassiCube/MCGalaxy) (C# server) | a view of a complete server's features | GPL 3 (`LICENSE`); `LICENSE.txt` adds MIT-style terms of MCForge and the BSD 3-clause licence of fNbt |
| [Classic server protocol](https://minecraft.wiki/w/Classic_server_protocol) | the protocol specification | text under CC BY-NC-SA 3.0 |

All of them may be read and studied. Do not copy code or text from them: the MCGalaxy code is GPL, the wiki text is
share-alike and non-commercial, and our own licence is not chosen. ClassiCube and cserver permit copying with their
notices, but nothing is copied from them either, so that this project's behaviour is its own. The facts used from
them are cited in [ROADMAP.md](ROADMAP.md).

## Not affiliated

This project is not affiliated with, endorsed by or connected to Mojang or Microsoft. Minecraft is their trademark.

## Licence

No licence has been chosen for the code of this project yet.
