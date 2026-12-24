#!/usr/bin/env python3
# BHTTP Server (BHP1/BHP2) - implementacao original do BraboVPS Manager
# Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal
# Ponte BHTTP -> SSH local. Sem dependencia de instalador de terceiros:
# somente biblioteca padrao do Python 3.
#
# Formato no fio (compativel com o cliente BhttpClient do autor):
#   frame cliente->servidor: [mode:1][sessionId:16][seq:8 BE][value:4 BE][payload]
#   payload mascarado com keystream SHA-256(sessionId|mode|seq|direcao|contador)
#   resposta servidor->cliente: [status:1][len:4 BE][body]
#   modes: 0=PROBE 1=UPLOAD 2=DOWNLOAD 3=BATCH 4=ACK 5=LANE
#   status: 0=OK 1=ERRO 2=DATA (body = [dataLen:4 BE][dados mascarados])
import argparse
import hashlib
import socket
import struct
import sys
import threading
import time

PROBE, UPLOAD, DOWNLOAD, BATCH, ACK, LANE = 0, 1, 2, 3, 4, 5
STATUS_OK, STATUS_ERROR, STATUS_DATA = 0, 1, 2
MAX_PAYLOAD = 512 * 1024 + 64
SESSION_TTL = 1800


def crypt(data, sid, mode, seq, response):
    if not data:
        return data
    seed = sid + bytes([mode]) + struct.pack(">q", seq) + bytes([1 if response else 0])
    out = bytearray(len(data))
    counter = 0
    offset = 0
    while offset < len(data):
        key = hashlib.sha256(seed + struct.pack(">i", counter)).digest()
        end = min(offset + 32, len(data))
        for i in range(offset, end):
            out[i] = data[i] ^ key[i - offset]
        offset = end
        counter += 1
    return bytes(out)


class Session:
    def __init__(self, sid, target_host, target_port):
        self.sid = sid
        self.sock = socket.create_connection((target_host, target_port), timeout=15)
        self.sock.settimeout(None)
        self.buf = bytearray()
        self.cond = threading.Condition()
        self.closed = False
        self.last = time.time()
        threading.Thread(target=self._reader, daemon=True).start()

    def _reader(self):
        try:
            while True:
                data = self.sock.recv(65536)
                if not data:
                    break
                with self.cond:
                    self.buf += data
                    self.cond.notify_all()
        except OSError:
            pass
        with self.cond:
            self.closed = True
            self.cond.notify_all()

    def write(self, data):
        self.last = time.time()
        self.sock.sendall(data)

    def read_upto(self, n, timeout):
        """Espera ate timeout por dados; devolve ate n bytes (pode ser vazio)."""
        deadline = time.time() + timeout
        with self.cond:
            while not self.buf and not self.closed:
                remaining = deadline - time.time()
                if remaining <= 0:
                    break
                self.cond.wait(remaining)
            out = bytes(self.buf[:n])
            del self.buf[:n]
            self.last = time.time()
            return out

    def close(self):
        self.closed = True
        try:
            self.sock.close()
        except OSError:
            pass


class Server:
    def __init__(self, host, port, target_host, target_port):
        self.host, self.port = host, port
        self.target_host, self.target_port = target_host, target_port
        self.sessions = {}
        self.lock = threading.Lock()

    def get_session(self, sid, create=True):
        with self.lock:
            s = self.sessions.get(sid)
            if s is not None and s.closed:
                del self.sessions[sid]
                s = None
            if s is None and create:
                s = Session(sid, self.target_host, self.target_port)
                self.sessions[sid] = s
            return s

    def gc(self):
        while True:
            time.sleep(120)
            now = time.time()
            with self.lock:
                for sid in [k for k, s in self.sessions.items()
                            if s.closed or now - s.last > SESSION_TTL]:
                    self.sessions.pop(sid).close()

    @staticmethod
    def recv_exact(conn, n):
        data = bytearray()
        while len(data) < n:
            chunk = conn.recv(n - len(data))
            if not chunk:
                raise ConnectionError("conexao fechada")
            data += chunk
        return bytes(data)

    @staticmethod
    def send_resp(conn, status, body=b""):
        conn.sendall(bytes([status]) + struct.pack(">i", len(body)) + body)

    def http_cover(self, conn, first):
        """Se o cliente mandou payload HTTP, responde a cobertura e consome
        os cabecalhos. Devolve os bytes ja lidos do primeiro frame (se o
        primeiro byte ja era um mode BHTTP valido)."""
        if first[0] <= LANE:
            return first
        data = bytearray(first)
        conn.settimeout(10)
        while b"\r\n\r\n" not in data and len(data) < 65536:
            chunk = conn.recv(4096)
            if not chunk:
                break
            data += chunk
        conn.settimeout(None)
        conn.sendall(b"HTTP/1.1 200 OK\r\nContent-Length: 0\r\n"
                     b"Connection: keep-alive\r\n\r\n")
        # bytes apos o fim dos cabecalhos ja pertencem ao primeiro frame
        idx = data.find(b"\r\n\r\n")
        return bytes(data[idx + 4:]) if idx >= 0 else b""

    def handle(self, conn, addr):
        pending = b""
        try:
            conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            first = conn.recv(1)
            if not first:
                return
            pending = self.http_cover(conn, first)
            while True:
                header = pending + self.recv_exact(conn, 29 - len(pending)) \
                    if len(pending) < 29 else pending[:29]
                extra = pending[29:] if len(pending) > 29 else b""
                pending = b""
                mode = header[0]
                sid = header[1:17]
                seq = struct.unpack(">q", header[17:25])[0]
                value = struct.unpack(">i", header[25:29])[0]
                if mode > LANE or value < 0 or value > MAX_PAYLOAD:
                    self.send_resp(conn, STATUS_ERROR, b"frame invalido")
                    return
                payload = extra
                if len(payload) < value:
                    payload += self.recv_exact(conn, value - len(payload))
                pending = payload[value:]
                payload = payload[:value]
                clear = crypt(payload, sid, mode, seq, False)

                if mode == PROBE:
                    magic = b"BHP2" if clear[:4] == b"BHP2" else b"BHP1"
                    resp = magic + bytes([2 if magic == b"BHP2" else 1]) + b"\x00" * 5
                    self.send_resp(conn, STATUS_OK, crypt(resp, sid, PROBE, seq, True))
                elif mode == LANE:
                    self.get_session(sid)
                    resp = b"BOK2" + clear[4:12].ljust(8, b"\x00")
                    self.send_resp(conn, STATUS_OK, crypt(resp, sid, LANE, seq, True))
                elif mode == UPLOAD:
                    session = self.get_session(sid)
                    if clear:
                        session.write(clear)
                    self.send_resp(conn, STATUS_OK)
                elif mode == BATCH:
                    session = self.get_session(sid)
                    chunk = struct.unpack(">i", clear[0:4])[0] if len(clear) >= 4 else 32768
                    count = struct.unpack(">h", clear[4:6])[0] if len(clear) >= 6 else 4
                    chunk = max(1, min(chunk, 512 * 1024))
                    count = max(1, min(count, 16))
                    for i in range(count):
                        # primeira fatia espera um pouco; as demais sao imediatas
                        data = session.read_upto(chunk, 2.0 if i == 0 else 0)
                        body = struct.pack(">i", len(data)) + \
                            crypt(data, sid, BATCH, seq + i, True)
                        self.send_resp(conn, STATUS_DATA, body)
                elif mode == DOWNLOAD:
                    session = self.get_session(sid)
                    data = session.read_upto(32768, 2.0)
                    body = struct.pack(">i", len(data)) + \
                        crypt(data, sid, DOWNLOAD, seq, True)
                    self.send_resp(conn, STATUS_DATA, body)
                elif mode == ACK:
                    self.send_resp(conn, STATUS_OK)
        except (ConnectionError, OSError, struct.error) as exc:
            print(f"[bhttp] {addr}: {exc}", flush=True)
        finally:
            try:
                conn.close()
            except OSError:
                pass

    def serve(self):
        threading.Thread(target=self.gc, daemon=True).start()
        srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        srv.bind((self.host, self.port))
        srv.listen(256)
        print(f"[bhttp] ouvindo {self.host}:{self.port} -> "
              f"{self.target_host}:{self.target_port}", flush=True)
        while True:
            conn, addr = srv.accept()
            threading.Thread(target=self.handle, args=(conn, addr),
                             daemon=True).start()


def main():
    ap = argparse.ArgumentParser(description="BHTTP Server - Autor: @VEM_BRABO")
    ap.add_argument("--host", default="0.0.0.0")
    ap.add_argument("--port", type=int, default=8081)
    ap.add_argument("--target-host", default="127.0.0.1")
    ap.add_argument("--target-port", type=int, default=22)
    args = ap.parse_args()
    Server(args.host, args.port, args.target_host, args.target_port).serve()


if __name__ == "__main__":
    sys.exit(main())
