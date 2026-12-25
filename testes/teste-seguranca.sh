#!/usr/bin/env bash
# Guardas de seguranca BraboVPS 2.7.1 (auditoria: sem spyware,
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
            raiz/"modulos/bhttp-server.py", raiz/"modulos/hcr-server.py",
            raiz/"modulos/udppro-auth.py"]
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
              "painel_pro_instalar", "loja_ssh_instalar", "udppro_instalar"}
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
             "127.0.0.1", "SEU-DOMINIO", "SEU-DOMINIO-DE-LICENCAS",
             "1.1.1.1"}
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

# 6) UDP PRO: nucleo oficial fixado, sem faixa ampla, sem curl|bash,
# sem compatibilidade prometida com protocolos fechados.
confere("udppro nucleo versao e hashes fixados",
        'UDPPRO_NUCLEO_VERSAO="2.14.1"' in principal
        and "365d2ad2c8c3c5318930ed85f9ed2c204154af4159da327d44253f66fc200115" in principal
        and "01dc94b66fbe0b59e8ccfcc9884bf86436f705aa85d5ad91b41e4392edc2ac18" in principal
        and "github.com/HyNetworks/hysteria/releases/download" in principal)
confere("udppro sem faixa ampla/DNAT nem curl pipe shell",
        not re.search(r"1:65535|1-65535|DNAT[^\n]*65535", principal)
        and not re.search(r"curl[^|\n]*\|\s*(ba)?sh", tudo))
confere("udppro nao promete HTTP Custom UDP/ZIVPN",
        "Nao e HTTP Custom UDP" in principal
        and "compativel com HTTP Custom UDP nem" in principal
        and not re.search(r"funciona no ZIVPN|suporta ZIVPN|aceita ZIVPN", tudo, re.I))
confere("udppro porta unica padrao e ACL",
        "UDPPRO_PORTA_PADRAO=36712" in principal
        and "169.254.0.0/16" in principal and "dst.port == 25" in principal)
confere("udppro autenticador so local",
        "127.0.0.1" in textos[raiz/"modulos/udppro-auth.py"]
        and "0.0.0.0" not in textos[raiz/"modulos/udppro-auth.py"])
confere("backup somente manual (sem cron de backup)",
        not re.search(r"crontab[^\n]*backup|backup[^\n]*automatico[^\n]*cron", tudo, re.I))

print()
if falhas:
    print("FALHOU:", ", ".join(falhas)); sys.exit(1)
print("TODOS OS TESTES DE SEGURANCA PASSARAM")
PYEOF
