# Benchmarks

`make bench` starts the server as a child process and plays against it over real TCP, each scenario on a fresh server.
It reads `/proc`, so it runs on Linux only, and it needs the machine for itself. `make bench OPTS="--help"` lists the
options, among them `--only`, `--generator classic` and `--profile FILE`.

Agentica 0.45.2, AMD Ryzen 5 3550H, 8 cores, a world of 256 x 64 x 256, median of 3 runs. The players share the
machine with the server, so compare the numbers with each other, not with those of another machine.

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

## What could be faster

From a profile with 100 players moving. Not done: with at most 127 players there is room to spare.

1. `Crowds.poses_for` filters the list of poses once for each player (a third of the steps). Joining them once and
   leaving out each player's own 10 bytes would stop the cost from growing with the square of the players.
2. `decode_pose` reads each number through `Binary.read_i16_be` (a fifth of the steps). Reading the two bytes directly
   would be cheaper.
3. Each edit is one send for each player. Gathering those of a tick would save much of that CPU, and cost up to 50 ms
   of latency.
