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

## Docker

`docker compose up -d` builds the image and starts the server on port 25565. It does not need Agentica on your machine:
the image holds the Agentica release of `agentica.toml` (checked against two SHA-256 values: the one pinned in the
`Dockerfile` and the `SHA256SUMS` of the release), the packages of `agentica.lock` and the native modules already
built, so it has no C compiler. It runs as the user 10001, not root, and the world file is `/data/world.db`, in the
volume `world`; the image listens on `0.0.0.0` inside the container.

- **No passwords.** `compose.yaml` publishes the port on every interface of the host, so anybody who reaches it can
  join and build, and Docker does this around host firewalls such as ufw. To keep the server on your machine, write
  `"127.0.0.1:25565:25565"` in `ports`.
- Options go in `command`, which `compose.yaml` shows commented out:
  `command: ["--name", "My world", "--generator", "classic", "--seed", "2"]`. `--host` and `--world` are set by the
  image.
- The healthcheck looks for a socket listening on port 25565, without connecting (a connection that sends nothing is a
  line of the log). It reads the IPv4 table `/proc/net/tcp`, as the image binds `0.0.0.0`; with another `--port` or an
  IPv6 `--host` inside the container, change `HEALTHCHECK` of the `Dockerfile` (the port is in hex).
- The native modules are found by the path of the compiler, its `--version` and `-dumpmachine`: the image has a stub
  `cc` that gives the answers of the gcc of the build and refuses every other call. Run it as the user it was built
  for; the cache is private to it (mode 0700), so another `--user` finds no module and cannot build one.
- `docker compose logs -f` shows the log, `docker compose stop` stops the server (the world is saved), and
  `docker compose down -v` also deletes the volume, and with it the world.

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

What it does not do is in [limits.md](limits.md).
