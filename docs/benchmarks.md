# Benchmarks

`make bench` starts the server as a child process and plays against it over real TCP, each scenario on a fresh server.
It reads `/proc`, so it runs on Linux only, and it needs the machine for itself. `make bench OPTS="--help"` lists the
options, among them `--only`, `--generator classic` and `--profile FILE`.

Agentica 0.45.2, a 4-core x86 laptop-class CPU, 12 GB RAM, NVMe, a world of 256 x 64 x 256, median of 3 runs. The
players share the machine with the server, so compare the numbers with each other, not with those of another machine.

| Scenario | Metric | Flat | Classic |
| --- | --- | ---: | ---: |
| 1 player joins | time to get the level (ms) | 1 | 2 |
| 20 join at once | time to get the level, median (ms) | 3 | 8 |
| 100 join at once | time to get the level, median (ms) | 51 | 66 |
| | time to get the level, slowest (ms) | 70 | 89 |
| | CPU of the server (ms) | 240 | 260 |
| | peak memory (MiB) | 57 | 83 |
| 100 players move, 20 poses a second each | CPU (% of a core) | 38 | 36 |
| | latency p99 (ms) | 54 | 54 |
| | peak memory (MiB) | 82 | 99 |
| 20 players make 400 edits a second in total | CPU (% of a core) | 61 | 53 |
| | latency p99 (ms) | 2 | 2 |
| | peak memory (MiB) | 72 | 92 |
| the same edits while 100 more join, one every 100 ms | CPU (% of a core) | 98 | 112 |
| | latency p99 of the edits (ms) | 5 | 4 |
| | slowest join (ms) | 51 | 39 |

- Poses are sent every 50 ms, which is their latency.
- Every edit arrived in every run. 100 idle players cost under 1% of a core.
- The level is 5 KiB compressed for the flat world and about 196 KB for the classic one.
- Making the classic world takes about 110 ms. From its start, the server accepts players after about 0.3 s with a new
  flat world and 0.5 s with a classic one.
- Memory changes a lot between runs: the collector runs when it runs.

Not measured: how long a burst of joins holds up the room, one stalled client among many, sessions of hours, a real
network.

## Compared with cserver and MCGalaxy

`make bench` can run two other ClassiCube servers in place of ours, with the same players, packet rates and checks:
[cserver](https://github.com/igor725/cserver) (C) and [MCGalaxy](https://github.com/ClassiCube/MCGalaxy) (C#). Each
scenario starts a fresh server in a folder of its own under `--work`, with config files that the benchmark writes:

```sh
make bench OPTS="--server cserver --server-path CSERVER_BINARY --work SCRATCH"
make bench OPTS="--server mcgalaxy --server-path MCGALAXY_BUILD --dotnet DOTNET --work SCRATCH"
```

Without `--dotnet`, MCGalaxy's Mono build runs under `mono`. The run is the full one: the 7 scenarios above, 3 runs,
median. Each took under 5 minutes: 2 min 42 s for ours, 4 min 35 s for cserver, 3 min 22 s for MCGalaxy.

The comparison ran on Agentica 0.46.0, while the first table is 0.45.2 (the version the project pins): our numbers
differ a little between the two (39 against 51 ms for the median of 100 joins, and so on), from that and from the
noise between runs.

Versions: Agentica 0.46.0; cserver at commit `3f561ca` (2024-07-08), built with its `build` script (gcc 14, `-O2`);
MCGalaxy 1.9.5.4 at commit `19a83a5` (2026-12-08), its `MCGalaxyCLI_dotnet8` project on .NET 8.0.34 (SDK 8.0.428).
The same machine as above, alone. All three: a flat world of 256 x 64 x 256, protocol 7 clients without CPE.

| Scenario | Metric | Agentica | cserver | MCGalaxy |
| --- | --- | ---: | ---: | ---: |
| 1 player joins | time to get the level (ms) | 1 | 197 | 62 |
| | peak memory (MiB) | 57 | 6 | 69 |
| 20 join at once | time to get the level, median (ms) | 5 | 4456 | 354 |
| 100 join at once | time to get the level, median (ms) | 39 | 7772 | 988 |
| | time to get the level, slowest (ms) | 54 | 7775 | 2934 |
| | CPU of the server (ms) | 230 | 4110 | 4430 |
| | peak memory (MiB) | 57 | 36 | 80 |
| 100 players move, 20 poses a second each | CPU (% of a core) | 36 | 10 | 44 |
| | latency p99 (ms) | 54 | 49 | 53 |
| | peak memory (MiB) | 82 | 38 | 79 |
| 20 players make 400 edits a second in total | CPU (% of a core) | 62 | 2 | 25 |
| | latency p99 (ms) | 1 | 47 | 42 |
| | peak memory (MiB) | 67 | 12 | 75 |
| 100 idle players | CPU (% of a core) | 0 | 4 | 3 |
| the same edits while 100 more join, one every 100 ms | CPU (% of a core) | 105 | 37 | 90 |
| | latency p99 of the edits (ms) | 2 | 63 | 40 |
| | time to get the level, median of the joiners (ms) | 1 | 5342 | 32 |
| | peak memory (MiB) | 99 | 25 | 81 |

- Every player joined and every edit arrived, in every run of every server. No warning: the players sent all their
  packets.
- Poses: ours sends them every 50 ms, MCGalaxy every 50 ms too (set so), cserver at once for each pose it gets, so the
  players got every pose from cserver (1.98 million in 10 s) and about 1.9 million from the other two.
- cserver runs one loop: each turn does its work, then sleeps 7 ms (1000/128). Its joins are slow because a turn
  accepts one connection (about 0.8 s for 100) and gives each joining player a slice of one turn to compress its level
  (its `src/client.c`, lines 978-982); with more than 7 joiners the slice is 0 ms, so a player gets one chunk of
  10 KiB of the level per turn, about 410 turns for 4 MiB. They cost CPU because the level is compressed once for
  each joiner. Its CPU is low only in the steady rows (moves, edits, idle).
- cserver never sets `TCP_NODELAY`, so the kernel holds its small packets until the client acknowledges the last ones
  (Nagle's algorithm). With the shim also setting it, its edit latency p99 fell from 49 to 15 ms in a one-run check;
  the table is without it.
- MCGalaxy runs a full collection of its memory for each level it sends.
- Our server keeps its world in memory (`--world :memory:`). The others keep theirs on disk as they do: MCGalaxy writes
  its database of block changes and the level; cserver saves at its stop. Neither saves on SIGTERM: MCGalaxy has no
  handler for it and ends at once; cserver's own code handles only SIGINT, and the readline library it loads defers
  SIGTERM until the console's input wakes it, so the benchmark closes that input after the signal, and it ends at once.
- None of the three starts child processes, so `/proc` of the server's process covers it whole.

Settings changed so that the load is not cut, written in each run's folder:

- cserver (`configs/server.cfg`): `max-players=127`, `max-connections-per-ip=5` (its most), `server-ip=127.0.0.1`,
  `worlds-list=world:256x64x256:flat`.
- cserver lets 4 players come from one address, and its code clamps the setting to 5; all the players of the benchmark
  come from 127.0.0.1. The benchmark builds `bench/peer_addr_shim.c` and loads it into cserver only (`LD_PRELOAD`): it
  gives each accepted connection its own address (127.x.y.z). A real server, with players from many addresses, does not
  hit this cap. One side effect: cserver's check of `max-players` counts only the players of the same address
  (`TryToGetIDFor` in its `src/server.c`), so with the shim it never fires; the benchmark has at most 120 players,
  under the 127 set, so it changes nothing here.
- MCGalaxy (`properties/server.properties`): `verify-names=false`, `block-spam-check=false`, `ip-spam-check=false`,
  `max-players=127`, `max-guests=127`, `listen-ip=127.0.0.1`, `position-interval=50` (our tick; its default is 100).
- MCGalaxy, so that nothing leaves the machine: `check-updates=false`, and its heartbeat goes to a closed local port.
- MCGalaxy, so that every edit is a change sent to all: guests may place bedrock, water and lava
  (`properties/place.properties`), each player of the benchmark reaches 256 blocks (`extra/reach.txt`, with
  `ReachDistance` open to guests; its default is 5 blocks), and the level has no grass growth and no physics.
- MCGalaxy: `text/welcome.txt` exists before the start. On a fresh server, players joining together race to create it,
  and the losers' joins stall.
- MCGalaxy's level is made once per benchmark by its own generator (`/newlvl` on its console) and copied into each run.

MCGalaxy on Mono 6.12 does not take 20 players joining at once: some of them get the level 30 to 60 seconds late, so
every scenario with 20 players or more times out. Its threads wait in `GC.WaitForPendingFinalizers`, which MCGalaxy
calls after each level it sends. On .NET 8 the same build has no such wait, so the table uses .NET 8.

Not shown: a real network and real clients, CPE clients, MCGalaxy's other features under load (commands, physics,
games), servers tuned by hand beyond the settings above, sessions of hours, and other machines. The players and the
server share the machine, and cserver's numbers include the shim.

## What could be faster

A profile with 100 players moving (Agentica 0.46.0) showed three costs of our own code, now done. The first row is
the comparison above; each other row is a full run after that change, on the same machine. CPU is the median of 3 runs,
with their range.

| After | move 100: CPU (% of a core) | steps of the server in the profile of move 100 |
| --- | ---: | ---: |
| the comparison above | 36 | |
| the tick joins the poses once and sends a mover the bytes before and after its own | 33 (30–35) | 29.1 million |
| the shorts and bytes of a frame are read by index, not through `std/binary` | 32 (31–34) | 24.8 million |
| they are written the same way, and a teleport (0x08) is one list of its 10 bytes | 32 (27–33) | 23.3 million |

- The tick filtered the list of poses once for each player, a third of the steps, growing with the square of the
  players; it is now 2%. Reading a pose went from a fifth of the steps to 6%, writing the teleports from 13% to 7%.
- The CPU gain is small, near the noise between runs: at this load most of the CPU is outside the steps (native
  calls, the collector, system calls, dock's outbox). Latency and memory are within noise. The first table and the
  Agentica column of the comparison are from before these changes.

Left: each edit is one send for each player. Gathering those of a tick would save much of that CPU, and cost up to
50 ms of latency.
