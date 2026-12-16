# agentica-cube

A ClassiCube server written in [Agentica](https://github.com/agentica-lang/agentica). Join with the
[ClassiCube client](https://www.classicube.net/), build with your friends and chat. It shows what Agentica
can do for networking: many connections, each with its own tasks, around one shared world.

![Two players in a world made with --generator classic --seed 2, seen in ClassiCube](docs/classic-world.png)

- Up to 127 players in one world, who see each other move, build and chat.
- Flat worlds, or hills, caves, lakes and trees from a seed.
- The world is saved as you build and is there after a restart.
- 100 players joining at once get a flat world in under 0.1 seconds ([benchmarks](docs/benchmarks.md)).
- Measured side by side with cserver and MCGalaxy on the same load
  ([comparison](docs/benchmarks.md#compared-with-cserver-and-mcgalaxy)).

## How it compares

The same benchmark against [cserver](https://github.com/igor725/cserver) (C) and
[MCGalaxy](https://github.com/ClassiCube/MCGalaxy) (C#, .NET 8), on one laptop, median of 3 runs:

| | agentica-cube | cserver | MCGalaxy |
| --- | ---: | ---: | ---: |
| 100 players join at once: time to get the level, median | **39 ms** | 7772 ms | 988 ms |
| 400 edits a second: latency p99 | **1 ms** | 47 ms | 42 ms |
| the same edits while 100 more join: latency p99 | **2 ms** | 63 ms | 40 ms |
| 100 players move: CPU (% of a core) | 36 | **10** | 44 |
| 400 edits a second: CPU (% of a core) | 62 | **2** | 25 |
| peak memory (MiB) | 57–99 | **6–38** | 69–81 |

agentica-cube joins and answers edits much faster; cserver uses far less CPU and memory in steady play, but
compresses the level once per joining player, so 100 joins cost it 4.1 s of CPU against 0.23 s here. The settings
changed for fairness, and why cserver's latency is what it is, are in
[the comparison](docs/benchmarks.md#compared-with-cserver-and-mcgalaxy).

## Run it

You need `make`, the system SQLite (`libsqlite3.so.0`) and
[Agentica 0.45.2](https://github.com/agentica-lang/agentica/releases/tag/0.45.2) on your `PATH`.

```sh
git clone https://github.com/agentica-lang/agentica-cube
cd agentica-cube
make install
make run
```

In ClassiCube choose **Direct connect** and enter `127.0.0.1:25565`, any username and an empty mppass.

For a world with terrain (this needs a C compiler, such as `gcc`):

```sh
make run OPTS="--generator classic --seed 2 --world hills.db"
```

**There are no passwords.** `make run` listens only on your machine; with `--host 0.0.0.0`, anybody who reaches the
port can join and build.

## Run with Docker

Without installing Agentica, `make` or a compiler:

```sh
git clone https://github.com/agentica-lang/agentica-cube
cd agentica-cube
docker compose up -d
```

Connect to `127.0.0.1:25565`. The world is kept in a Docker volume. **The server has no passwords** and `compose.yaml`
publishes the port on every interface of the host, around host firewalls such as ufw; to keep it on your machine, write
`127.0.0.1:25565:25565` in `ports`. Options (`--name`, `--generator`, `--seed`) go in `command`: see
[Running the server](docs/running.md#docker).

## More

- [Running the server](docs/running.md): the options, worlds and seeds, and the rules of the game.
- [References and licences](docs/references.md): the sources of the protocol, and the code of others.
- [Design](docs/design.md): the decisions and why.
- [The protocol](docs/protocol.md): packets and facts.
- [Benchmarks](docs/benchmarks.md), and [limits and ideas](docs/limits.md).
- [AGENTS.md](AGENTS.md): for contributors, people or agents: tests, files and conventions.

## Licence

MIT, see [LICENSE](LICENSE). The terrain generator in `native/classicube/` is ClassiCube's, under the BSD 3-clause
[licence](native/classicube/license.txt).

An independent project, not affiliated with or endorsed by ClassiCube, Mojang or Microsoft. Minecraft is a trademark of
Mojang and Microsoft.
