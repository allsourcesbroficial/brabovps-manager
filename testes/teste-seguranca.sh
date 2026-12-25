#!/usr/bin/env bash
# Guardas de seguranca BraboVPS 2.6.0 (auditoria: sem spyware,
# telemetria oculta, minerador, backdoor, chave plantada, usuario
# fantasma nem senha padrao). Este teste FALHA se o codigo ganhar:
# mineracao, useradd fora dos pontos conhecidos, URL externa nao
# aprovada ou escrita em sudoers/authorized_keys/cron/hosts.
# Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal
set -uo pipefail
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
python3 - "$RAIZ" <<'PYEOF'
import pathlib, re, sys
raiz = pathlib.Path(sys.argv[1])
arquivos = [raiz/"brabovps.sh", raiz/"modulos/instalar-fastdns.sh",
            raiz/"modulos/bhttp-server.py", raiz/"modulos/hcr-server.py"]
falhas = []
def confere(nome, cond):
    print(("OK   " if cond else "FALHA ") + nome)
    if not cond: falhas.append(nome)

textos = {a: a.read_text(errors="replace") for a in arquivos}
tudo = "\n".join(textos.values())

# 1) Mineracao / pool / moeda: nenhum termo conhecido.
mineracao = re.compile(r"xmrig|cpuminer|minerd|stratum\+|nicehash|monero|"
                       r"mining[- ]?pool|pool\.mine|hashrate|cryptonight", re.I)
confere("sem mineracao/pool", not mineracao.search(tudo))

# 2) useradd somente nos pontos conhecidos (funcao dona da conta).
permitidos = {"criar_usuario", "garantir_conta_tunel", "criar_conta_ssh",
              "painel_pro_instalar", "loja_ssh_instalar"}
fora = []
for arq, texto in textos.items():
    funcao = "(topo)"
    for n, linha in enumerate(texto.splitlines(), 1):
        m = re.match(r"^([a-z_][a-z0-9_]*)\(\)\{", linha)
        if m: funcao = m.group(1)
        if re.search(r"\buseradd\b", linha) and funcao not in permitidos:
            fora.append(f"{arq.name}:{n} em {funcao}")
confere("useradd so nos pontos conhecidos " + str(fora), not fora)

# 3) URLs externas: somente hosts aprovados.
aprovados = {"raw.githubusercontent.com", "github.com", "t.me",
             "api.telegram.org", "api.ipify.org", "www.bamsoftware.com",
             "livepix.gg", "www.livepix.cc", "livepix.cc",
             "127.0.0.1", "SEU-DOMINIO", "SEU-DOMINIO-DE-LICENCAS"}
hosts = set()
for m in re.finditer(r"https?://([A-Za-z0-9._-]+)", tudo):
    hosts.add(m.group(1))
confere("URLs externas aprovadas " + str(sorted(hosts - aprovados)),
        hosts <= aprovados)

# 4) Nenhuma escrita em sudoers, chave SSH plantada, cron ou hosts.
proibido = re.compile(
    r"(>>?|tee|install|cp|mv|sed\s+-i)[^\n]*"
    r"(sudoers|authorized_keys|/etc/cron|crontab|/etc/hosts\b)", re.I)
confere("sem escrita sudoers/authorized_keys/cron/hosts",
        not proibido.search(tudo))

# 5) Correcoes especificas da auditoria continuam no codigo.
principal = textos[raiz/"brabovps.sh"]
fastdns = textos[raiz/"modulos/instalar-fastdns.sh"]
confere("assinatura nunca degrada para so hash",
        "conferindo so o SHA-256" not in principal
        and "garantir_openssl" in principal)
confere("monitor do bot nasce desligado",
        'cfg={"MONITOR":0,' in principal
        and "printf 'MONITOR=0" in principal)
confere("dnstt com commit fixado e conferido",
        re.search(r'DNSTT_COMMIT="[0-9a-f]{40}"', fastdns) is not None
        and "rev-parse HEAD" in fastdns)
confere("units PRO expandem variaveis (heredoc sem aspas)",
        "<<'UNIT'" not in principal)
confere("BHTTP grava so a propria unit (nao mistura HCR)",
        "brabovps-bhttp.service\" $SYSTEMD_DIR" not in principal
        and "brabovps-bhttp.service $SYSTEMD_DIR" not in principal)
confere("relatorio de suporte com mktemp",
        'mktemp "${TMPDIR:-/tmp}/brabovps-relatorio-erro' in principal)
confere("cache de IP publico", "cache-ip-publico" in principal)
confere("conta de tunel com colisao/reservado/confirmacao",
        "garantir_conta_tunel" in principal
        and "REDEFINIR $u" in principal
        and "nome_reservado" in principal
        and "tratar_conta_antiga" in fastdns)
confere("desinstalacao com preservar vs limpeza completa",
        "LIMPEZA COMPLETA" in principal and "PERDE LICENCA" in principal)
confere("pagina de privacidade no menu",
        "O QUE SAI DA VPS" in principal and "--privacidade" in principal)
confere("journal do Telegram mascarado",
        "mascarar_texto(saida)" in principal)

print()
if falhas:
    print("FALHOU:", ", ".join(falhas)); sys.exit(1)
print("TODOS OS TESTES DE SEGURANCA PASSARAM")
PYEOF
