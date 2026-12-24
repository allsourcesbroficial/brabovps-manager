#!/usr/bin/env python3
# Teste HCR BraboVPS - Autor: @VEM_BRABO
# Sobe alvo eco + servidor HCR locais e exercita o protocolo:
# CONNECT, DATA (upload com offset e duplicado), POLL (download em
# registros), ACK, PING, CLOSE, frame invalido e TLS.
import hashlib
import os
import socket
import ssl
import struct
import subprocess
import sys
import threading
import time

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SERVER = os.path.join(BASE, "modulos", "hcr-server.py")
SID = bytes(range(16))
AUTH = b"\x00" * 32


def mask(data, code, seq, response):
    seed = SID + bytes([code]) + struct.pack(">Q", seq) + \
        bytes([2 if response else 1])
    out = bytearray(len(data))
    counter = offset = 0
    while offset < len(data):
        key = hashlib.sha256(seed + struct.pack(">I", counter)).digest()
        end = min(offset + 32, len(data))
        for i in range(offset, end):
            out[i] = data[i] ^ key[i - offset]
        offset, counter = end, counter + 1
    return bytes(out)


def frame(code, seq=0, payload=b""):
    return bytes([code, 1]) + SID + AUTH + struct.pack(">Q", seq) + \
        struct.pack(">I", len(payload)) + mask(payload, code, seq, False)


def recv_exact(conn, n):
    data = bytearray()
    while len(data) < n:
        chunk = conn.recv(n - len(data))
        assert chunk, "conexao fechada"
        data += chunk
    return bytes(data)


def read_resp(conn, code):
    head = recv_exact(conn, 14)
    status, version = head[0], head[1]
    seq = struct.unpack(">Q", head[2:10])[0]
    plen = struct.unpack(">I", head[10:14])[0]
    assert version == 1 and plen <= 262144, (version, plen)
    payload = mask(recv_exact(conn, plen), code, seq, True) if plen else b""
    return status, seq, payload


def echo_target(port):
    srv = socket.socket()
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", port))
    srv.listen(5)
    srv.settimeout(30)

    def handle(c):
        c.sendall(b"SSH-2.0-teste\r\n")
        try:
            while True:
                d = c.recv(65536)
                if not d:
                    break
                c.sendall(d)
        except OSError:
            pass
        c.close()

    while True:
        try:
            c, _ = srv.accept()
        except (socket.timeout, OSError):
            return
        threading.Thread(target=handle, args=(c,), daemon=True).start()


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


def run_suite(port, use_tls=False):
    raw = socket.create_connection(("127.0.0.1", port), timeout=10)
    if use_tls:
        ctx = ssl._create_unverified_context()
        conn = ctx.wrap_socket(raw, server_hostname="localhost")
    else:
        conn = raw
    # CONNECT
    conn.sendall(frame(1))
    status, seq, _ = read_resp(conn, 1)
    assert (status, seq) == (0, 0), (status, seq)
    # POLL banner do alvo
    conn.sendall(frame(3, 0, struct.pack(">H", 4)))
    status, seq, payload = read_resp(conn, 3)
    assert status == 1 and seq == 0 and payload == b"SSH-2.0-teste\r\n", \
        (status, seq, payload)
    got = len(payload)
    # DATA upload grande (65.000 bytes) em dois frames + duplicado
    data = bytes((i * 7) % 251 for i in range(65000))
    conn.sendall(frame(2, 0, data[:40000]))
    status, seq, _ = read_resp(conn, 2)
    assert (status, seq) == (0, 40000), (status, seq)
    conn.sendall(frame(2, 0, data[:40000]))  # duplicado: nao repete
    status, seq, _ = read_resp(conn, 2)
    assert (status, seq) == (0, 40000), (status, seq)
    conn.sendall(frame(2, 40000, data[40000:]))
    status, seq, _ = read_resp(conn, 2)
    assert (status, seq) == (0, 65000), (status, seq)
    # POLL download completo em registros de ate 16 KiB
    received = bytearray()
    offset = got
    while len(received) < len(data):
        conn.sendall(frame(3, offset, struct.pack(">H", 8)))
        # servidor pode mandar varios registros; le ate cobrir ou timeout curto
        conn.settimeout(3)
        try:
            while True:
                status, seq, payload = read_resp(conn, 3)
                assert status == 1 and seq == offset, (status, seq, offset)
                assert len(payload) <= 16384
                received += payload
                offset += len(payload)
                if len(received) >= len(data):
                    break
        except (socket.timeout, TimeoutError):
            pass
        conn.settimeout(10)
    assert bytes(received) == data, "eco divergente"
    # ACK + PING
    conn.sendall(frame(4, offset))
    status, seq, _ = read_resp(conn, 4)
    assert (status, seq) == (0, offset)
    conn.sendall(frame(6, 123))
    status, seq, _ = read_resp(conn, 6)
    assert (status, seq) == (0, 123)
    # CLOSE
    conn.sendall(frame(5, offset))
    status, seq, _ = read_resp(conn, 5)
    assert status == 3, status
    conn.close()
    # frame invalido e recusado
    bad = socket.create_connection(("127.0.0.1", port), timeout=10)
    if use_tls:
        bad = ssl._create_unverified_context().wrap_socket(
            bad, server_hostname="localhost")
    bad.sendall(bytes([9, 1]) + SID + AUTH + struct.pack(">Q", 0) +
                struct.pack(">I", 0))
    status, _, _ = read_resp(bad, 9)
    assert status == 4, status
    bad.close()


def main():
    target_port, hcr_port, tls_port = free_port(), free_port(), free_port()
    threading.Thread(target=echo_target, args=(target_port,),
                     daemon=True).start()
    procs = []
    try:
        procs.append(subprocess.Popen(
            [sys.executable, SERVER, "--host", "127.0.0.1",
             "--port", str(hcr_port), "--target-port", str(target_port)]))
        cert = "/tmp/hcr-teste-cert.pem"
        key = "/tmp/hcr-teste-key.pem"
        subprocess.run(["openssl", "req", "-x509", "-nodes", "-days", "1",
                        "-newkey", "rsa:2048", "-keyout", key, "-out", cert,
                        "-subj", "/CN=localhost"],
                       check=True, capture_output=True)
        procs.append(subprocess.Popen(
            [sys.executable, SERVER, "--host", "127.0.0.1",
             "--port", str(tls_port), "--target-port", str(target_port),
             "--tls-cert", cert, "--tls-key", key]))
        for p in (hcr_port, tls_port):
            for _ in range(50):
                try:
                    socket.create_connection(("127.0.0.1", p),
                                             timeout=1).close()
                    break
                except OSError:
                    time.sleep(0.1)
        run_suite(hcr_port)
        print("HCR plain: OK (connect/poll/data 65000B/ack/ping/close/invalido)")
        run_suite(tls_port, use_tls=True)
        print("HCR TLS: OK")
    finally:
        for p in procs:
            p.terminate()


if __name__ == "__main__":
    main()
