# Running the server

`make run` starts it and Ctrl-C stops it: the players read "Server stopped" and the world is saved. Options go in
`OPTS`, and `make run OPTS="--help"` lists them all. The main ones:

| Option | Default | What it does |
| --- | --- | --- |
| `--host`, `--port` | `127.0.0.1`, `25565` | where it listens; `0.0.0.0` opens it to the network, with no passwords |
| `--name`, `--motd` | | what a player reads while joining |
| `--world` | `world.db` | the file of the world; `:memory:` saves nothing |
| `--width`, `--height`, `--length` | 256, 64, 256 | the size of a new world, at most 256 each |
| `--generator` | `flat` | how a new world is made: `flat` or `classic` |
| `--seed` | random | the seed of a `classic` world, an integer of 32 bits; refused with `flat` |

## Worlds

- The changes are saved every 5 seconds (`--save-ms`) and when the server stops; a crash loses at most the last ones.
- A saved world wins over the size, `--generator` and `--seed`, and the log says so. For a new world, give another file
  to `--world`, or stop the server and delete the file.
- One server holds the file: a second one on it does not start.

## Terrain from a seed

`--generator classic` makes hills, caves, ore, water, lava, beaches, flowers and trees, with the generator of
ClassiCube. It is written in C: the first run builds it, so it needs a C compiler.

- The same seed and size give the same world. Without `--seed` the server picks one, and the log line "world created"
  has it.
- Water and lava do not flow.
- Everybody appears in the middle of the world, above its highest block there, which may be a lake or a tree.

## Rules of the game

- A name has 1 to 16 letters, digits or `_`, and is unique ignoring case.
- Blocks 1 to 49 can be placed, and any block broken but the bottom layer. The server puts back a refused edit.
- Everybody reads who joins and who leaves.
- A chat line reaches everybody as `Name: text`. Characters that are not ASCII become `?`, and there are no commands.
- A client that stops reading, or sends more than `--packet-rate` packets a second, is disconnected.

The main paths were checked with ClassiCube 1.4.0.

Not supported: the Classic Protocol Extensions (CPE), accounts and the public server list, the web client, anti-cheat.
