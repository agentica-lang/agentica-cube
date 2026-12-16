# Limits and ideas

## Known limits

- At most 127 players: the ids of the protocol.
- No passwords, and no limit of connections for each address
  ([packages#547](https://github.com/agentica-lang/packages/issues/547)).
- A player who reconnects before the server has seen the old connection end is refused as "name already in use".
- A crash loses the edits since the last save, 5 seconds by default. No other program can open the file of the world
  while the server runs.
- If the file of the world is deleted while the server runs, the saves go to the deleted file and are lost.
- Water and lava do not flow, and there are no commands.

## Not checked by hand with ClassiCube

Flying far, breaking the bottom layer, a typed accent, and a message that starts with `/`. The tests cover
the bottom layer and the accent on the side of the server.

## Ideas

In no order, and none decided:

- The Classic Protocol Extensions ([CPE](https://cpe-wg.github.io/wiki.vg-spec/)).
- Accounts (the mppass check) and the public server list.
- The web client, which needs a WebSocket in front of the same protocol.
- A RocksDB store, when its package is released.
- Commands and operators, water that flows, several worlds, backups, a configuration file, metrics, IPv6.
