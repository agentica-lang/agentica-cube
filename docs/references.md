# References and licences

But for the terrain generator, the code in this repository is written from the protocol, not from these projects.
Their licences were read in December 2026 in the default branch of each repository.

| Reference | Used for | Licence |
| --- | --- | --- |
| [ClassiCube](https://github.com/ClassiCube/ClassiCube) (C client) | the client we test with; its source shows how a real client reads and writes the protocol; its map generator is copied in `native/classicube/` | BSD 3-clause text in `license.txt` (GitHub shows "Other") |
| [cserver](https://github.com/igor725/cserver) (C server) | a second view of a small server's structure; run by `make bench` with `--server cserver` for the comparison in [benchmarks.md](benchmarks.md) | MIT |
| [MCGalaxy](https://github.com/ClassiCube/MCGalaxy) (C# server) | a view of a complete server's features; run by `make bench` with `--server mcgalaxy` for the comparison in [benchmarks.md](benchmarks.md) | GPL 3 (`LICENSE`); `LICENSE.txt` adds MIT-style terms of MCForge and the BSD 3-clause licence of fNbt |
| [.NET 8](https://dot.net) | runs MCGalaxy's .NET build in the comparison; not part of this project | MIT |
| [Classic server protocol](https://minecraft.wiki/w/Classic_server_protocol) | the protocol specification | text under CC BY-NC-SA 3.0 |

All of them may be read and studied. Do not copy code or text from them: the MCGalaxy code is GPL, the wiki text is
share-alike and non-commercial, and this project is MIT. ClassiCube and cserver permit copying with their notices, but
the only thing copied is the terrain generator of ClassiCube, in `native/classicube/`: its
[README](../native/classicube/README.md) has the source, the commit and the changes, and its licence is beside it.
The facts used from them are cited in [protocol.md](protocol.md).
