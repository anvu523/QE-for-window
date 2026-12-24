"""Minimal i-PI server: checks the Winsock port of Modules/sockets.c.

Starts pw.x as an i-PI client on a free local port, sends it two geometries
and prints the energies and forces that come back.

usage: ipi_server.py PW_EXE INPUT
"""
import socket
import struct
import subprocess
import sys

HALF_A = 5.10  # half the lattice constant of tests/smoke/si2.in, bohr
CELL = [[-HALF_A, 0, HALF_A], [0, HALF_A, HALF_A], [-HALF_A, HALF_A, 0]]


def recv(conn, n):
    data = b""
    while len(data) < n:
        part = conn.recv(n - len(data))
        if not part:
            raise RuntimeError("pw.x closed the connection")
        data += part
    return data


def send_msg(conn, text):
    conn.sendall(text.ljust(12).encode())


def status(conn):
    send_msg(conn, "STATUS")
    return recv(conn, 12).decode().strip()


def inverse(m):
    (a, b, c), (d, e, f), (g, h, i) = m
    det = a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
    return [[(e * i - f * h) / det, (c * h - b * i) / det, (b * f - c * e) / det],
            [(f * g - d * i) / det, (a * i - c * g) / det, (c * d - a * f) / det],
            [(d * h - e * g) / det, (b * g - a * h) / det, (a * e - b * d) / det]]


def evaluate(conn, pos):
    st = status(conn)
    if st == "NEEDINIT":
        send_msg(conn, "INIT")
        conn.sendall(struct.pack("<ii", 0, 1) + b"\0")
        st = status(conn)
    if st != "READY":
        raise RuntimeError(f"unexpected status {st!r}")
    # i-PI sends the transposed cell matrix (one vector per column, C order)
    flat = [CELL[j][i] for i in range(3) for j in range(3)]
    inv = inverse(CELL)
    iflat = [inv[j][i] for i in range(3) for j in range(3)]
    send_msg(conn, "POSDATA")
    conn.sendall(struct.pack("<9d", *flat) + struct.pack("<9d", *iflat))
    conn.sendall(struct.pack("<i", len(pos)))
    conn.sendall(struct.pack(f"<{3 * len(pos)}d", *[x for p in pos for x in p]))
    st = status(conn)
    if st != "HAVEDATA":
        raise RuntimeError(f"unexpected status {st!r}")
    send_msg(conn, "GETFORCE")
    if recv(conn, 12).decode().strip() != "FORCEREADY":
        raise RuntimeError("no FORCEREADY")
    energy, = struct.unpack("<d", recv(conn, 8))
    nat, = struct.unpack("<i", recv(conn, 4))
    forces = struct.unpack(f"<{3 * nat}d", recv(conn, 24 * nat))
    recv(conn, 72)  # virial
    extra, = struct.unpack("<i", recv(conn, 4))
    recv(conn, extra)
    return energy, forces


def main():
    exe, inp = sys.argv[1:3]
    srv = socket.create_server(("127.0.0.1", 0))
    srv.settimeout(1)
    port = srv.getsockname()[1]
    with open("ipi_pw.out", "w") as out:
        p = subprocess.Popen([exe, "--ipi", f"127.0.0.1:{port}", "-in", inp],
                             stdout=out, stderr=subprocess.STDOUT)
        try:
            for _ in range(120):
                try:
                    conn, _addr = srv.accept()
                    break
                except TimeoutError:
                    if p.poll() is not None:
                        raise RuntimeError(f"pw.x stopped, exit code {p.returncode}")
            else:
                raise RuntimeError("pw.x did not connect")
            conn.settimeout(240)
            q = 0.5 * HALF_A
            for dx in (0.0, 0.1):
                e, f = evaluate(conn, [(0.0, 0.0, 0.0), (q + dx, q, q)])
                print(f"dx={dx:.1f}  E = {2 * e:.8f} Ry  F1x = {2 * f[0]:.8f} Ry/bohr")
            conn.close()
            p.wait(60)
        finally:
            if p.poll() is None:
                p.kill()


main()
