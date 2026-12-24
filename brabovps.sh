#!/usr/bin/env bash
# BraboVPS Manager 1.2.0 - codigo original
# Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal
# Gerenciador de VPS: SSH, protocolos, FastDNS e BHTTP proprios, painel, bot, firewall e diagnostico.
set -uo pipefail
VERSAO="1.2.0"; AUTOR="@VEM_BRABO"; CANAL="https://t.me/allsourcesbr_canal"
BASE="/etc/brabovps"; DADOS="$BASE/dados"; LOG="/var/log/brabovps.log"
BHTTP_REPO="https://github.com/Wyr-Hub/HTTP-Tweak-Server-Installer.git"
BHTTP_DIR="/opt/brabovps/http-tweak-server"
FASTDNS_LOCAL="/opt/brabovps/modulos/instalar-fastdns.sh"
FASTDNS_URL="https://raw.githubusercontent.com/allsourcesbroficial/fastdns-instalador/main/instalar-fastdns.sh"
SELF_URL="https://raw.githubusercontent.com/allsourcesbroficial/brabovps-manager/main/brabovps.sh"
SIMULAR=0; SEM_COR=0
for a in "$@"; do case "$a" in --simular|--sim) SIMULAR=1;; --sem-cor) SEM_COR=1;; esac; done
if [ "$SEM_COR" = 1 ] || [ -n "${NO_COLOR:-}" ] || [ ! -t 1 ]; then C=""; D=""; G=""; Y=""; R=""; B=""; N=""; else C=$'\033[36m'; D=$'\033[1m'; G=$'\033[32m'; Y=$'\033[33m'; R=$'\033[31m'; B=$'\033[34m'; N=$'\033[0m'; fi
linha(){ printf '%s\n' "${C}════════════════════════════════════════════════════════════${N}"; }
banner(){ clear 2>/dev/null || true; linha; printf '%s\n' "${D}${C}        ⚡  B R A B O  ⚡${N}"; printf '%s\n' "${Y}        VPS MANAGER  •  SSH • PROTOCOLOS • FASTDNS • BHTTP${N}"; printf '%s\n' "        Autor: ${D}$AUTOR${N}  •  Canal: $CANAL"; printf '%s\n' "        Versao $VERSAO  •  $(hostname 2>/dev/null)  •  $(date '+%d/%m/%Y %H:%M')"; linha; }
ok(){ printf '%s\n' "${G}✓${N} $*"; }; aviso(){ printf '%s\n' "${Y}⚠${N} $*"; }; erro(){ printf '%s\n' "${R}✖${N} $*"; }
pausa(){ [ "$SIMULAR" = 1 ] && return; [ -t 0 ] || return 0; printf '\nEnter para voltar...'; read -r _ </dev/tty 2>/dev/null || true; }
pergunta(){ local p="$1" v=""; printf '%s' "${Y}➤${N} $p" >/dev/tty; read -r v </dev/tty || true; printf '%s' "$v"; }
root_ok(){ [ "$(id -u)" = 0 ] || { erro "Execute com sudo: sudo brabovps"; return 1; }; }
log(){ mkdir -p "$(dirname "$LOG")" 2>/dev/null || true; printf '%s %s\n' "$(date '+%F %T')" "$*" >>"$LOG" 2>/dev/null || true; }
preparar(){ mkdir -p "$DADOS" /var/log; touch "$DADOS/usuarios.db" "$BASE/config.env"; chmod 700 "$BASE" "$DADOS"; chmod 600 "$DADOS/usuarios.db" "$BASE/config.env"; }
servico_estado(){ systemctl is-active --quiet "$1" 2>/dev/null && printf '%s' "${G}ativo${N}" || printf '%s' "${R}parado${N}"; }
instalar_pacotes(){ root_ok || return 1; export DEBIAN_FRONTEND=noninteractive; if apt-get update -qq >>"$LOG" 2>&1 && apt-get install -y -qq "$@" >>"$LOG" 2>&1; then ok "Pacotes instalados: $*"; else erro "Falha nos pacotes. Veja $LOG"; return 1; fi; }
status_geral(){ banner; printf '%s\n' "${D}ESTADO DA VPS${N}"; printf 'Sistema: '; . /etc/os-release 2>/dev/null; echo "${PRETTY_NAME:-Linux}"; echo "Kernel: $(uname -r)"; echo "Uptime: $(uptime -p 2>/dev/null)"; free -h | awk 'NR==2{print "RAM: "$3" usada de "$2}'; df -h / | awk 'NR==2{print "Disco: "$3" usado de "$2" ("$5")"}'; echo; for s in ssh dropbear stunnel4 squid openvpn wg-quick@wg0 fail2ban brabovps-painel brabovps-bot; do printf '%-22s %s\n' "$s" "$(servico_estado "$s")"; done; printf '%-22s %s\n' "bhttp:8081" "$(ss -tln 2>/dev/null | grep -q ':8081[[:space:]]' && printf '%s' "${G}ativo${N}" || printf '%s' "${R}parado${N}")"; echo; echo "Portas ouvindo:"; ss -tulnp 2>/dev/null | head -25; pausa; }
# ---------- SSH usuarios ----------
validar_usuario(){ [[ "$1" =~ ^[a-z_][a-z0-9_-]{2,30}$ ]]; }
criar_usuario(){ root_ok || return; preparar; local u p dias limite exp; u=$(pergunta "Usuario SSH: "); validar_usuario "$u" || { erro "Usuario invalido."; pausa; return; }; id "$u" >/dev/null 2>&1 && { erro "Ja existe."; pausa; return; }; p=$(pergunta "Senha: "); [ ${#p} -ge 6 ] || { erro "Senha minima 6 caracteres."; pausa; return; }; dias=$(pergunta "Dias de validade [30]: "); dias=${dias:-30}; limite=$(pergunta "Limite de conexoes [1]: "); limite=${limite:-1}; [[ "$dias" =~ ^[0-9]+$ && "$limite" =~ ^[0-9]+$ ]] || { erro "Dias/limite devem ser numeros."; pausa; return; }; exp=$(date -d "+$dias days" +%F); useradd -m -s /bin/false -e "$exp" "$u" && echo "$u:$p" | chpasswd && printf '%s|%s|%s|%s\n' "$u" "$exp" "$limite" "$(date +%F)" >>"$DADOS/usuarios.db" && ok "Usuario $u criado ate $exp (limite $limite)." || erro "Falha ao criar."; log "criou usuario $u"; pausa; }
listar_usuarios(){ banner; echo "${D}USUARIOS SSH${N}"; [ -s "$DADOS/usuarios.db" ] && column -t -s'|' "$DADOS/usuarios.db" || aviso "Nenhum usuario registrado pelo BraboVPS."; echo; echo "Conectados agora:"; who 2>/dev/null || true; pausa; }
acao_usuario(){ root_ok || return; local acao="$1" u; u=$(pergunta "Usuario: "); id "$u" >/dev/null 2>&1 || { erro "Nao existe."; pausa; return; }; case "$acao" in apagar) userdel -r "$u" 2>/dev/null; sed -i "/^$u|/d" "$DADOS/usuarios.db"; ok "Apagado $u";; bloquear) usermod -L "$u"; pkill -u "$u" 2>/dev/null || true; ok "Bloqueado $u";; desbloquear) usermod -U "$u"; ok "Desbloqueado $u";; senha) local p; p=$(pergunta "Nova senha: "); echo "$u:$p" | chpasswd && ok "Senha trocada";; renovar) local d; d=$(pergunta "Dias a partir de hoje [30]: "); d=${d:-30}; [[ "$d" =~ ^[0-9]+$ ]] || { erro "Dias devem ser numero."; pausa; return; }; chage -E "$(date -d "+$d days" +%F)" "$u"; ok "Renovado $u";; esac; pausa; }
menu_ssh(){ while true; do banner; cat <<EOF
${D}CONTAS SSH${N}
 1 Criar usuario        4 Bloquear
 2 Listar usuarios      5 Desbloquear
 3 Apagar usuario       6 Trocar senha
 7 Renovar validade     0 Voltar
EOF
 case "$(pergunta 'Escolha: ')" in 1)criar_usuario;;2)listar_usuarios;;3)acao_usuario apagar;;4)acao_usuario bloquear;;5)acao_usuario desbloquear;;6)acao_usuario senha;;7)acao_usuario renovar;;0)return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }
# ---------- Protocolos ----------
proto_instalar(){ root_ok || return; local nome="$1"; case "$nome" in
 openssh) instalar_pacotes openssh-server; systemctl enable --now ssh; ok "OpenSSH ativo na porta 22";;
 dropbear) instalar_pacotes dropbear; sed -i 's/^NO_START=.*/NO_START=0/;s/^DROPBEAR_PORT=.*/DROPBEAR_PORT=443/' /etc/default/dropbear 2>/dev/null || true; systemctl enable --now dropbear; ok "Dropbear ativo na porta 443";;
 stunnel) instalar_pacotes stunnel4 openssl; mkdir -p /etc/stunnel; [ -f /etc/stunnel/brabovps.pem ] || openssl req -x509 -nodes -days 3650 -newkey rsa:2048 -keyout /etc/stunnel/brabovps.pem -out /etc/stunnel/brabovps.pem -subj "/CN=brabovps" >/dev/null 2>&1; cat >/etc/stunnel/stunnel.conf <<'EOF'
pid=/var/run/stunnel4.pid
[ssh]
accept=8443
connect=127.0.0.1:22
cert=/etc/stunnel/brabovps.pem
EOF
 sed -i 's/^ENABLED=.*/ENABLED=1/' /etc/default/stunnel4 2>/dev/null || true; systemctl enable --now stunnel4; ok "Stunnel SSH ativo na porta 8443";;
 squid) instalar_pacotes squid; cp -n /etc/squid/squid.conf /etc/squid/squid.conf.bak 2>/dev/null || true; cat >/etc/squid/squid.conf <<'EOF'
http_port 3128
acl localnet src 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16
acl SSL_ports port 443
acl Safe_ports port 80 443 3128
http_access deny !Safe_ports
http_access allow localnet
http_access deny all
cache deny all
EOF
 systemctl enable --now squid; ok "Squid ativo na porta 3128 (somente redes locais por padrao)";;
 wireguard) instalar_pacotes wireguard qrencode; mkdir -p /etc/wireguard; chmod 700 /etc/wireguard; [ -f /etc/wireguard/server.key ] || { umask 077; wg genkey >/etc/wireguard/server.key; wg pubkey </etc/wireguard/server.key >/etc/wireguard/server.pub; }; cat >/etc/wireguard/wg0.conf <<EOF
[Interface]
Address = 10.66.66.1/24
ListenPort = 51820
PrivateKey = $(cat /etc/wireguard/server.key)
PostUp = sysctl -w net.ipv4.ip_forward=1
EOF
 chmod 600 /etc/wireguard/wg0.conf; systemctl enable --now wg-quick@wg0; ok "WireGuard ativo UDP 51820. Chave publica: $(cat /etc/wireguard/server.pub)";;
 openvpn) instalar_pacotes openvpn easy-rsa; aviso "OpenVPN instalado. Gere certificados no menu Protocolos > OpenVPN cliente."; systemctl enable openvpn 2>/dev/null || true;;
 badvpn) if apt-cache show badvpn >/dev/null 2>&1; then instalar_pacotes badvpn; ok "BadVPN instalado (udpgw conforme pacote da distro)"; else aviso "Pacote badvpn nao disponivel nesta distro; nada baixado de fonte nao confiavel."; fi;;
 esac; pausa; }
proto_acao(){ root_ok || return; local s="$1" a="$2"; systemctl "$a" "$s" 2>/dev/null && ok "$s: $a concluido" || erro "Falha em $s ($a)"; pausa; }
menu_protocolos(){ while true; do banner; cat <<EOF
${D}PROTOCOLOS${N}  (instalar / estado)
 1 OpenSSH 22        $(servico_estado ssh)
 2 Dropbear 443      $(servico_estado dropbear)
 3 Stunnel 8443      $(servico_estado stunnel4)
 4 Squid 3128        $(servico_estado squid)
 5 WireGuard 51820   $(servico_estado wg-quick@wg0)
 6 OpenVPN           $(servico_estado openvpn)
 7 BadVPN/UDPGW
 8 Reiniciar um servico
 0 Voltar
EOF
 case "$(pergunta 'Escolha: ')" in 1)proto_instalar openssh;;2)proto_instalar dropbear;;3)proto_instalar stunnel;;4)proto_instalar squid;;5)proto_instalar wireguard;;6)proto_instalar openvpn;;7)proto_instalar badvpn;;8)local s; s=$(pergunta "Servico: "); proto_acao "$s" restart;;0)return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }
# ---------- FastDNS proprio ----------
menu_fastdns(){ while true; do banner; cat <<EOF
${D}FASTDNS PROPRIO${N}  Autor: $AUTOR
 1 Instalar FastDNS (dominio proprio)
 2 Abrir gerenciador FastDNS
 3 Estado da porta 53
 0 Voltar
EOF
 case "$(pergunta 'Escolha: ')" in
 1) root_ok || continue; local d; d=$(pergunta "Dominio (ex: seudominio.com): "); if [ -f "$FASTDNS_LOCAL" ]; then bash "$FASTDNS_LOCAL" --dominio "$d"; else curl -fsSL "$FASTDNS_URL" -o /tmp/instalar-fastdns.sh && bash /tmp/instalar-fastdns.sh --dominio "$d"; fi; pausa;;
 2) if command -v fastdns >/dev/null; then fastdns; else aviso "FastDNS ainda nao instalado."; pausa; fi;;
 3) ss -tulnp 2>/dev/null | grep -E ':53[[:space:]]' || aviso "Nada ouvindo na porta 53."; pausa;;
 0)return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }
# ---------- BHTTP proprio (instalador + gerenciador) ----------
bhttp_exportar(){ root_ok || return; command -v httptweak-server >/dev/null || { aviso "BHTTP ainda nao instalado."; pausa; return; }; local dir="/root/brabovps-bhttp-perfis-$(date +%F-%H%M%S)"; mkdir -p "$dir"; chmod 700 "$dir"; if httptweak-server export "$dir"; then find "$dir" -type f -exec chmod 600 {} +; ok "Perfis BHTTP exportados: $dir"; aviso "O export contem a senha do tunel. Nao poste em grupo publico."; else erro "Falha ao exportar perfis BHTTP."; fi; pausa; }
bhttp_instalar(){ root_ok || return; local host conf; host=$(pergunta "Host BHTTP (dominio ou IPv4 da VPS): "); case "$host" in ""|*" "*|*"://"*|*"/"*) erro "Host invalido. Use dominio ou IPv4, sem https://"; pausa; return;; esac; instalar_pacotes git curl ca-certificates iproute2; mkdir -p "$(dirname "$BHTTP_DIR")"; if [ -d "$BHTTP_DIR/.git" ]; then git -C "$BHTTP_DIR" pull --ff-only || { erro "Falha ao atualizar instalador BHTTP."; pausa; return; }; else git clone --branch main --single-branch "$BHTTP_REPO" "$BHTTP_DIR" || { erro "Falha ao baixar instalador BHTTP."; pausa; return; }; fi; aviso "Plano de instalacao BHTTP (porta 8081/TCP):"; (cd "$BHTTP_DIR" && ./install.sh --host "$host" --tunnels bhttp --plan) || { erro "Plano BHTTP recusado."; pausa; return; }; conf=$(pergunta "Instalar BHTTP agora? [s/N]: "); case "$conf" in s|S|sim|SIM) ;; *) aviso "Instalacao cancelada."; pausa; return;; esac; (cd "$BHTTP_DIR" && ./install.sh --host "$host" --tunnels bhttp) || { erro "Falha na instalacao BHTTP."; pausa; return; }; if command -v ufw >/dev/null && ufw status 2>/dev/null | grep -qi "Status: active"; then ufw allow 8081/tcp; ok "UFW liberou 8081/tcp"; fi; aviso "Libere tambem 8081/TCP no firewall/painel do provedor da VPS."; httptweak-server status || true; httptweak-server verify || true; bhttp_exportar; }
menu_bhttp(){ while true; do banner; cat <<EOF
${D}BHTTP PROPRIO${N}  Autor: $AUTOR  •  Porta 8081/TCP
 1 Instalar BHTTP (host proprio)
 2 Estado e verificacao
 3 Exportar perfis do cliente
 4 Trocar usuario e gerar nova senha
 5 Reiniciar rota BHTTP
 6 Atualizar servidor BHTTP
 7 Desativar rota BHTTP
 0 Voltar
EOF
 case "$(pergunta 'Escolha: ')" in
 1)bhttp_instalar;;
 2) if command -v httptweak-server >/dev/null; then httptweak-server status || true; httptweak-server verify || true; ss -tlnp 2>/dev/null | grep -E ':8081[[:space:]]' || aviso "Nada ouvindo na porta 8081."; else aviso "BHTTP ainda nao instalado."; fi; pausa;;
 3)bhttp_exportar;;
 4) root_ok || continue; command -v httptweak-server >/dev/null || { aviso "BHTTP ainda nao instalado."; pausa; continue; }; local u; u=$(pergunta "Novo usuario BHTTP: "); validar_usuario "$u" || { erro "Usuario invalido."; pausa; continue; }; httptweak-server configure --username "$u" --rotate-password && { ok "Usuario/senha BHTTP trocados. Senha antiga invalidada."; bhttp_exportar; } || { erro "Falha ao trocar usuario BHTTP."; pausa; };;
 5) root_ok || continue; httptweak-server restart bhttp && ok "BHTTP reiniciado" || erro "Falha ao reiniciar BHTTP"; pausa;;
 6) root_ok || continue; if [ -d "$BHTTP_DIR/.git" ]; then git -C "$BHTTP_DIR" pull --ff-only && httptweak-server update "$BHTTP_DIR" && ok "BHTTP atualizado" || erro "Falha ao atualizar BHTTP"; else aviso "Instalador BHTTP nao encontrado. Instale pela opcao 1."; fi; pausa;;
 7) root_ok || continue; local c; c=$(pergunta "Digite DESATIVAR para desligar o BHTTP: "); [ "$c" = DESATIVAR ] && { httptweak-server configure --disable bhttp && ok "BHTTP desativado" || erro "Falha ao desativar BHTTP"; } || aviso "Cancelado."; pausa;;
 0)return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }
# ---------- Firewall ----------
menu_firewall(){ while true; do banner; cat <<EOF
${D}FIREWALL / SEGURANCA${N}
 1 Instalar UFW + Fail2ban (regras basicas)
 2 Ver regras UFW
 3 Liberar porta
 4 Bloquear porta
 5 Estado Fail2ban
 0 Voltar
EOF
 case "$(pergunta 'Escolha: ')" in
 1) root_ok || continue; instalar_pacotes ufw fail2ban; ufw allow OpenSSH; ufw allow 443/tcp; ufw allow 8443/tcp; ufw allow 51820/udp; ufw allow 53/udp; ufw allow 53/tcp; ufw allow 8081/tcp; ufw --force enable; systemctl enable --now fail2ban; ok "Firewall ativo"; pausa;;
 2) ufw status numbered 2>/dev/null || aviso "UFW nao instalado"; pausa;;
 3) root_ok || continue; local p; p=$(pergunta "Porta/protocolo (ex 8080/tcp): "); ufw allow "$p"; pausa;;
 4) root_ok || continue; local p; p=$(pergunta "Porta/protocolo: "); ufw deny "$p"; pausa;;
 5) fail2ban-client status 2>/dev/null || aviso "Fail2ban parado"; pausa;;
 0)return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }
# ---------- Diagnostico ----------
diagnostico(){ banner; echo "${D}DIAGNOSTICO${N}"; echo "IP publico: $(curl -fsS --max-time 5 https://api.ipify.org 2>/dev/null || echo indisponivel)"; echo "DNS: $(getent hosts github.com >/dev/null && echo OK || echo FALHA)"; ping -c2 -W2 1.1.1.1 2>/dev/null | tail -2; echo; ss -tuln; echo; journalctl -p err -n 15 --no-pager 2>/dev/null || true; pausa; }
backup(){ root_ok || return; preparar; local f="/root/brabovps-backup-$(date +%F-%H%M).tar.gz"; tar -czf "$f" "$BASE" /etc/wireguard/wg0.conf /etc/stunnel/stunnel.conf 2>/dev/null; chmod 600 "$f"; ok "Backup: $f"; pausa; }
# ---------- Painel web local + Bot Telegram (Python stdlib, codigo original) ----------
escrever_painel(){ mkdir -p /opt/brabovps; cat >/opt/brabovps/painel.py <<'PY'
#!/usr/bin/env python3
# Painel local BraboVPS - Autor: @VEM_BRABO
import os, subprocess, html
from http.server import BaseHTTPRequestHandler, HTTPServer
TOKEN=os.environ.get("BRABOVPS_TOKEN","")
def saida(cmd):
    try: return subprocess.check_output(cmd,shell=True,text=True,timeout=8,stderr=subprocess.STDOUT)
    except Exception as e: return str(e)
class H(BaseHTTPRequestHandler):
    def do_GET(self):
        if TOKEN and self.headers.get("X-Token")!=TOKEN and f"token={TOKEN}" not in self.path:
            self.send_response(401); self.end_headers(); self.wfile.write(b"Token necessario"); return
        corpo=f"""<html><head><meta charset=utf-8><title>BraboVPS</title>
<style>body{{background:#071018;color:#e8f6ff;font-family:Arial;margin:30px}}h1{{color:#22d3ee}}.card{{background:#0d1b28;border:1px solid #164e63;border-radius:16px;padding:18px;margin:14px 0}}pre{{white-space:pre-wrap}}</style></head>
<body><h1>⚡ BraboVPS Manager</h1><p>Autor: @VEM_BRABO • <a style=color:#facc15 href=https://t.me/allsourcesbr_canal>AllSources BR</a></p>
<div class=card><h2>Sistema</h2><pre>{html.escape(saida('uptime; free -h; df -h /'))}</pre></div>
<div class=card><h2>Servicos</h2><pre>{html.escape(saida('systemctl is-active ssh dropbear stunnel4 squid fail2ban 2>/dev/null'))}</pre></div>
<div class=card><h2>Portas</h2><pre>{html.escape(saida('ss -tuln | head -30'))}</pre></div></body></html>"""
        b=corpo.encode(); self.send_response(200); self.send_header("Content-Type","text/html; charset=utf-8"); self.send_header("Content-Length",str(len(b))); self.end_headers(); self.wfile.write(b)
    def log_message(self,*a): pass
HTTPServer(("127.0.0.1",8899),H).serve_forever()
PY
cat >/opt/brabovps/bot.py <<'PY'
#!/usr/bin/env python3
# Bot Telegram BraboVPS - Autor: @VEM_BRABO (somente admin autorizado)
import os, json, time, urllib.request, subprocess
TOKEN=os.environ["TELEGRAM_TOKEN"]; ADMIN=os.environ.get("TELEGRAM_ADMIN_ID","")
def api(metodo,dados=None):
    req=urllib.request.Request(f"https://api.telegram.org/bot{TOKEN}/{metodo}",data=json.dumps(dados or {}).encode(),headers={"Content-Type":"application/json"})
    return json.loads(urllib.request.urlopen(req,timeout=35).read())
def enviar(chat,texto): api("sendMessage",{"chat_id":chat,"text":texto[:3900]})
offset=0
while True:
    try:
        for up in api("getUpdates",{"offset":offset,"timeout":25}).get("result",[]):
            offset=up["update_id"]+1; msg=up.get("message") or {}; chat=str((msg.get("chat") or {}).get("id","")); texto=msg.get("text","")
            if ADMIN and chat!=ADMIN: continue
            if texto.startswith("/status"): enviar(chat,subprocess.getoutput("uptime; free -h; df -h /"))
            elif texto.startswith("/usuarios"): enviar(chat,subprocess.getoutput("cat /etc/brabovps/dados/usuarios.db 2>/dev/null || echo nenhum"))
            elif texto.startswith("/start"): enviar(chat,"⚡ BraboVPS Manager\nAutor: @VEM_BRABO\n/status /usuarios")
    except Exception: time.sleep(5)
PY
chmod 700 /opt/brabovps/painel.py /opt/brabovps/bot.py; }
instalar_painel(){ root_ok || return; preparar; instalar_pacotes python3; escrever_painel; local token; token=$(head -c 18 /dev/urandom | od -An -tx1 | tr -d ' \n'); printf 'BRABOVPS_TOKEN=%s\n' "$token" >"$BASE/painel.env"; chmod 600 "$BASE/painel.env"; cat >/etc/systemd/system/brabovps-painel.service <<EOF
[Unit]
Description=BraboVPS Painel Local
After=network.target
[Service]
EnvironmentFile=$BASE/painel.env
ExecStart=/usr/bin/python3 /opt/brabovps/painel.py
Restart=always
[Install]
WantedBy=multi-user.target
EOF
 systemctl daemon-reload; systemctl enable --now brabovps-painel; ok "Painel local: http://127.0.0.1:8899/?token=$token"; aviso "Acesse por tunel SSH; nao exponha a porta sem HTTPS."; pausa; }
instalar_bot(){ root_ok || return; preparar; instalar_pacotes python3; escrever_painel; aviso "Token fica somente na VPS, nunca no chat."; local token admin; token=$(pergunta "Token do bot Telegram: "); admin=$(pergunta "Seu ID numerico Telegram: "); printf 'TELEGRAM_TOKEN=%s\nTELEGRAM_ADMIN_ID=%s\n' "$token" "$admin" >"$BASE/bot.env"; chmod 600 "$BASE/bot.env"; cat >/etc/systemd/system/brabovps-bot.service <<EOF
[Unit]
Description=BraboVPS Bot Telegram
After=network.target
[Service]
EnvironmentFile=$BASE/bot.env
ExecStart=/usr/bin/python3 /opt/brabovps/bot.py
Restart=always
[Install]
WantedBy=multi-user.target
EOF
 systemctl daemon-reload; systemctl enable --now brabovps-bot; ok "Bot ativo. Comandos: /start /status /usuarios"; pausa; }
menu_painel_bot(){ while true; do banner; cat <<EOF
${D}PAINEL + BOT${N}
 1 Instalar painel web local  $(servico_estado brabovps-painel)
 2 Instalar bot Telegram      $(servico_estado brabovps-bot)
 0 Voltar
EOF
 case "$(pergunta 'Escolha: ')" in 1)instalar_painel;;2)instalar_bot;;0)return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }
# ---------- Instalacao / atualizacao ----------
instalar_self(){ root_ok || return; preparar; instalar_pacotes curl ca-certificates iproute2 procps || return; mkdir -p /opt/brabovps/modulos; local origem_modulo; origem_modulo="$(dirname "$0")/modulos/instalar-fastdns.sh"; [ -f "$origem_modulo" ] && install -m 755 "$origem_modulo" "$FASTDNS_LOCAL"; if [ -f "$0" ] && [ "$0" != "/usr/local/bin/brabovps" ]; then install -m 755 "$0" /usr/local/bin/brabovps; fi; ok "Comando instalado: brabovps"; aviso "Abra com: sudo brabovps"; }
atualizar_self(){ root_ok || return; curl -fsSL "$SELF_URL" -o /tmp/brabovps.sh && bash -n /tmp/brabovps.sh && install -m 755 /tmp/brabovps.sh /usr/local/bin/brabovps && ok "Atualizado pelo GitHub do autor." || erro "Falha ao atualizar."; pausa; }
desinstalar(){ root_ok || return; local c; c=$(pergunta "Digite REMOVER para desinstalar o gerenciador: "); [ "$c" = REMOVER ] || return; systemctl disable --now brabovps-painel brabovps-bot 2>/dev/null || true; rm -f /usr/local/bin/brabovps /etc/systemd/system/brabovps-painel.service /etc/systemd/system/brabovps-bot.service; systemctl daemon-reload; ok "Gerenciador removido. Dados em $BASE preservados."; }
verificar(){ banner; echo "${D}VERIFICACAO DE DEPENDENCIAS${N}"; local falhas=0 c; for c in bash curl git systemctl ss apt-get; do command -v "$c" >/dev/null && ok "$c" || { aviso "$c ausente (instalado sob demanda)"; }; done; [ -f "$FASTDNS_LOCAL" ] && ok "Modulo FastDNS local: $FASTDNS_LOCAL" || aviso "Modulo FastDNS local ausente; sera baixado do GitHub do autor"; [ -d "$BHTTP_DIR/.git" ] && ok "Instalador BHTTP local: $BHTTP_DIR" || aviso "BHTTP ainda nao baixado; menu BHTTP baixa do repositorio oficial"; echo "Autor: $AUTOR"; echo "Canal: $CANAL"; pausa; }
ajuda(){ banner; cat <<EOF
Uso:
  sudo brabovps              abre o menu premium
  sudo brabovps --instalar   instala o comando brabovps
  brabovps --status          estado da VPS
  sudo brabovps --bhttp      abre o gerenciador BHTTP
  sudo brabovps --fastdns    abre o gerenciador FastDNS
  brabovps --verificar      confere dependencias
  brabovps --simular         previa sem alterar nada
  brabovps --ajuda           esta ajuda
Autor: $AUTOR
Canal: $CANAL
EOF
}
menu_principal(){ while true; do banner; cat <<EOF
${D}MENU PRINCIPAL${N}
  1  Estado da VPS
  2  Contas SSH
  3  Protocolos
  4  FastDNS proprio
  5  BHTTP proprio
  6  Painel web + Bot Telegram
  7  Firewall / Seguranca
  8  Diagnostico
  9  Backup
 10  Atualizar BraboVPS
 11  Desinstalar gerenciador
  0  Sair
EOF
 case "$(pergunta 'Escolha: ')" in 1)status_geral;;2)menu_ssh;;3)menu_protocolos;;4)menu_fastdns;;5)menu_bhttp;;6)menu_painel_bot;;7)menu_firewall;;8)diagnostico;;9)backup;;10)atualizar_self;;11)desinstalar;return;;0)ok "Ate logo. $AUTOR";return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }
case "${1:-}" in --ajuda|-h)ajuda;; --status)status_geral;; --verificar)verificar;; --simular|--sim)banner; echo "${D}MENU PRINCIPAL (SIMULACAO)${N}"; echo " 1 Estado  2 SSH  3 Protocolos  4 FastDNS  5 BHTTP"; echo " 6 Painel+Bot  7 Firewall  8 Diagnostico  9 Backup"; echo "10 Atualizar  11 Desinstalar  0 Sair"; ok "Simulacao: nada foi alterado.";; --instalar)instalar_self;; --bhttp)menu_bhttp;; --fastdns)menu_fastdns;; "") if [ "$SIMULAR" = 1 ]; then "$0" --simular; else menu_principal; fi;; *)erro "Opcao desconhecida: $1"; ajuda; exit 2;; esac
