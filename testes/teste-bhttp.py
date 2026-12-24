#!/usr/bin/env python3
# Teste local BHP1/BHP2 contra modulos/bhttp-server.py (sem rede externa).
# Autor: @VEM_BRABO
import hashlib, os, socket, struct, subprocess, sys, threading, time

BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
PROBE, UPLOAD, BATCH, ACK, LANE = 0, 1, 3, 4, 5

def crypt(data, sid, mode, seq, response):
    if not data: return data
    seed = sid + bytes([mode]) + struct.pack(">q", seq) + bytes([1 if response else 0])
    out = bytearray(len(data)); counter = offset = 0
    while offset < len(data):
        key = hashlib.sha256(seed + struct.pack(">i", counter)).digest()
        end = min(offset + 32, len(data))
        for i in range(offset, end): out[i] = data[i] ^ key[i - offset]
        offset, counter = end, counter + 1
    return bytes(out)

def frame(sid, mode, seq, clear, value=None):
    p = crypt(clear, sid, mode, seq, False)
    return bytes([mode]) + sid + struct.pack(">q", seq) + \
        struct.pack(">i", len(p) if value is None else value) + p

def recv_exact(c, n):
    d = bytearray()
    while len(d) < n:
        x = c.recv(n - len(d))
        assert x, "conexao fechada"
        d += x
    return bytes(d)

def read_resp(c):
    h = recv_exact(c, 5)
    return h[0], recv_exact(c, struct.unpack(">i", h[1:5])[0])

def echo_server(port):
    srv = socket.socket(); srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("127.0.0.1", port)); srv.listen(8)
    while True:
        c, _ = srv.accept()
        def echo(c=c):
            c.sendall(b"SSH-2.0-teste\r\n")
            while True:
                d = c.recv(65536)
                if not d: break
                c.sendall(d)
            c.close()
        threading.Thread(target=echo, daemon=True).start()

def download(sid, down, seq):
    clear = struct.pack(">i", 32768) + struct.pack(">h", 4)
    down.sendall(frame(sid, BATCH, seq, clear))
    got = b""
    for i in range(4):
        status, body = read_resp(down)
        assert status == 2, f"BATCH status {status}"
        ln = struct.unpack(">i", body[:4])[0]
        got += crypt(body[4:4 + ln], sid, BATCH, seq + i, True)
    down.sendall(frame(sid, ACK, seq + 3, b"", value=0))
    status, _ = read_resp(down); assert status == 0
    return got

def teste_versao(versao, payload_http=False):
    sid = os.urandom(16)
    def abrir():
        c = socket.create_connection(("127.0.0.1", 18081), timeout=10)
        if payload_http:
            c.sendall(b"GET http://exemplo/ HTTP/1.1\r\nHost: exemplo\r\n\r\n")
            resp = b""
            while b"\r\n\r\n" not in resp: resp += c.recv(4096)
            assert b"200" in resp, resp
        return c
    # probe
    with abrir() as c:
        clear = bytearray(10)
        clear[:4] = b"BHP2" if versao == 2 else b"BHP1"
        clear[4] = versao
        if versao == 1: clear[5] = UPLOAD
        c.sendall(frame(sid, PROBE, 0, bytes(clear)))
        status, body = read_resp(c); assert status == 0
        assert crypt(body, sid, PROBE, 0, True)[:4] == clear[:4]
    up, down = abrir(), abrir()
    if versao == 2:
        for sock, role, lane in ((up, 1, 1), (down, 2, 2)):
            clear = bytearray(12); clear[:4] = b"BLN2"; clear[4] = 2; clear[5] = role
            struct.pack_into(">i", clear, 8, lane)
            sock.sendall(frame(sid, LANE, lane, bytes(clear)))
            status, body = read_resp(sock); assert status == 0
            assert crypt(body, sid, LANE, lane, True)[:4] == b"BOK2"
    else:
        up.sendall(frame(sid, UPLOAD, 0, b""))
        status, _ = read_resp(up); assert status == 0
    banner = download(sid, down, 0)
    assert banner.startswith(b"SSH-2.0"), banner
    msg = ("ola-bhttp-v%d-" % versao).encode() * 5000  # > 32 KiB, varios frames
    seq = 0
    for i in range(0, len(msg), 32768):
        up.sendall(frame(sid, UPLOAD, seq, msg[i:i + 32768])); seq += 1
        status, _ = read_resp(up); assert status == 0
    recebido, dseq = b"", 4
    while len(recebido) < len(msg):
        recebido += download(sid, down, dseq); dseq += 4
    assert recebido == msg, (len(recebido), len(msg))
    up.close(); down.close()
    print(f"BHP{versao} payload_http={payload_http}: OK ({len(msg)} bytes eco)")

def main():
    threading.Thread(target=echo_server, args=(18022,), daemon=True).start()
    proc = subprocess.Popen([sys.executable,
        os.path.join(BASE, "modulos", "bhttp-server.py"),
        "--port", "18081", "--target-port", "18022"])
    try:
        for _ in range(50):
            try:
                socket.create_connection(("127.0.0.1", 18081), timeout=1).close(); break
            except OSError: time.sleep(0.1)
        teste_versao(2)
        teste_versao(2, payload_http=True)
        teste_versao(1)
        print("TODOS OS TESTES BHTTP OK")
    finally:
        proc.terminate()

if __name__ == "__main__":
    main()
