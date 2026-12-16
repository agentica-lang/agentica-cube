"""Joins the server like a ClassiCube client and checks that it answers with its identification (packet 0x00)."""

import socket
import sys
import time

PROTOCOL_VERSION = 7
PACKET_SIZE = 131


def padded(text: str) -> bytes:
    return text.encode("ascii").ljust(64, b" ")


def read_exactly(sock: socket.socket, size: int) -> bytes:
    data = b""
    while len(data) < size:
        chunk = sock.recv(size - len(data))
        if not chunk:
            raise ConnectionError(f"the server closed the connection after {len(data)} of {size} bytes")
        data += chunk
    return data


def handshake(host: str, port: int) -> bytes:
    with socket.create_connection((host, port), timeout=5) as sock:
        sock.settimeout(10)
        sock.sendall(bytes([0x00, PROTOCOL_VERSION]) + padded("ci_probe") + padded("") + b"\x00")
        return read_exactly(sock, PACKET_SIZE)


def main() -> int:
    host, port = sys.argv[1], int(sys.argv[2])
    deadline = time.monotonic() + 90
    while True:
        try:
            reply = handshake(host, port)
            break
        except OSError as error:
            if time.monotonic() > deadline:
                print(f"no answer from {host}:{port}: {error}", file=sys.stderr)
                return 1
            time.sleep(1)
    if reply[0] != 0x00 or reply[1] != PROTOCOL_VERSION:
        print(f"unexpected reply: {reply[:2].hex()}", file=sys.stderr)
        return 1
    print(f"server identification: name={reply[2:66].decode('ascii').strip()!r} motd={reply[66:130].decode('ascii').strip()!r}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
