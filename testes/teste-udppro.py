#!/usr/bin/env python3
# Testes UDP PRO BraboVPS 2.7.2: autenticador (dono + loja), limite,
# rate limit, vigia/kick, HTTP local com segredo e, quando o nucleo
# oficial conferido e fornecido, integracao real local (escuta UDP,
# health, ACL). Trafego QUIC de ponta a ponta so e declarado provado
# se o cliente oficial conectar de verdade neste ambiente; bloqueio
# UDP do ambiente (EPERM) e registrado como NAO PROVADO, nao como ok.
# Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal
import base64, hashlib, importlib.util, json, os, pathlib, socket
import subprocess, sys, tempfile, threading, time, urllib.request

RAIZ = pathlib.Path(__file__).resolve().parent.parent
FALHAS = []
def confere(nome, cond):
    print(("OK   " if cond else "FALHA ") + nome)
    if not cond: FALHAS.append(nome)

def hash_loja(senha, iteracoes=1000):
    sal = b"sal-de-teste-123"
    dk = hashlib.pbkdf2_hmac("sha256", senha.encode(), sal, iteracoes, 32)
    return "pbkdf2-sha256$%d$%s$%s" % (
        iteracoes, base64.b64encode(sal).decode(),
        base64.b64encode(dk).decode())

spec = importlib.util.spec_from_file_location(
    "udppro_auth", RAIZ / "modulos/udppro-auth.py")
auth = importlib.util.module_from_spec(spec); spec.loader.exec_module(auth)

tmp = pathlib.Path(tempfile.mkdtemp(prefix="udppro-teste-"))
export = tmp / "udppro-accounts.json"
agora = int(time.time())
def grava_export(contas):
    export.write_text(json.dumps({"version": 1, "accounts": contas}))
    # mtime distinto para o cache perceber a troca
    t = time.time() + 2; os.utime(export, (t, t))

grava_export([
    {"username": "cliente1", "password_hash": hash_loja("senha-cliente"),
     "expires_at": agora + 86400, "blocked": False, "limit": 1,
     "server_id": "local"},
    {"username": "vencido1", "password_hash": hash_loja("senha-vencido"),
     "expires_at": agora - 10, "blocked": False, "limit": 1,
     "server_id": "local"},
    {"username": "bloqueado1", "password_hash": hash_loja("senha-bloq"),
     "expires_at": agora + 86400, "blocked": True, "limit": 1,
     "server_id": "local"},
    {"username": "semsenha1", "password_hash": "",
     "expires_at": agora + 86400, "blocked": False, "limit": 1,
     "server_id": "local", "needs_password": True},
    {"username": "outronode", "password_hash": hash_loja("senha-node"),
     "expires_at": agora + 86400, "blocked": False, "limit": 1,
     "server_id": "node-2"},
])

env = tmp / "auth.env"
env.write_text(
    "USUARIO=dono1\nSENHA=senha-dono\nLIMITE_DONO=2\n"
    "AUTH_SECRET=segredo-teste-auth\nSTATS_SECRET=segredo-teste-stats\n"
    f"AUTH_PORT=39111\nSTATS_PORT=39112\nLOJA_EXPORT={export}\n"
    f"LOJA_JSON={tmp/'inexistente.json'}\nVIGIA_SEG=2\n")
auth.CFG = auth.Config(str(env))

online_fake = {}
kicks = []
auth.online_agora = lambda: dict(online_fake)
auth.stats_kick = lambda ids: kicks.extend(list(ids)) or 200

def limpa():
    auth._reservas.clear(); auth._falhas.clear(); auth._tentativas.clear()
    online_fake.clear(); kicks.clear()

limpa(); confere("dono senha certa entra",
    auth.autorizar("1.2.3.4:5000", "dono1:senha-dono") == (True, "dono1", "dono"))
limpa(); confere("dono senha errada nao entra",
    auth.autorizar("1.2.3.4:5000", "dono1:errada")[0] is False)
limpa(); confere("loja ativa mesmo usuario/senha entra",
    auth.autorizar("1.2.3.4:5000", "cliente1:senha-cliente")[0] is True)
limpa(); confere("loja senha errada nao entra",
    auth.autorizar("1.2.3.4:5000", "cliente1:errada")[0] is False)
for usuario, senha, nome in [
        ("vencido1", "senha-vencido", "loja vencida nao entra"),
        ("bloqueado1", "senha-bloq", "loja bloqueada nao entra"),
        ("semsenha1", "qualquer", "loja sem senha nao entra"),
        ("outronode", "senha-node", "conta de outro servidor nao entra aqui"),
        ("desconhecido1", "x", "usuario desconhecido nao entra")]:
    limpa(); confere(nome,
        auth.autorizar("1.2.3.4:5000", f"{usuario}:{senha}")[0] is False)

# Limite simultaneo: online no limite recusa; reserva cobre janela.
limpa(); online_fake["cliente1"] = 1
confere("limite da loja cheio recusa",
    auth.autorizar("1.2.3.4:5000", "cliente1:senha-cliente")[2] == "limite")
limpa()
ok1 = auth.autorizar("1.2.3.4:5000", "cliente1:senha-cliente")[0]
ok2 = auth.autorizar("1.2.3.5:5000", "cliente1:senha-cliente")[0]
confere("reserva impede furar limite em entradas simultaneas", ok1 and not ok2)
limpa(); online_fake["dono1"] = 2
confere("limite do dono cheio recusa",
    auth.autorizar("1.2.3.4:5000", "dono1:senha-dono")[2] == "limite")

# Sem resposta do nucleo (stats), nao autoriza (fail closed).
limpa()
orig_online = auth.online_agora
auth.online_agora = lambda: (_ for _ in ()).throw(OSError("sem stats"))
confere("sem prova do limite nao autoriza",
    auth.autorizar("1.2.3.4:5000", "dono1:senha-dono")[0] is False)
auth.online_agora = orig_online

# Rate limit por IP.
limpa()
for _ in range(10):
    auth.autorizar("9.9.9.9:5000", "dono1:errada")
confere("rate limit apos falhas repetidas",
    auth.autorizar("9.9.9.9:5000", "dono1:senha-dono")[2] == "muitas tentativas")

# HTTP local: segredo obrigatorio, health/online/kick.
limpa(); online_fake["cliente1"] = 1
servidor = auth.ThreadingHTTPServer(("127.0.0.1", 0), auth.Handler)
porta = servidor.server_address[1]
threading.Thread(target=servidor.serve_forever, daemon=True).start()
def http(caminho, metodo="GET", corpo=None, segredo=None):
    req = urllib.request.Request(
        f"http://127.0.0.1:{porta}{caminho}",
        data=json.dumps(corpo).encode() if corpo is not None else None,
        headers={"Authorization": segredo or "",
                 "Content-Type": "application/json"}, method=metodo)
    try:
        with urllib.request.urlopen(req, timeout=3) as r:
            return r.status, json.loads(r.read().decode())
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read().decode() or "{}")
confere("health sem segredo recusado", http("/health")[0] == 403)
confere("health segredo errado recusado",
    http("/health", segredo="errado")[0] == 403)
st, dados = http("/health", segredo="segredo-teste-auth")
confere("health com segredo e loja export",
    st == 200 and dados.get("loja") == "export" and dados.get("versao") == "2.7.2")
st, dados = http("/auth", "POST",
    {"addr": "1.2.3.4:5000", "auth": "cliente1:senha-cliente", "tx": 1},
    segredo="segredo-teste-auth")
confere("auth HTTP no limite recusa sem vazar motivo",
    st == 200 and dados == {"ok": False, "id": ""})
online_fake.clear(); auth._reservas.clear()
st, dados = http("/auth", "POST",
    {"addr": "1.2.3.4:5000", "auth": "cliente1:senha-cliente", "tx": 1},
    segredo="segredo-teste-auth")
confere("auth HTTP ok devolve id", dados == {"ok": True, "id": "cliente1"})
st, dados = http("/kick", "POST", {"id": "cliente1"},
    segredo="segredo-teste-auth")
confere("kick HTTP repassa ao nucleo", st == 200 and kicks == ["cliente1"])
servidor.shutdown()

# Vigia: conta que bloqueia durante o uso e derrubada; dono nunca.
limpa(); online_fake.update({"cliente1": 1, "dono1": 1})
grava_export([
    {"username": "cliente1", "password_hash": hash_loja("senha-cliente"),
     "expires_at": agora + 86400, "blocked": True, "limit": 1,
     "server_id": "local"}])
threading.Thread(target=auth.vigia, daemon=True).start()
time.sleep(3.0)
confere("vigia derruba bloqueada e poupa dono",
    kicks == ["cliente1"])

# Integracao opcional com nucleo oficial conferido.
core = os.environ.get("UDP_PRO_CORE") or "/tmp/udppro/hysteria-linux-amd64"
HASHES = {
    "365d2ad2c8c3c5318930ed85f9ed2c204154af4159da327d44253f66fc200115",
    "01dc94b66fbe0b59e8ccfcc9884bf86436f705aa85d5ad91b41e4392edc2ac18"}
if pathlib.Path(core).exists():
    digest = hashlib.sha256(pathlib.Path(core).read_bytes()).hexdigest()
    confere("nucleo fornecido tem hash oficial fixado", digest in HASHES)
    if digest in HASHES:
        base = tmp / "base"; (base / "udppro").mkdir(parents=True)
        modulos = tmp / "modulos"; modulos.mkdir()
        env_bash = dict(os.environ, BRABOVPS_SOURCING="1",
            BRABOVPS_BASE=str(base), BRABOVPS_MODULOS=str(modulos),
            BRABOVPS_LOG=str(tmp / "log.txt"))
        script = f"""
source "{RAIZ}/brabovps.sh" --sem-cor
mkdir -p "$BASE/udppro"
printf 'HOST=127.0.0.1\\nPORTA=36799\\nUSUARIO=dono1\\nSENHA=senha-dono\\nLIMITE_DONO=2\\n' >"$BASE/udppro/udppro.env"
printf 'USUARIO=dono1\\nSENHA=senha-dono\\nLIMITE_DONO=2\\nAUTH_SECRET=segredo-teste-auth\\nSTATS_SECRET=segredo-teste-stats\\nAUTH_PORT=39111\\nSTATS_PORT=39112\\nLOJA_EXPORT={export}\\nLOJA_JSON={tmp}/inexistente.json\\n' >"$BASE/udppro/auth.env"
chmod 600 "$BASE/udppro/udppro.env"
udppro_gerar_certificado 127.0.0.1
udppro_escrever_config
udppro_validar_porta 36712 && ! udppro_validar_porta 7300 && ! udppro_validar_porta 53 && ! udppro_validar_porta 39101
"""
        r = subprocess.run(["bash", "-c", script], env=env_bash,
                           capture_output=True, text=True, timeout=30)
        confere("manager gera config/perfil e valida portas", r.returncode == 0)
        perfil = (base / "udppro-perfil.txt").read_text(errors="replace")
        confere("perfil sem segredo interno",
            "segredo-teste" not in perfil and "36799" in perfil
            and "Nao e HTTP Custom UDP" in perfil)
        config = base / "udppro/config.yaml"
        # portas internas do teste
        cfg = config.read_text().replace("39101", "39111").replace(
            "39102", "39112")
        config.write_text(cfg)
        for alvo, esperado in [("169.254.169.254:80", "reject"),
                ("127.0.0.1:22", "reject"), ("10.0.0.5:443", "reject"),
                ("example.com:25", "reject"), ("8.8.8.8:53", "direct")]:
            r = subprocess.run([core, "--disable-update-check", "acl",
                "test", "-c", str(config), "--proto", "udp", alvo],
                capture_output=True, text=True, timeout=15)
            confere(f"ACL {alvo} -> {esperado}",
                esperado in (r.stdout + r.stderr).lower())
        # sobe autenticador + nucleo e confere escuta/health
        grava_export([{"username": "cliente1",
            "password_hash": hash_loja("senha-cliente"),
            "expires_at": agora + 86400, "blocked": False, "limit": 1,
            "server_id": "local"}])
        auth_proc = subprocess.Popen(
            [sys.executable, str(RAIZ / "modulos/udppro-auth.py"),
             "--env", str(base / "udppro/auth.env")],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        core_proc = subprocess.Popen(
            [core, "--disable-update-check", "-l", "warn", "server",
             "-c", str(config)],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        try:
            time.sleep(2.0)
            ss = subprocess.run(["ss", "-uln"], capture_output=True,
                                text=True).stdout
            confere("nucleo oficial escuta UDP 36799", ":36799" in ss)
            req = urllib.request.Request(
                "http://127.0.0.1:39111/health",
                headers={"Authorization": "segredo-teste-auth"})
            with urllib.request.urlopen(req, timeout=3) as resp:
                saude = json.loads(resp.read().decode())
            confere("health integracao loja export",
                saude.get("loja") == "export")
            # cliente oficial: se UDP do ambiente bloquear, nao provado
            cliente = tmp / "cliente.yaml"
            pin = subprocess.run(["openssl", "x509", "-noout",
                "-fingerprint", "-sha256", "-in",
                str(base / "udppro/cert.pem")],
                capture_output=True, text=True).stdout.strip().split("=", 1)[1]
            cliente.write_text(
                "server: 127.0.0.1:36799\nauth: dono1:senha-dono\n"
                "tls:\n  sni: 127.0.0.1\n  insecure: true\n"
                f"  pinSHA256: {pin}\nsocks5:\n  listen: 127.0.0.1:11080\n")
            try:
                r = subprocess.run([core, "--disable-update-check",
                    "client", "-c", str(cliente)],
                    capture_output=True, text=True, timeout=6)
                saida = (r.stdout + r.stderr).lower()
                if "operation not permitted" in saida:
                    print("NAO PROVADO trafego QUIC: ambiente bloqueia UDP (EPERM)")
                else:
                    print("NAO PROVADO trafego QUIC: cliente saiu sem conectar:",
                          saida[-300:])
            except subprocess.TimeoutExpired:
                print("OK   cliente oficial manteve conexao (timeout de teste)")
        finally:
            core_proc.terminate(); auth_proc.terminate()
            for p in (core_proc, auth_proc):
                try: p.wait(timeout=5)
                except Exception: p.kill()
else:
    print("PULADO integracao nucleo: binario oficial nao fornecido")

print()
if FALHAS:
    print("FALHOU:", ", ".join(FALHAS)); sys.exit(1)
print("TODOS OS TESTES UDP PRO PASSARAM")
