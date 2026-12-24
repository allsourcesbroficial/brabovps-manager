#!/usr/bin/env python3
# HCR Server - implementacao original do BraboVPS Manager
# Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal
# Ponte HCR (HTTP/Custom Relay) -> SSH local, para clientes compativeis
# (ex.: HTTP Custom com transporte HCR). Somente biblioteca padrao do
# Python 3. Sem dependencia de instalador ou binario de terceiros.
#
# Formato no fio (fatos publicos do protocolo HCR v1):
#   requisicao: [code:1][versao:1=1][sessionId:16][authKey:32]
#               [seq:8 BE][payloadLen:4 BE][payload mascarado]  (62 bytes)
#   resposta:   [status:1][versao:1=1][seq:8 BE][payloadLen:4 BE]
#               [payload mascarado]                              (14 bytes)
#   codes: 1=CONNECT 2=DATA(upload) 3=POLL(download) 4=ACK 5=CLOSE 6=PING
#   status: 0=OK 1=POLL_DATA 2=POLL_TIMEOUT 3=CLOSED 4=ERROR
#   mascara: keystream SHA-256 em modo CTR; semente de 30 bytes =
#     sessionId(16) + code(1) + seq BE(8) + direcao(1: 1=req, 2=resp)
#     + contador BE(4, comeca em 0, +1 a cada bloco de 32 bytes)
#   POLL: payload de 2 bytes BE = maxChunks (registros de ate 16 KiB).
#   seq e o offset do fluxo: DATA carrega o offset do upload; POLL pede
#   a partir do offset do download; ACK confirma ate o offset.
# O authKey nao e conferido aqui: quem autentica e o SSH dentro do
# tunel (usuario/senha da conta SSH), igual ao BHTTP proprio.
import argparse
import hashlib
import socket
import ssl
import struct
import sys
import threading
import time

CONNECT, DATA, POLL, ACK, CLOSE, PING = 1, 2, 3, 4, 5, 6
OK, POLL_DATA, POLL_TIMEOUT, CLOSED, ERROR = 0, 1, 2, 3, 4
REQ_HEADER = 62
MAX_PAYLOAD = 262144
CHUNK = 16384
SESSION_TTL = 1800
POLL_WAIT = 25.0


def mask(data, sid, code, seq, response):
    if not data:
        return data
    seed = sid + bytes([code]) + struct.pack(">Q", seq) + \
        bytes([2 if response else 1])
    out = bytearray(len(data))
    counter = 0
    offset = 0
    while offset < len(data):
        key = hashlib.sha256(seed + struct.pack(">I", counter)).digest()
        end = min(offset + 32, len(data))
        for i in range(offset, end):
            out[i] = data[i] ^ key[i - offset]
        offset = end
        counter += 1
    return bytes(out)


class Session:
    """Fluxo entre o cliente HCR e o alvo (SSH local)."""

    def __init__(self, sid, target_host, target_port):
        self.sid = sid
        self.sock = socket.create_connection((target_host, target_port),
                                             timeout=15)
        self.sock.settimeout(None)
        self.buf = bytearray()      # download ainda nao confirmado
        self.base = 0               # offset do primeiro byte de buf
        self.up_next = 0            # proximo offset de upload esperado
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

    def write(self, seq, data):
        """Upload com offset: corta duplicado, aceita o restante."""
        self.last = time.time()
        if seq + len(data) <= self.up_next:
            return self.up_next
        if seq < self.up_next:
            data = data[self.up_next - seq:]
        if data:
            self.sock.sendall(data)
            self.up_next += len(data)
        return self.up_next

    def poll(self, seq, max_chunks, wait):
        """Devolve lista de (offset, dados) a partir de seq."""
        deadline = time.time() + wait
        with self.cond:
            while True:
                start = max(seq, self.base)
                avail = self.base + len(self.buf) - start
                if avail > 0:
                    out = []
                    pos = start
                    for _ in range(max(1, max_chunks)):
                        piece = bytes(self.buf[pos - self.base:
                                               pos - self.base + CHUNK])
                        if not piece:
                            break
                        out.append((pos, piece))
                        pos += len(piece)
                    self.last = time.time()
                    return out
                if self.closed:
                    return None
                remaining = deadline - time.time()
                if remaining <= 0:
                    return []
                self.cond.wait(remaining)

    def ack(self, seq):
        self.last = time.time()
        with self.cond:
            cut = min(max(seq - self.base, 0), len(self.buf))
            if cut:
                del self.buf[:cut]
                self.base += cut

    def close(self):
        self.closed = True
        try:
            self.sock.close()
        except OSError:
            pass
        with self.cond:
            self.cond.notify_all()


class Server:
    def __init__(self, host, port, target_host, target_port,
                 tls_cert=None, tls_key=None):
        self.host, self.port = host, port
        self.target_host, self.target_port = target_host, target_port
        self.tls_cert, self.tls_key = tls_cert, tls_key
        self.sessions = {}
        self.lock = threading.Lock()

    def get_session(self, sid, create=False):
        with self.lock:
            s = self.sessions.get(sid)
            if s is not None and s.closed and not create:
                return s
            if s is None and create:
                s = Session(sid, self.target_host, self.target_port)
                self.sessions[sid] = s
            return s

    def drop_session(self, sid):
        with self.lock:
            s = self.sessions.pop(sid, None)
        if s:
            s.close()

    def gc(self):
        while True:
            time.sleep(120)
            now = time.time()
            with self.lock:
                dead = [k for k, s in self.sessions.items()
                        if now - s.last > SESSION_TTL]
                olds = [self.sessions.pop(k) for k in dead]
            for s in olds:
                s.close()

    @staticmethod
    def recv_exact(conn, n):
        data = bytearray()
        while len(data) < n:
            chunk = conn.recv(n - len(data))
            if not chunk:
                raise ConnectionError("conexao fechada")
            data += chunk
        return bytes(data)

    def send_resp(self, conn, sid, code, status, seq, payload=b""):
        body = mask(payload, sid, code, seq, True)
        conn.sendall(bytes([status, 1]) + struct.pack(">Q", seq) +
                     struct.pack(">I", len(body)) + body)

    def handle(self, conn, addr):
        try:
            conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            while True:
                header = self.recv_exact(conn, REQ_HEADER)
                code, version = header[0], header[1]
                sid = header[2:18]
                seq = struct.unpack(">Q", header[50:58])[0]
                plen = struct.unpack(">I", header[58:62])[0]
                if version != 1 or not (CONNECT <= code <= PING) \
                        or plen > MAX_PAYLOAD:
                    self.send_resp(conn, sid, code, ERROR, seq,
                                   b"frame invalido")
                    return
                payload = mask(self.recv_exact(conn, plen), sid, code,
                               seq, False) if plen else b""

                if code == CONNECT:
                    try:
                        self.get_session(sid, create=True)
                    except OSError as exc:
                        self.send_resp(conn, sid, code, ERROR, 0,
                                       str(exc).encode())
                        continue
                    self.send_resp(conn, sid, code, OK, 0)
                elif code == PING:
                    s = self.get_session(sid)
                    if s:
                        s.last = time.time()
                    self.send_resp(conn, sid, code, OK, seq)
                elif code == CLOSE:
                    self.drop_session(sid)
                    self.send_resp(conn, sid, code, CLOSED, seq)
                    return
                else:
                    s = self.get_session(sid)
                    if s is None:
                        self.send_resp(conn, sid, code, ERROR, seq,
                                       b"sessao desconhecida")
                        continue
                    if code == DATA:
                        try:
                            nxt = s.write(seq, payload)
                        except OSError:
                            self.send_resp(conn, sid, code, CLOSED, seq)
                            continue
                        self.send_resp(conn, sid, code, OK, nxt)
                    elif code == ACK:
                        s.ack(seq)
                        self.send_resp(conn, sid, code, OK, seq)
                    elif code == POLL:
                        max_chunks = struct.unpack(">H", payload[:2])[0] \
                            if len(payload) >= 2 else 1
                        max_chunks = max(1, min(max_chunks, 64))
                        pieces = s.poll(seq, max_chunks, POLL_WAIT)
                        if pieces is None:
                            self.send_resp(conn, sid, code, CLOSED, seq)
                        elif not pieces:
                            self.send_resp(conn, sid, code,
                                           POLL_TIMEOUT, seq)
                        else:
                            for off, piece in pieces:
                                self.send_resp(conn, sid, code,
                                               POLL_DATA, off, piece)
        except (ConnectionError, OSError, struct.error) as exc:
            print(f"[hcr] {addr}: {exc}", flush=True)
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
        ctx = None
        if self.tls_cert:
            ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
            ctx.load_cert_chain(self.tls_cert, self.tls_key)
        print(f"[hcr] ouvindo {self.host}:{self.port}"
              f"{' (TLS)' if ctx else ''} -> "
              f"{self.target_host}:{self.target_port}", flush=True)
        while True:
            conn, addr = srv.accept()
            if ctx:
                try:
                    conn = ctx.wrap_socket(conn, server_side=True)
                except (ssl.SSLError, OSError) as exc:
                    print(f"[hcr] TLS {addr}: {exc}", flush=True)
                    conn.close()
                    continue
            threading.Thread(target=self.handle, args=(conn, addr),
                             daemon=True).start()


def main():
    ap = argparse.ArgumentParser(description="HCR Server - Autor: @VEM_BRABO")
    ap.add_argument("--host", default="0.0.0.0")
    ap.add_argument("--port", type=int, default=8880)
    ap.add_argument("--target-host", default="127.0.0.1")
    ap.add_argument("--target-port", type=int, default=22)
    ap.add_argument("--tls-cert", default="")
    ap.add_argument("--tls-key", default="")
    args = ap.parse_args()
    Server(args.host, args.port, args.target_host, args.target_port,
           args.tls_cert or None, args.tls_key or None).serve()


if __name__ == "__main__":
    sys.exit(main())
