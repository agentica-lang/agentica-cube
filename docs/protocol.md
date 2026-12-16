# The protocol

Classic 0.30, protocol version 7, as ClassiCube speaks it without extensions (CPE). Only version 7 is accepted.

What the server relies on. Checked in December 2026 against the wiki page
[Classic server protocol](https://minecraft.wiki/w/Classic_server_protocol) (the specification), a second rendering of
the old wiki.vg page (<https://wikivg.booky.dev/Classic_Protocol>), and the source of ClassiCube
([`src/Protocol.c`](https://github.com/ClassiCube/ClassiCube/blob/master/src/Protocol.c),
[`src/World.h`](https://github.com/ClassiCube/ClassiCube/blob/master/src/World.h),
[`src/Server.c`](https://github.com/ClassiCube/ClassiCube/blob/master/src/Server.c)), read as data.

## Packets

| Id   | Packet                | Dir | Size | Fields (after the id byte)                                  |
| ---- | --------------------- | --- | ---- | ----------------------------------------------------------- |
| 0x00 | Identification        | C>S | 131  | version, name (64), key (64), unused                        |
| 0x05 | Set Block             | C>S | 9    | x, y, z (shorts), mode (1 create, 0 destroy), block         |
| 0x08 | Position, orientation | C>S | 10   | player id (always 255), x, y, z (shorts), yaw, pitch        |
| 0x0d | Message               | C>S | 66   | unused (0xFF), text (64)                                    |
| 0x00 | Server Identification | S>C | 131  | version, name (64), MOTD (64), user type (0x64 op, 0x00)    |
| 0x01 | Ping                  | S>C | 1    | none                                                        |
| 0x02 | Level Initialize      | S>C | 1    | none                                                        |
| 0x03 | Level Data Chunk      | S>C | 1028 | length (short), data (1024, zero padded), percent (byte)    |
| 0x04 | Level Finalize        | S>C | 7    | x size, y size (height), z size (shorts)                    |
| 0x06 | Set Block             | S>C | 8    | x, y, z (shorts), block                                     |
| 0x07 | Spawn Player          | S>C | 74   | id (signed), name (64), x, y, z (shorts), yaw, pitch        |
| 0x08 | Teleport              | S>C | 10   | id (signed; negative: the receiver), x, y, z, yaw, pitch    |
| 0x09 | Position+orientation  | S>C | 7    | id, dx, dy, dz (signed bytes), yaw, pitch                   |
| 0x0a | Position update       | S>C | 5    | id, dx, dy, dz (signed bytes)                               |
| 0x0b | Orientation update    | S>C | 4    | id, yaw, pitch                                              |
| 0x0c | Despawn Player        | S>C | 2    | id                                                          |
| 0x0d | Message               | S>C | 66   | id (signed), text (64)                                      |
| 0x0e | Disconnect            | S>C | 65   | reason (64)                                                 |
| 0x0f | Update User Type      | S>C | 2    | user type                                                   |

## Facts

- Sizes include the id byte. Neither page states totals; they are the sum of the fields. For the server packets,
  every size matches the table of `Net_Set` calls in ClassiCube. The client packets and the 131 of the handshake are
  derived from the fields (the 131 is also in a comment of `Protocol.c`).
- Strings are 64 bytes padded with spaces (0x20) on the right. Integers are big-endian (ClassiCube reads them with
  its `_BE` helpers). Positions are fixed point with 5 fractional bits: the short is the coordinate times 32.
  Angles are one byte; ClassiCube uses 256 steps for a full turn (`ExtMath.h`).
- Coordinates go x, y, z with y up. The block array is `(y * length + z) * width + x` (ClassiCube `World_Pack`).
- A player's own id is 255, which is -1 as a signed byte. The server never tells a client its own id.
  The codec holds every player id as the byte 0 to 255, so the id of a notice or of the player itself is 255.
- The level is a gzip stream of a 4-byte big-endian block count followed by the blocks, cut in chunks of at most
  1024 bytes. A chunk's length field gives its real size; the rest is zero padding.
- A client reports its eye height: ClassiCube sends `y * 32 + 51`, and the page says a standing teleport is
  `y * 32 + 51`.
- The y of another player means the same: for a 0x07 or 0x08 about a player that is not the receiver, ClassiCube
  subtracts the same 51 (`Classic_ReadAbsoluteLocation`, on absolute updates only) and the result is the feet. Only the
  receiver's own id (255) gets 22 more, to match what the original client does. So the server relays the y a client
  sent as it is, and a player stands on the ground for the others. ClassiCube also smooths an absolute 0x08 of another
  player over a few ticks (`LU_POS_ABSOLUTE_SMOOTH`, `Classic_EntityTeleport`), and puts the entity at once for 0x07.
- Block ids of the original Classic are 0 to 49 (`BLOCK_MAX_ORIGINAL` in ClassiCube's `BlockID.h`).
- ClassiCube sends one position packet per physics tick once it has received a first position, also when idle. It
  puts 0x42 in the last byte of the identification when its CPE support is on. It starts the CPE exchange only after
  the server's `ExtInfo`, so a server that never sends one stays on plain Classic (`CPE_SendCpeExtInfoReply`). It
  disconnects after 30 seconds without data from the server (`src/Server.c`), so the server must ping.

## Where the sources disagree

- Strings: the protocol wiki says US-ASCII; the wiki.vg rendering says UTF-8. The server sends printable ASCII
  (0x20 to 0x7E) only and accepts only that in a name; in a message any other byte becomes `?`. How
  ClassiCube encodes other characters on the wire is not verified.
- Block order: the protocol wiki does not say; the wiki.vg rendering and ClassiCube agree (x fastest, then z, then y).
- Chat sender id: the protocol wiki says ids of 127 or more get a yellow prefix; ClassiCube without CPE does this
  only for 255. Players get ids 0 to 126 and server notices use 255, which satisfies both.
- Self id: the wiki.vg rendering says some clients accept any negative id. The server uses 255 only.
- Angles: the protocol wiki says a byte value of 255 is 360 degrees; ClassiCube divides the circle in 256 steps.
  The server keeps the byte it receives and never converts, so the difference does not matter.
- Last chunk: the wiki.vg rendering says to strip trailing zeros; the length field is exact, and ClassiCube uses it.
