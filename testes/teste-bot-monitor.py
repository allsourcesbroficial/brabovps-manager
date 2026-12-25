#!/usr/bin/env python3
# Teste do bot BraboVPS 2.6.0 sem token e sem Telegram de verdade.
# Extrai o bot embutido no brabovps.sh e exercita as funcoes puras:
# marcos de vencimento, cooldown, contas sem segredos, MarkdownV2,
# config do SSH (arquivo separado) e validade da licenca.
# Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal
import base64, datetime, json, os, pathlib, sys, tempfile

RAIZ = pathlib.Path(__file__).resolve().parent.parent
tmp = tempfile.mkdtemp(prefix="brabovps-teste-bot-")
base = pathlib.Path(tmp) / "brabovps"
loja = pathlib.Path(tmp) / "loja"
painel = pathlib.Path(tmp) / "painel"
(base / "dados").mkdir(parents=True)
loja.mkdir(); painel.mkdir()
hoje = datetime.date(2026, 12, 24)

def ts(dias):
    return int(datetime.datetime.combine(hoje + datetime.timedelta(days=dias),
                                         datetime.time()).timestamp())

# Contas: gerenciador (7 dias), loja (1 dia, com servidor) e vencida.
(base / "dados" / "usuarios.db").write_text(
    f"cliente7|{(hoje + datetime.timedelta(days=7)).isoformat()}|1|2026-12-01\n"
    f"vencido|{(hoje - datetime.timedelta(days=2)).isoformat()}|1|2026-11-01\n")
(loja / "loja.json").write_text(json.dumps({
    "settings": {"livepix_token": "SEGREDO-NAO-PODE-APARECER"},
    "accounts": [{"username": "cliente_loja", "expires_at": ts(1),
                  "server": "vps2", "password_hash": "hash-secreto",
                  "contact": "contato-secreto"}],
    "plans": [], "orders": [], "resellers": []}))
# Licenca da loja vencendo em 3 dias (so validade/plano sao lidos).
payload = base64.urlsafe_b64encode(json.dumps(
    {"license_id": "lic_secreta", "install_id": "inst_secreta",
     "plan_name": "Loja 30 dias", "expires_at": ts(3)}).encode()).decode().rstrip("=")
(loja / "license.token").write_text(f"v1.{payload}.assinatura")
# Sistema: conta com expiracao em 3 dias (senha nunca lida/mostrada).
dias_epoch = (hoje + datetime.timedelta(days=3) - datetime.date(1970, 1, 1)).days
pathlib.Path(tmp, "passwd").write_text("clientesis:x:1001:1001::/home/clientesis:/bin/false\n")
pathlib.Path(tmp, "shadow").write_text(f"clientesis:$6$hashsecreto:20000:0:99999:7::{dias_epoch}:\n")

os.environ.update({
    "BRABOVPS_BOT_TESTE": "1", "TELEGRAM_TOKEN": "teste", "TELEGRAM_ADMIN_ID": "42",
    "BRABOVPS_BASE": str(base), "BRABOVPS_LOJA_BASE": str(loja),
    "BRABOVPS_PAINEL_BASE": str(painel),
    "BRABOVPS_PASSWD": str(pathlib.Path(tmp, "passwd")),
    "BRABOVPS_SHADOW": str(pathlib.Path(tmp, "shadow")),
})
fonte = (RAIZ / "brabovps.sh").read_text()
ini = fonte.index("# Bot Telegram BraboVPS")
ini = fonte.rindex("#!/usr/bin/env python3", 0, ini)
fim = fonte.index("\nPY\n", ini)
ns = {"__name__": "bot_teste"}
exec(compile(fonte[ini:fim], "bot.py", "exec"), ns)

falhas = []
def confere(nome, condicao):
    print(("OK  " if condicao else "FALHA ") + nome)
    if not condicao:
        falhas.append(nome)

confere("semver maior", ns["semver_maior"]("2.6.0", "2.5.2")
        and not ns["semver_maior"]("2.5.2", "2.6.0")
        and not ns["semver_maior"]("1.2.0", "1.2.0"))
confere("marcos 7/3/1/0/vencido",
        [ns["marco_vencimento"](d) for d in (7, 3, 1, 0, -1, 5)]
        == ["7", "3", "1", "0", "vencido", None])
estado = {"avisos": {}}
confere("cooldown libera e depois segura",
        ns["cooldown_ok"](estado, "disco:alerta", 1000, 3600))
ns["marcar_aviso"](estado, "disco:alerta", 1000)
confere("cooldown segura repeticao",
        not ns["cooldown_ok"](estado, "disco:alerta", 2000, 3600)
        and ns["cooldown_ok"](estado, "disco:alerta", 5000, 3600))
contas = ns["coletar_contas"]()
nomes = {c["usuario"] for c in contas}
confere("contas das tres fontes",
        nomes == {"cliente7", "vencido", "cliente_loja", "clientesis"})
confere("servidor da conta da loja",
        any(c["usuario"] == "cliente_loja" and c["servidor"] == "vps2" for c in contas))
estado = {"avisos": {}}
msgs = ns["avisos_vencimento_contas"](estado, hoje, 1000.0)
texto = "\n".join(msgs)
confere("avisos agrupados por marco com usuario mascarado",
        len(msgs) == 4 and "cl***7" in texto
        and "cliente7" not in texto and "cliente_loja" not in texto
        and "vencido" not in texto)
confere("sem segredo nos avisos", "SEGREDO" not in texto
        and "hash-secreto" not in texto and "contato-secreto" not in texto
        and "hashsecreto" not in texto)
msgs2 = ns["avisos_vencimento_contas"](estado, hoje, 2000.0)
confere("mesmo marco nao repete", msgs2 == [])
# Renovacao rearma: validade nova gera aviso novo no marco.
renovada = [{"usuario": "cliente7", "validade": hoje + datetime.timedelta(days=3),
             "servidor": "", "fonte": "teste"}]
confere("renovacao rearma o aviso",
        len(ns["avisos_vencimento_contas"](estado, hoje, 3000.0, renovada)) == 1)
confere("markdown escapa especiais",
        ns["esc"]("a_b.c!d") == "a\\_b\\.c\\!d" and ns["code"]("a`b") == "a\\`b")
confere("config ssh arquivo separado vence",
        ns["config_ssh_de_textos"]("PermitRootLogin",
            ["# comentario\nPermitRootLogin yes\n", "PermitRootLogin no\n"]) == "yes")
info = ns["licenca_validade"](str(loja / "license.token"))
confere("licenca so validade e plano",
        info["validade"] == hoje + datetime.timedelta(days=3)
        and info["plano"] == "Loja 30 dias")
estado = {"avisos": {}}
msgs = ns["avisos_certificado_licenca"](estado, hoje, 1000.0)
confere("aviso de licenca sem identificador",
        len(msgs) == 1 and "lic_secreta" not in msgs[0]
        and "inst_secreta" not in msgs[0])
cfg = ns["ler_config_monitor"]("MONITOR=0\nDISCO_ALERTA=80\nINTERVALO_SEG=10\n")
confere("config do monitor com limites",
        cfg["MONITOR"] == 0 and cfg["DISCO_ALERTA"] == 80
        and cfg["INTERVALO_SEG"] == 60)
# Disco: alerta uma vez, critico depois, recuperacao.
estado = {"avisos": {}, "recursos": {}}
cfg = ns["ler_config_monitor"]("")
rec = {"disco_pct": 90, "memoria_pct": 10, "load1": 0, "cpus": 2}
confere("disco alerta", len(ns["avisos_recursos"](estado, 1000.0, cfg, rec)) == 1)
confere("disco nao repete", ns["avisos_recursos"](estado, 1100.0, cfg, rec) == [])
rec["disco_pct"] = 97
confere("disco critico", len(ns["avisos_recursos"](estado, 1200.0, cfg, rec)) == 1)
rec["disco_pct"] = 40
confere("disco recuperado",
        "recuperado" in ns["avisos_recursos"](estado, 1300.0, cfg, rec)[0])
# Estado salvo com permissao 600.
ns["salvar_estado"]({"avisos": {}})
modo = oct(os.stat(ns["ESTADO_ARQ"]).st_mode)[-3:]
confere("estado do monitor 600", modo == "600")
# Callback de quem nao e admin nao e respondido (leitura do codigo).
confere("answerCallback somente admin",
        fonte.index("if not ADMIN or chat!=ADMIN") <
        fonte.index('api("answerCallbackQuery"'))
confere("bot nunca pede senha de root",
        "Nunca envie a senha do root" in fonte and "menu 16" in fonte)

print()
if falhas:
    print("FALHOU:", ", ".join(falhas)); sys.exit(1)
print("TODOS OS TESTES DO BOT PASSARAM")
