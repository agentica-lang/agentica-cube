"""Joins the server like a ClassiCube client, for the CI job of the image.

    docker_handshake.py HOST PORT --name NAME [--set-block X Y Z BLOCK | --expect-block X Y Z BLOCK]

It checks the server identification (packet 0x00) and the name in it, and reads the level. With --set-block it places a
block before it leaves; with --expect-block it fails unless that block is in the level it was sent.
"""

import argparse
import gzip
import socket
import sys
import time

PROTOCOL_VERSION = 7
SERVER_PACKET_SIZES = {
    0x00: 131, 0x01: 1, 0x02: 1, 0x03: 1028, 0x04: 7, 0x06: 8, 0x07: 74, 0x08: 10, 0x0A: 5, 0x0B: 4, 0x0C: 2, 0x0D: 66
}
DISCONNECT = 0x0E
DISCONNECT_SIZE = 65


class Disconnected(Exception):
    pass


def text(field: bytes) -> str:
    return field.decode("ascii", errors="replace").rstrip()


def padded(value: str) -> bytes:
    return value.encode("ascii").ljust(64, b" ")


def read_exactly(sock: socket.socket, size: int) -> bytes:
    data = b""
    while len(data) < size:
        chunk = sock.recv(size - len(data))
        if not chunk:
            raise ConnectionError(f"the server closed the connection after {len(data)} of {size} bytes")
        data += chunk
    return data


def read_packet(sock: socket.socket) -> bytes:
    packet_id = read_exactly(sock, 1)[0]
    if packet_id == DISCONNECT:
        raise Disconnected(text(read_exactly(sock, DISCONNECT_SIZE - 1)))
    if packet_id not in SERVER_PACKET_SIZES:
        raise ValueError(f"unexpected packet {packet_id:#04x}")
    return bytes([packet_id]) + read_exactly(sock, SERVER_PACKET_SIZES[packet_id] - 1)


def read_level(sock: socket.socket) -> tuple[bytes, tuple[int, int, int]]:
    compressed = b""
    while True:
        packet = read_packet(sock)
        if packet[0] == 0x03:
            compressed += packet[3 : 3 + int.from_bytes(packet[1:3], "big")]
        elif packet[0] == 0x04:
            width, height, length = (int.from_bytes(packet[1 + 2 * i : 3 + 2 * i], "big") for i in range(3))
            return gzip.decompress(compressed)[4:], (width, height, length)


def set_block(sock: socket.socket, x: int, y: int, z: int, block: int) -> None:
    packet = bytes([0x05]) + b"".join(v.to_bytes(2, "big") for v in (x, y, z)) + bytes([1, block])
    sock.sendall(packet)


def join(host: str, port: int, args: argparse.Namespace) -> None:
    with socket.create_connection((host, port), timeout=5) as sock:
        sock.settimeout(20)
        sock.sendall(bytes([0x00, PROTOCOL_VERSION]) + padded("ci_probe") + padded("") + b"\x00")
        hello = read_packet(sock)
        if hello[0] != 0x00 or hello[1] != PROTOCOL_VERSION:
            raise ValueError(f"unexpected reply: {hello[:2].hex()}")
        name = text(hello[2:66])
        if name != args.name:
            raise ValueError(f"the server is called {name!r}, not {args.name!r}")
        print(f"server identification: name={name!r} motd={text(hello[66:130])!r}")

        blocks, (width, _height, length) = read_level(sock)
        print(f"level of {len(blocks)} blocks")
        if args.set_block:
            x, y, z, block = args.set_block
            set_block(sock, x, y, z, block)
            time.sleep(1)
            print(f"placed block {block} at {x} {y} {z}")
        if args.expect_block:
            x, y, z, block = args.expect_block
            found = blocks[(y * length + z) * width + x]
            if found != block:
                raise ValueError(f"block at {x} {y} {z} is {found}, expected {block}")
            print(f"block {block} is at {x} {y} {z}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("host")
    parser.add_argument("port", type=int)
    parser.add_argument("--name", required=True)
    parser.add_argument("--set-block", type=int, nargs=4, metavar=("X", "Y", "Z", "BLOCK"))
    parser.add_argument("--expect-block", type=int, nargs=4, metavar=("X", "Y", "Z", "BLOCK"))
    args = parser.parse_args()

    deadline = time.monotonic() + 90
    while True:
        try:
            join(args.host, args.port, args)
            return 0
        except Disconnected as error:
            print(f"the server disconnected the client: {error}", file=sys.stderr)
            return 1
        except ValueError as error:
            print(error, file=sys.stderr)
            return 1
        except OSError as error:
            if time.monotonic() > deadline:
                print(f"no answer from {args.host}:{args.port}: {error}", file=sys.stderr)
                return 1
            time.sleep(1)


if __name__ == "__main__":
    sys.exit(main())
