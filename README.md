# agentica-cube

A Minecraft Classic server written in [Agentica](https://github.com/agentica-lang/agentica). Join with the
[ClassiCube](https://www.classicube.net/) client, build with your friends and chat. It shows what Agentica
can do for networking: many connections, each with its own tasks, around one shared world.

![A world made with --generator classic --seed 2, seen in ClassiCube](docs/classic-world.png)

- Up to 127 players in one world, who see each other move, build and chat.
- Flat worlds, or hills, caves, lakes and trees from a seed.
- The world is saved as you build and is there after a restart.
- 100 players joining at once get a flat world in about 0.1 seconds ([benchmarks](ROADMAP.md#phase-8-concurrency-benchmarks-done)).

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

**There are no passwords.** The server listens only on your machine; with `--host 0.0.0.0`, anybody who reaches the
port can join and build.

## More

- [Running the server](docs/running.md): the options, worlds and seeds, and the rules of the game.
- [References and licences](docs/references.md): the sources of the protocol, and the code of others.
- [ROADMAP.md](ROADMAP.md): the protocol facts, the design of each phase, the benchmarks and what may come later.
- [AGENTS.md](AGENTS.md): for contributors, people or agents: tests, files and conventions.

## Licence

MIT, see [LICENSE](LICENSE). The terrain generator in `native/classicube/` is ClassiCube's, under the BSD 3-clause
[licence](native/classicube/license.txt).

Not affiliated with, endorsed by or connected to Mojang or Microsoft. Minecraft is their trademark.
