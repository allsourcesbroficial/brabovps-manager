#!/usr/bin/env bash
# BraboVPS Manager 2.1.0 - codigo original, todos os modulos proprios
# Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal
# SSH, protocolos, FastDNS, BHTTP e HCR proprios, painel, bot, firewall,
# diagnostico e backup. Sem dependencia de instalador de terceiros:
# somente pacotes oficiais Debian/Ubuntu (apt) e o motor dnstt livre
# (CC0), compilado da fonte oficial. Tudo sob controle do autor em
# https://github.com/allsourcesbroficial/brabovps-manager
set -uo pipefail
VERSAO="2.1.0"; AUTOR="@VEM_BRABO"; CANAL="https://t.me/allsourcesbr_canal"
REPO_RAW="https://raw.githubusercontent.com/allsourcesbroficial/brabovps-manager/main"
BASE="/etc/brabovps"; DADOS="$BASE/dados"; LOG="/var/log/brabovps.log"
MODULOS="/opt/brabovps/modulos"
SIMULAR=0; SEM_COR=0; ACAO=""
while [ $# -gt 0 ]; do case "$1" in
 --simular|--sim) SIMULAR=1;;
 --sem-cor) SEM_COR=1;;
 --ajuda|-h|--status|--verificar|--instalar|--bhttp|--fastdns|--hcr)
   [ -z "$ACAO" ] || { echo "Opcoes conflitantes: $ACAO e $1" >&2; exit 2; }; ACAO="$1";;
 *) echo "Opcao desconhecida: $1" >&2; exit 2;;
esac; shift; done
if [ "$SEM_COR" = 1 ] || [ -n "${NO_COLOR:-}" ] || [ ! -t 1 ]; then C="";D="";G="";Y="";R="";N=""; else C=$'\033[36m';D=$'\033[1m';G=$'\033[32m';Y=$'\033[33m';R=$'\033[31m';N=$'\033[0m'; fi
linha(){ printf '%s\n' "${C}════════════════════════════════════════════════════════════${N}"; }
banner(){ clear 2>/dev/null || true; linha; printf '%s\n' "${D}${C}        ⚡  B R A B O  ⚡${N}"; printf '%s\n' "${Y}        VPS MANAGER  •  SSH • PROTOCOLOS • FASTDNS • BHTTP • HCR${N}"; printf '%s\n' "        Autor: ${D}$AUTOR${N}  •  Canal: $CANAL"; printf '%s\n' "        Versao $VERSAO  •  $(hostname 2>/dev/null)  •  $(date '+%d/%m/%Y %H:%M')"; linha; }
ok(){ printf '%s\n' "${G}✓${N} $*"; }; aviso(){ printf '%s\n' "${Y}⚠${N} $*"; }; erro(){ printf '%s\n' "${R}✖${N} $*"; }
pausa(){ [ "$SIMULAR" = 1 ] && return; [ -t 0 ] || return 0; printf '\nEnter para voltar...'; read -r _ </dev/tty 2>/dev/null || true; }
pergunta(){ local p="$1" v=""; printf '%s' "${Y}➤${N} $p" >/dev/tty; read -r v </dev/tty || true; printf '%s' "$v"; }
root_ok(){ [ "$(id -u)" = 0 ] || { erro "Execute com sudo: sudo brabovps"; return 1; }; }
log(){ mkdir -p "$(dirname "$LOG")" 2>/dev/null || true; printf '%s %s\n' "$(date '+%F %T')" "$*" >>"$LOG" 2>/dev/null || true; }
preparar(){ mkdir -p "$DADOS" "$MODULOS" /var/log; touch "$DADOS/usuarios.db" "$BASE/config.env"; chmod 700 "$BASE" "$DADOS"; chmod 600 "$DADOS/usuarios.db" "$BASE/config.env"; }
servico_estado(){ systemctl is-active --quiet "$1" 2>/dev/null && printf '%s' "${G}ativo${N}" || printf '%s' "${R}parado${N}"; }
porta_estado(){ ss -tuln 2>/dev/null | grep -qE "[:.]$1[[:space:]]" && printf '%s' "${G}ouvindo${N}" || printf '%s' "${R}fechada${N}"; }
instalar_pacotes(){ root_ok || return 1; export DEBIAN_FRONTEND=noninteractive; if apt-get update -qq >>"$LOG" 2>&1 && apt-get install -y -qq "$@" >>"$LOG" 2>&1; then ok "Pacotes instalados: $*"; else erro "Falha nos pacotes ($*). Veja $LOG"; return 1; fi; }
ip_publico(){ curl -fsS --max-time 5 https://api.ipify.org 2>/dev/null || hostname -I 2>/dev/null | awk '{print $1}'; }
validar_usuario(){ [[ "$1" =~ ^[a-z_][a-z0-9_-]{2,30}$ ]]; }
validar_dominio(){ [[ "$1" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?)+$ ]]; }
senha_aleatoria(){ head -c 9 /dev/urandom | od -An -tx1 | tr -d ' \n'; }

status_geral(){ banner; printf '%s\n' "${D}ESTADO DA VPS${N}"; printf 'Sistema: '; . /etc/os-release 2>/dev/null; echo "${PRETTY_NAME:-Linux}"; echo "Kernel: $(uname -r)"; echo "Uptime: $(uptime -p 2>/dev/null)"; free -h | awk 'NR==2{print "RAM: "$3" usada de "$2}'; df -h / | awk 'NR==2{print "Disco: "$3" usado de "$2" ("$5")"}'; echo
 for s in ssh dropbear stunnel4 squid openvpn-server@server wg-quick@wg0 fail2ban brabovps-painel brabovps-bot brabovps-bhttp brabovps-hcr brabovps-fastdns badvpn-udpgw; do printf '%-26s %s\n' "$s" "$(servico_estado "$s")"; done
 echo; echo "Portas dos modulos:"; for p in 22 443 8443 3128 8081 8880 1194 51820 53 7300; do printf '  %-8s %s\n' "$p" "$(porta_estado "$p")"; done
 echo; ss -tulnp 2>/dev/null | head -25; pausa; }

# ---------- Contas SSH ----------
aplicar_limite(){ # limite de logins simultaneos via PAM limits
  local u="$1" limite="$2"; sed -i "/^$u[[:space:]]\+hard[[:space:]]\+maxlogins/d" /etc/security/limits.conf 2>/dev/null || true
  [ "$limite" -gt 0 ] 2>/dev/null && echo "$u hard maxlogins $limite" >>/etc/security/limits.conf; }
criar_usuario(){ root_ok || return; preparar; local u p dias limite exp
 u=$(pergunta "Usuario SSH: "); validar_usuario "$u" || { erro "Usuario invalido."; pausa; return; }
 id "$u" >/dev/null 2>&1 && { erro "Ja existe."; pausa; return; }
 p=$(pergunta "Senha (Enter = gerar): "); [ -n "$p" ] || p=$(senha_aleatoria)
 [ ${#p} -ge 6 ] || { erro "Senha minima 6 caracteres."; pausa; return; }
 dias=$(pergunta "Dias de validade [30]: "); dias=${dias:-30}
 limite=$(pergunta "Limite de conexoes [1]: "); limite=${limite:-1}
 [[ "$dias" =~ ^[0-9]+$ && "$limite" =~ ^[0-9]+$ ]] || { erro "Dias/limite devem ser numeros."; pausa; return; }
 exp=$(date -d "+$dias days" +%F)
 useradd -m -s /bin/false -e "$exp" "$u" && echo "$u:$p" | chpasswd \
  && printf '%s|%s|%s|%s\n' "$u" "$exp" "$limite" "$(date +%F)" >>"$DADOS/usuarios.db" \
  && aplicar_limite "$u" "$limite" \
  && ok "Usuario $u criado ate $exp (limite $limite). Senha: $p" || erro "Falha ao criar."
 log "criou usuario $u"; pausa; }
listar_usuarios(){ banner; echo "${D}USUARIOS SSH (usuario|validade|limite|criado)${N}"
 [ -s "$DADOS/usuarios.db" ] && cat "$DADOS/usuarios.db" || aviso "Nenhum usuario registrado pelo BraboVPS."
 echo; echo "Sessoes SSH agora:"; ss -tnp 2>/dev/null | grep -E ':22[[:space:]]' | head -20; who 2>/dev/null || true; pausa; }
acao_usuario(){ root_ok || return; local acao="$1" u; u=$(pergunta "Usuario: ")
 id "$u" >/dev/null 2>&1 || { erro "Nao existe."; pausa; return; }
 case "$acao" in
  apagar) userdel -r "$u" 2>/dev/null; sed -i "/^$u|/d" "$DADOS/usuarios.db"; sed -i "/^$u[[:space:]]\+hard[[:space:]]\+maxlogins/d" /etc/security/limits.conf 2>/dev/null; ok "Apagado $u";;
  bloquear) usermod -L "$u"; pkill -u "$u" 2>/dev/null || true; ok "Bloqueado $u";;
  desbloquear) usermod -U "$u"; ok "Desbloqueado $u";;
  senha) local p; p=$(pergunta "Nova senha (Enter = gerar): "); [ -n "$p" ] || p=$(senha_aleatoria); echo "$u:$p" | chpasswd && ok "Senha trocada: $p";;
  renovar) local d; d=$(pergunta "Dias a partir de hoje [30]: "); d=${d:-30}; [[ "$d" =~ ^[0-9]+$ ]] || { erro "Dias devem ser numero."; pausa; return; }
    local exp; exp=$(date -d "+$d days" +%F); chage -E "$exp" "$u"; usermod -U "$u" 2>/dev/null
    awk -F'|' -v OFS='|' -v u="$u" -v e="$exp" '$1==u{$2=e} {print}' "$DADOS/usuarios.db" >"$DADOS/.tmp" && mv "$DADOS/.tmp" "$DADOS/usuarios.db"; ok "Renovado $u ate $exp";;
 esac; pausa; }
menu_ssh(){ while true; do banner; cat <<EOF
${D}CONTAS SSH${N}
 1 Criar usuario        4 Bloquear
 2 Listar usuarios      5 Desbloquear
 3 Apagar usuario       6 Trocar senha
 7 Renovar validade     0 Voltar
EOF
 case "$(pergunta 'Escolha: ')" in 1)criar_usuario;;2)listar_usuarios;;3)acao_usuario apagar;;4)acao_usuario bloquear;;5)acao_usuario desbloquear;;6)acao_usuario senha;;7)acao_usuario renovar;;0)return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }

# ---------- Rede / NAT compartilhado ----------
ativar_forward_nat(){ local rede="$1" iface
 sysctl -w net.ipv4.ip_forward=1 >/dev/null; grep -q '^net.ipv4.ip_forward=1' /etc/sysctl.conf 2>/dev/null || echo 'net.ipv4.ip_forward=1' >>/etc/sysctl.conf
 iface=$(ip route show default 2>/dev/null | awk '{print $5; exit}'); [ -n "$iface" ] || return 0
 if command -v iptables >/dev/null; then
  iptables -t nat -C POSTROUTING -s "$rede" -o "$iface" -j MASQUERADE 2>/dev/null \
   || iptables -t nat -A POSTROUTING -s "$rede" -o "$iface" -j MASQUERADE
  iptables -C FORWARD -s "$rede" -j ACCEPT 2>/dev/null || iptables -A FORWARD -s "$rede" -j ACCEPT
  iptables -C FORWARD -d "$rede" -m state --state RELATED,ESTABLISHED -j ACCEPT 2>/dev/null \
   || iptables -A FORWARD -d "$rede" -m state --state RELATED,ESTABLISHED -j ACCEPT
 fi; }

# ---------- Protocolos ----------
proto_instalar(){ root_ok || return; local nome="$1"; case "$nome" in
 openssh) instalar_pacotes openssh-server || return; systemctl enable --now ssh && ok "OpenSSH ativo na porta 22";;
 dropbear) instalar_pacotes dropbear || return
  cat >/etc/default/dropbear <<'EOF'
NO_START=0
DROPBEAR_PORT=443
DROPBEAR_EXTRA_ARGS="-p 443"
DROPBEAR_BANNER=""
DROPBEAR_RECEIVE_WINDOW=65536
EOF
  systemctl enable --now dropbear && ok "Dropbear ativo na porta 443" || erro "Dropbear nao subiu: journalctl -u dropbear -n 20";;
 stunnel) instalar_pacotes stunnel4 openssl || return; mkdir -p /etc/stunnel
  [ -f /etc/stunnel/brabovps.pem ] || openssl req -x509 -nodes -days 3650 -newkey rsa:2048 \
    -keyout /etc/stunnel/brabovps.pem -out /etc/stunnel/brabovps.pem \
    -subj "/CN=brabovps" -addext "subjectAltName=DNS:brabovps" >/dev/null 2>&1
  chmod 600 /etc/stunnel/brabovps.pem
  cat >/etc/stunnel/stunnel.conf <<'EOF'
pid=/var/run/stunnel4.pid
output=/var/log/stunnel4.log
[ssh]
accept=8443
connect=127.0.0.1:22
cert=/etc/stunnel/brabovps.pem
EOF
  sed -i 's/^ENABLED=.*/ENABLED=1/' /etc/default/stunnel4 2>/dev/null || echo 'ENABLED=1' >>/etc/default/stunnel4
  systemctl enable --now stunnel4 && ok "Stunnel SSH ativo na porta 8443" || erro "Stunnel nao subiu: journalctl -u stunnel4 -n 20";;
 squid) instalar_pacotes squid || return; cp -n /etc/squid/squid.conf /etc/squid/squid.conf.bak 2>/dev/null || true
  cat >/etc/squid/squid.conf <<'EOF'
http_port 3128
acl localnet src 127.0.0.1/32 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16
acl SSL_ports port 443
acl Safe_ports port 80 443 3128
http_access deny !Safe_ports
http_access deny CONNECT !SSL_ports
http_access allow localnet
http_access deny all
cache deny all
forwarded_for off
EOF
  systemctl enable --now squid && ok "Squid ativo na porta 3128 (somente redes locais; nao e proxy aberto)" || erro "Squid nao subiu: journalctl -u squid -n 20";;
 wireguard) wireguard_instalar;;
 openvpn) openvpn_instalar;;
 badvpn) badvpn_instalar;;
 esac; pausa; }

wireguard_instalar(){ instalar_pacotes wireguard qrencode iptables || return
 mkdir -p /etc/wireguard; chmod 700 /etc/wireguard
 [ -f /etc/wireguard/server.key ] || { umask 077; wg genkey >/etc/wireguard/server.key; wg pubkey </etc/wireguard/server.key >/etc/wireguard/server.pub; }
 [ -f "$DADOS/wg-clientes.db" ] || touch "$DADOS/wg-clientes.db"; chmod 600 "$DADOS/wg-clientes.db"
 cat >/etc/wireguard/wg0.conf <<EOF
[Interface]
Address = 10.66.66.1/24
ListenPort = 51820
PrivateKey = $(cat /etc/wireguard/server.key)
EOF
 while IFS='|' read -r nome ip pub; do [ -n "$nome" ] && cat >>/etc/wireguard/wg0.conf <<EOF

[Peer]
# $nome
PublicKey = $pub
AllowedIPs = $ip/32
EOF
 done <"$DADOS/wg-clientes.db"
 chmod 600 /etc/wireguard/wg0.conf; ativar_forward_nat 10.66.66.0/24
 systemctl enable --now wg-quick@wg0 && ok "WireGuard ativo UDP 51820. Chave publica: $(cat /etc/wireguard/server.pub)" || erro "WireGuard nao subiu: journalctl -u wg-quick@wg0 -n 20"; }
wireguard_cliente(){ root_ok || return; [ -f /etc/wireguard/server.pub ] || { aviso "Instale o WireGuard primeiro (Protocolos > 5)."; pausa; return; }
 local nome; nome=$(pergunta "Nome do cliente: "); validar_usuario "$nome" || { erro "Nome invalido."; pausa; return; }
 grep -q "^$nome|" "$DADOS/wg-clientes.db" 2>/dev/null && { erro "Cliente ja existe."; pausa; return; }
 local n ip priv pub dir
 n=$(( $(wc -l <"$DADOS/wg-clientes.db") + 2 )); ip="10.66.66.$n"
 priv=$(wg genkey); pub=$(echo "$priv" | wg pubkey)
 echo "$nome|$ip|$pub" >>"$DADOS/wg-clientes.db"
 dir="/root/brabovps-wireguard-$nome"; mkdir -p "$dir"; chmod 700 "$dir"
 cat >"$dir/$nome.conf" <<EOF
[Interface]
PrivateKey = $priv
Address = $ip/32
DNS = 1.1.1.1

[Peer]
PublicKey = $(cat /etc/wireguard/server.pub)
Endpoint = $(ip_publico):51820
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
EOF
 chmod 600 "$dir/$nome.conf"
 command -v qrencode >/dev/null && qrencode -t ansiutf8 <"$dir/$nome.conf"
 wireguard_instalar >/dev/null; ok "Cliente WireGuard $nome criado: $dir/$nome.conf (IP $ip)"; pausa; }

openvpn_instalar(){ instalar_pacotes openvpn easy-rsa iptables || return
 local pki=/etc/openvpn/easy-rsa
 if [ ! -f "$pki/pki/ca.crt" ]; then
  rm -rf "$pki"; make-cadir "$pki" 2>/dev/null || cp -r /usr/share/easy-rsa "$pki"
  cd "$pki" || return; ./easyrsa --batch init-pki >>"$LOG" 2>&1
  EASYRSA_BATCH=1 ./easyrsa --batch build-ca nopass >>"$LOG" 2>&1
  EASYRSA_BATCH=1 ./easyrsa --batch build-server-full server nopass >>"$LOG" 2>&1
  EASYRSA_BATCH=1 ./easyrsa --batch gen-dh >>"$LOG" 2>&1
  openvpn --genkey secret "$pki/ta.key" 2>/dev/null || openvpn --genkey --secret "$pki/ta.key"
  cd - >/dev/null || true
 fi
 mkdir -p /etc/openvpn/server
 cat >/etc/openvpn/server/server.conf <<EOF
port 1194
proto udp
dev tun
ca $pki/pki/ca.crt
cert $pki/pki/issued/server.crt
key $pki/pki/private/server.key
dh $pki/pki/dh.pem
tls-auth $pki/ta.key 0
server 10.88.88.0 255.255.255.0
push "redirect-gateway def1 bypass-dhcp"
push "dhcp-option DNS 1.1.1.1"
keepalive 10 120
cipher AES-256-GCM
auth SHA256
persist-key
persist-tun
status /var/log/openvpn-status.log
verb 3
explicit-exit-notify 1
EOF
 ativar_forward_nat 10.88.88.0/24
 systemctl enable --now openvpn-server@server \
  && ok "OpenVPN ativo UDP 1194. Gere clientes em Protocolos > 9." \
  || erro "OpenVPN nao subiu: journalctl -u openvpn-server@server -n 30"; }
openvpn_cliente(){ root_ok || return; local pki=/etc/openvpn/easy-rsa
 [ -f "$pki/pki/ca.crt" ] || { aviso "Instale o OpenVPN primeiro (Protocolos > 6)."; pausa; return; }
 local nome; nome=$(pergunta "Nome do cliente: "); validar_usuario "$nome" || { erro "Nome invalido."; pausa; return; }
 if [ ! -f "$pki/pki/issued/$nome.crt" ]; then
  (cd "$pki" && EASYRSA_BATCH=1 ./easyrsa --batch build-client-full "$nome" nopass >>"$LOG" 2>&1) \
   || { erro "Falha ao gerar certificado. Veja $LOG"; pausa; return; }
 fi
 local dir="/root/brabovps-openvpn-$nome"; mkdir -p "$dir"; chmod 700 "$dir"
 { cat <<EOF
client
dev tun
proto udp
remote $(ip_publico) 1194
resolv-retry infinite
nobind
persist-key
persist-tun
cipher AES-256-GCM
auth SHA256
key-direction 1
verb 3
<ca>
EOF
 cat "$pki/pki/ca.crt"; echo "</ca>"; echo "<cert>"; cat "$pki/pki/issued/$nome.crt"; echo "</cert>"
 echo "<key>"; cat "$pki/pki/private/$nome.key"; echo "</key>"
 echo "<tls-auth>"; cat "$pki/ta.key"; echo "</tls-auth>"
 } >"$dir/$nome.ovpn"; chmod 600 "$dir/$nome.ovpn"
 ok "Cliente OpenVPN criado: $dir/$nome.ovpn"; pausa; }

badvpn_instalar(){
 if apt-cache show badvpn >/dev/null 2>&1; then instalar_pacotes badvpn || return
 else aviso "Pacote badvpn nao disponivel nesta distro (ative o repositorio universe). Nada baixado de fonte nao confiavel."; return; fi
 local bin; bin=$(command -v badvpn-udpgw || echo /usr/bin/badvpn-udpgw)
 cat >/etc/systemd/system/badvpn-udpgw.service <<EOF
[Unit]
Description=BraboVPS BadVPN UDPGW - Autor: $AUTOR
After=network.target
[Service]
ExecStart=$bin --listen-addr 127.0.0.1:7300 --max-clients 500 --max-connections-for-client 50
Restart=always
[Install]
WantedBy=multi-user.target
EOF
 systemctl daemon-reload; systemctl enable --now badvpn-udpgw \
  && ok "BadVPN UDPGW ativo em 127.0.0.1:7300 (acesso via tunel SSH)" \
  || erro "BadVPN nao subiu: journalctl -u badvpn-udpgw -n 20"; }

proto_acao(){ root_ok || return; local s="$1" a="$2"; systemctl "$a" "$s" 2>/dev/null && ok "$s: $a concluido" || erro "Falha em $s ($a)"; pausa; }
menu_protocolos(){ while true; do banner; cat <<EOF
${D}PROTOCOLOS${N}  (instalar / estado)
 1 OpenSSH 22         $(servico_estado ssh)
 2 Dropbear 443       $(servico_estado dropbear)
 3 Stunnel 8443       $(servico_estado stunnel4)
 4 Squid 3128         $(servico_estado squid)
 5 WireGuard 51820    $(servico_estado wg-quick@wg0)
 6 OpenVPN 1194       $(servico_estado openvpn-server@server)
 7 BadVPN UDPGW 7300  $(servico_estado badvpn-udpgw)
 8 Novo cliente WireGuard (QR Code)
 9 Novo cliente OpenVPN (.ovpn)
10 Reiniciar um servico
 0 Voltar
EOF
 case "$(pergunta 'Escolha: ')" in 1)proto_instalar openssh;;2)proto_instalar dropbear;;3)proto_instalar stunnel;;4)proto_instalar squid;;5)proto_instalar wireguard;;6)proto_instalar openvpn;;7)proto_instalar badvpn;;8)wireguard_cliente;;9)openvpn_cliente;;10)local s; s=$(pergunta "Servico: "); proto_acao "$s" restart;;0)return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }

# ---------- FastDNS proprio (modulo do autor) ----------
garantir_modulo_fastdns(){
  [ -f "$MODULOS/instalar-fastdns.sh" ] && return 0
  local local_mod; local_mod="$(dirname "$0")/modulos/instalar-fastdns.sh"
  mkdir -p "$MODULOS"
  if [ -f "$local_mod" ]; then install -m 755 "$local_mod" "$MODULOS/instalar-fastdns.sh";
  else curl -fsSL "$REPO_RAW/modulos/instalar-fastdns.sh" -o "$MODULOS/instalar-fastdns.sh" && chmod 755 "$MODULOS/instalar-fastdns.sh"; fi
  [ -f "$MODULOS/instalar-fastdns.sh" ]; }
menu_fastdns(){ garantir_modulo_fastdns || { erro "Modulo FastDNS nao encontrado."; pausa; return; }
  bash "$MODULOS/instalar-fastdns.sh" --gerenciar; }

# ---------- BHTTP proprio (servidor BHP1/BHP2 embutido) ----------
escrever_bhttp(){ mkdir -p "$MODULOS"; cat >"$MODULOS/bhttp-server.py" <<'BHTTPPY'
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
BHTTPPY
chmod 755 "$MODULOS/bhttp-server.py"; }
bhttp_cfg(){ grep -E "^$1=" "$BASE/bhttp.env" 2>/dev/null | head -1 | cut -d= -f2-; }
bhttp_exportar(){ root_ok || return; [ -f "$BASE/bhttp.env" ] || { aviso "BHTTP ainda nao instalado."; pausa; return; }
 local dir="/root/brabovps-bhttp-perfis-$(date +%F-%H%M%S)"; mkdir -p "$dir"; chmod 700 "$dir"
 cat >"$dir/bhttp-perfil.json" <<EOF
{
  "tipo": "bhttp-bhp2-ssh",
  "autor": "$AUTOR",
  "canal": "$CANAL",
  "host": "$(bhttp_cfg HOST)",
  "porta": 8081,
  "versao": 2,
  "usuario": "$(bhttp_cfg USUARIO)",
  "senha": "$(bhttp_cfg SENHA)",
  "payload": "GET http://[host_port]/ HTTP/1.1[crlf]Host: [host][crlf][crlf]",
  "sni": ""
}
EOF
 cat >"$dir/LEIA-ME.txt" <<EOF
BHTTP (BHP2 + SSH) - Autor: $AUTOR
No BhttpClient preencha host, porta 8081, usuario e senha do
arquivo bhttp-perfil.json, versao BHP2. Payload e opcional.
Este perfil contem a senha. Nao poste em grupo publico.
EOF
 chmod 600 "$dir"/*; ok "Perfis BHTTP exportados: $dir"; aviso "Contem a senha. Nao poste em grupo publico."; pausa; }
bhttp_instalar(){ root_ok || return; preparar; instalar_pacotes python3 curl ca-certificates iproute2 || { pausa; return; }
 local host; host=$(pergunta "Host BHTTP (dominio ou IPv4 da VPS) [$(ip_publico)]: "); host=${host:-$(ip_publico)}
 case "$host" in ""|*" "*|*"://"*|*"/"*) erro "Host invalido. Use dominio ou IPv4, sem https://"; pausa; return;; esac
 local usuario senha; usuario=$(bhttp_cfg USUARIO); usuario=${usuario:-bhttp}
 senha=$(bhttp_cfg SENHA); [ -n "$senha" ] || senha=$(senha_aleatoria)
 if id "$usuario" >/dev/null 2>&1; then echo "$usuario:$senha" | chpasswd; else useradd -m -s /bin/false "$usuario" && echo "$usuario:$senha" | chpasswd; fi
 printf 'HOST=%s\nUSUARIO=%s\nSENHA=%s\n' "$host" "$usuario" "$senha" >"$BASE/bhttp.env"; chmod 600 "$BASE/bhttp.env"
 escrever_bhttp
 cat >/etc/systemd/system/brabovps-bhttp.service /etc/systemd/system/brabovps-hcr.service <<EOF
[Unit]
Description=BraboVPS BHTTP Server (BHP1/BHP2) - Autor: $AUTOR
After=network.target ssh.service
[Service]
ExecStart=/usr/bin/python3 $MODULOS/bhttp-server.py --host 0.0.0.0 --port 8081 --target-host 127.0.0.1 --target-port 22
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target
EOF
 systemctl daemon-reload; systemctl enable --now brabovps-bhttp \
  || { erro "BHTTP nao subiu: journalctl -u brabovps-bhttp -n 30"; pausa; return; }
 if command -v ufw >/dev/null && ufw status 2>/dev/null | grep -qi "Status: active"; then ufw allow 8081/tcp; ok "UFW liberou 8081/tcp"; fi
 aviso "Libere tambem 8081/TCP no firewall/painel do provedor da VPS."
 sleep 1; ss -tlnp 2>/dev/null | grep -E ':8081[[:space:]]' && ok "BHTTP proprio ativo na porta 8081 (BHP1+BHP2 -> SSH)" || erro "Nada ouvindo na 8081."
 bhttp_exportar; }
menu_bhttp(){ while true; do banner; cat <<EOF
${D}BHTTP PROPRIO${N}  Autor: $AUTOR  •  Porta 8081/TCP  •  $(servico_estado brabovps-bhttp)
 1 Instalar BHTTP (host proprio)
 2 Estado e verificacao
 3 Exportar perfis do cliente
 4 Trocar usuario e gerar nova senha
 5 Reiniciar BHTTP
 6 Atualizar servidor BHTTP (repo do autor)
 7 Desativar BHTTP
 0 Voltar
EOF
 case "$(pergunta 'Escolha: ')" in
 1)bhttp_instalar;;
 2) printf 'Servico: %s\n' "$(servico_estado brabovps-bhttp)"; ss -tlnp 2>/dev/null | grep -E ':8081[[:space:]]' || aviso "Nada ouvindo na porta 8081."; pausa;;
 3)bhttp_exportar;;
 4) root_ok || continue; [ -f "$BASE/bhttp.env" ] || { aviso "BHTTP ainda nao instalado."; pausa; continue; }
    local u p; u=$(pergunta "Novo usuario BHTTP: "); validar_usuario "$u" || { erro "Usuario invalido."; pausa; continue; }
    p=$(senha_aleatoria)
    if id "$u" >/dev/null 2>&1; then echo "$u:$p" | chpasswd; else useradd -m -s /bin/false "$u" && echo "$u:$p" | chpasswd; fi
    sed -i "s/^USUARIO=.*/USUARIO=$u/;s/^SENHA=.*/SENHA=$p/" "$BASE/bhttp.env"
    ok "Usuario/senha BHTTP trocados. Senha antiga invalidada."; bhttp_exportar;;
 5) root_ok && systemctl restart brabovps-bhttp && ok "BHTTP reiniciado"; pausa;;
 6) root_ok || continue; if curl -fsSL "$REPO_RAW/modulos/bhttp-server.py" -o "$MODULOS/bhttp-server.py" && python3 -m py_compile "$MODULOS/bhttp-server.py"; then systemctl restart brabovps-bhttp; ok "BHTTP atualizado pelo repo do autor."; else erro "Falha ao atualizar BHTTP."; fi; pausa;;
 7) root_ok || continue; local c; c=$(pergunta "Digite DESATIVAR para desligar o BHTTP: ")
    [ "$c" = DESATIVAR ] && systemctl disable --now brabovps-bhttp && ok "BHTTP desativado" || aviso "Cancelado."; pausa;;
 0)return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }

# ---------- HCR proprio (servidor HCR v1 embutido) ----------
escrever_hcr(){ mkdir -p "$MODULOS"; cat >"$MODULOS/hcr-server.py" <<'HCRPY'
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
HCRPY
chmod 755 "$MODULOS/hcr-server.py"; }
hcr_cfg(){ grep -E "^$1=" "$BASE/hcr.env" 2>/dev/null | head -1 | cut -d= -f2-; }
hcr_exportar(){ root_ok || return; [ -f "$BASE/hcr.env" ] || { aviso "HCR ainda nao instalado."; pausa; return; }
 local dir="/root/brabovps-hcr-perfis-$(date +%F-%H%M%S)"; mkdir -p "$dir"; chmod 700 "$dir"
 cat >"$dir/hcr-perfil.json" <<EOF
{
  "tipo": "hcr-ssh",
  "autor": "$AUTOR",
  "canal": "$CANAL",
  "host": "$(hcr_cfg HOST)",
  "porta": 8880,
  "tls": "$(hcr_cfg TLS)",
  "usuario": "$(hcr_cfg USUARIO)",
  "senha": "$(hcr_cfg SENHA)"
}
EOF
 cat >"$dir/LEIA-ME.txt" <<EOF
HCR + SSH - Autor: $AUTOR
No HTTP Custom (transporte HCR) ou app compativel, preencha:
host, porta 8880, usuario e senha do arquivo hcr-perfil.json.
TLS: $(hcr_cfg TLS) (se "sim", ative o TLS/SSL no app).
Sem payload HTTP: o HCR usa registros binarios proprios.
Este perfil contem a senha. Nao poste em grupo publico.
EOF
 chmod 600 "$dir"/*; ok "Perfis HCR exportados: $dir"; aviso "Contem a senha. Nao poste em grupo publico."; pausa; }
hcr_instalar(){ root_ok || return; preparar; instalar_pacotes python3 curl ca-certificates iproute2 openssl || { pausa; return; }
 local host tls; host=$(pergunta "Host HCR (dominio ou IPv4 da VPS) [$(ip_publico)]: "); host=${host:-$(ip_publico)}
 case "$host" in ""|*" "*|*"://"*|*"/"*) erro "Host invalido. Use dominio ou IPv4, sem https://"; pausa; return;; esac
 tls=$(pergunta "Ativar TLS no HCR? [s/N]: "); case "$tls" in s|S|sim|SIM) tls=sim;; *) tls=nao;; esac
 local usuario senha; usuario=$(hcr_cfg USUARIO); usuario=${usuario:-hcr}
 senha=$(hcr_cfg SENHA); [ -n "$senha" ] || senha=$(senha_aleatoria)
 if id "$usuario" >/dev/null 2>&1; then echo "$usuario:$senha" | chpasswd; else useradd -m -s /bin/false "$usuario" && echo "$usuario:$senha" | chpasswd; fi
 printf 'HOST=%s\nUSUARIO=%s\nSENHA=%s\nTLS=%s\n' "$host" "$usuario" "$senha" "$tls" >"$BASE/hcr.env"; chmod 600 "$BASE/hcr.env"
 escrever_hcr
 local extra=""
 if [ "$tls" = sim ]; then
  mkdir -p "$BASE/hcr-tls"; chmod 700 "$BASE/hcr-tls"
  [ -f "$BASE/hcr-tls/cert.pem" ] || openssl req -x509 -nodes -days 3650 -newkey rsa:2048 \
    -keyout "$BASE/hcr-tls/key.pem" -out "$BASE/hcr-tls/cert.pem" \
    -subj "/CN=$host" -addext "subjectAltName=DNS:$host" >/dev/null 2>&1
  chmod 600 "$BASE/hcr-tls/key.pem" "$BASE/hcr-tls/cert.pem"
  extra=" --tls-cert $BASE/hcr-tls/cert.pem --tls-key $BASE/hcr-tls/key.pem"
 fi
 cat >/etc/systemd/system/brabovps-hcr.service <<EOF
[Unit]
Description=BraboVPS HCR Server (HTTP Custom Relay) - Autor: $AUTOR
After=network.target ssh.service
[Service]
ExecStart=/usr/bin/python3 $MODULOS/hcr-server.py --host 0.0.0.0 --port 8880 --target-host 127.0.0.1 --target-port 22$extra
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target
EOF
 systemctl daemon-reload; systemctl enable --now brabovps-hcr \
  || { erro "HCR nao subiu: journalctl -u brabovps-hcr -n 30"; pausa; return; }
 if command -v ufw >/dev/null && ufw status 2>/dev/null | grep -qi "Status: active"; then ufw allow 8880/tcp; ok "UFW liberou 8880/tcp"; fi
 aviso "Libere tambem 8880/TCP no firewall/painel do provedor da VPS."
 sleep 1; ss -tlnp 2>/dev/null | grep -E ':8880[[:space:]]' && ok "HCR proprio ativo na porta 8880 (TLS: $tls) -> SSH" || erro "Nada ouvindo na 8880."
 hcr_exportar; }
menu_hcr(){ while true; do banner; cat <<EOF
${D}HCR PROPRIO${N}  Autor: $AUTOR  •  Porta 8880/TCP  •  $(servico_estado brabovps-hcr)
 1 Instalar HCR (host proprio, TLS opcional)
 2 Estado e verificacao
 3 Exportar perfis do cliente
 4 Trocar usuario e gerar nova senha
 5 Reiniciar HCR
 6 Atualizar servidor HCR (repo do autor)
 7 Desativar HCR
 0 Voltar
EOF
 case "$(pergunta 'Escolha: ')" in
 1)hcr_instalar;;
 2) printf 'Servico: %s\n' "$(servico_estado brabovps-hcr)"; ss -tlnp 2>/dev/null | grep -E ':8880[[:space:]]' || aviso "Nada ouvindo na porta 8880."; pausa;;
 3)hcr_exportar;;
 4) root_ok || continue; [ -f "$BASE/hcr.env" ] || { aviso "HCR ainda nao instalado."; pausa; continue; }
    local u p; u=$(pergunta "Novo usuario HCR: "); validar_usuario "$u" || { erro "Usuario invalido."; pausa; continue; }
    p=$(senha_aleatoria)
    if id "$u" >/dev/null 2>&1; then echo "$u:$p" | chpasswd; else useradd -m -s /bin/false "$u" && echo "$u:$p" | chpasswd; fi
    sed -i "s/^USUARIO=.*/USUARIO=$u/;s/^SENHA=.*/SENHA=$p/" "$BASE/hcr.env"
    ok "Usuario/senha HCR trocados. Senha antiga invalidada."; hcr_exportar;;
 5) root_ok && systemctl restart brabovps-hcr && ok "HCR reiniciado"; pausa;;
 6) root_ok || continue; if curl -fsSL "$REPO_RAW/modulos/hcr-server.py" -o "$MODULOS/hcr-server.py" && python3 -m py_compile "$MODULOS/hcr-server.py"; then systemctl restart brabovps-hcr; ok "HCR atualizado pelo repo do autor."; else erro "Falha ao atualizar HCR."; fi; pausa;;
 7) root_ok || continue; local c; c=$(pergunta "Digite DESATIVAR para desligar o HCR: ")
    [ "$c" = DESATIVAR ] && systemctl disable --now brabovps-hcr && ok "HCR desativado" || aviso "Cancelado."; pausa;;
 0)return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }

# ---------- Firewall ----------
menu_firewall(){ while true; do banner; cat <<EOF
${D}FIREWALL / SEGURANCA${N}
 1 Instalar UFW + Fail2ban (regras dos modulos)
 2 Ver regras UFW
 3 Liberar porta
 4 Bloquear porta
 5 Estado Fail2ban
 0 Voltar
EOF
 case "$(pergunta 'Escolha: ')" in
 1) root_ok || continue; instalar_pacotes ufw fail2ban || { pausa; continue; }
    ufw allow OpenSSH; ufw allow 443/tcp; ufw allow 8443/tcp; ufw allow 8081/tcp; ufw allow 8880/tcp
    ufw allow 1194/udp; ufw allow 51820/udp; ufw allow 53/udp
    ufw --force enable; systemctl enable --now fail2ban; ok "Firewall ativo (Squid 3128 e UDPGW 7300 ficam locais)"; pausa;;
 2) ufw status numbered 2>/dev/null || aviso "UFW nao instalado"; pausa;;
 3) root_ok || continue; local p; p=$(pergunta "Porta/protocolo (ex 8080/tcp): "); ufw allow "$p"; pausa;;
 4) root_ok || continue; local p; p=$(pergunta "Porta/protocolo: "); ufw deny "$p"; pausa;;
 5) fail2ban-client status 2>/dev/null || aviso "Fail2ban parado"; pausa;;
 0)return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }

# ---------- Diagnostico / Backup ----------
diagnostico(){ banner; echo "${D}DIAGNOSTICO${N}"; echo "IP publico: $(ip_publico)"
 echo "DNS: $(getent hosts github.com >/dev/null && echo OK || echo FALHA)"
 ping -c2 -W2 1.1.1.1 2>/dev/null | tail -2; echo; ss -tuln; echo
 journalctl -p err -n 15 --no-pager 2>/dev/null || true; pausa; }
backup(){ root_ok || return; preparar; local f="/root/brabovps-backup-$(date +%F-%H%M).tar.gz"
 tar -czf "$f" "$BASE" /etc/wireguard /etc/openvpn /etc/stunnel/stunnel.conf /etc/squid/squid.conf 2>/dev/null
 chmod 600 "$f"; ok "Backup completo (config + chaves): $f"; aviso "Guarde fora da VPS; contem segredos."; pausa; }

# ---------- Painel web local + Bot Telegram (Python stdlib, original) ----------
escrever_painel(){ mkdir -p /opt/brabovps; cat >/opt/brabovps/painel.py <<'PY'
#!/usr/bin/env python3
# Painel local BraboVPS - Autor: @VEM_BRABO
import os, subprocess, html, hmac
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import urlparse, parse_qs
TOKEN=os.environ.get("BRABOVPS_TOKEN","")
def saida(cmd):
    try: return subprocess.check_output(cmd,shell=True,text=True,timeout=8,stderr=subprocess.STDOUT)
    except Exception as e: return str(e)
class H(BaseHTTPRequestHandler):
    def do_GET(self):
        q=parse_qs(urlparse(self.path).query)
        dado=self.headers.get("X-Token") or (q.get("token") or [""])[0]
        if not TOKEN or not hmac.compare_digest(dado,TOKEN):
            self.send_response(401); self.end_headers(); self.wfile.write(b"Token necessario"); return
        corpo=f"""<html><head><meta charset=utf-8><title>BraboVPS</title>
<style>body{{background:#071018;color:#e8f6ff;font-family:Arial;margin:30px}}h1{{color:#22d3ee}}.card{{background:#0d1b28;border:1px solid #164e63;border-radius:16px;padding:18px;margin:14px 0}}pre{{white-space:pre-wrap}}</style></head>
<body><h1>⚡ BraboVPS Manager</h1><p>Autor: @VEM_BRABO • <a style=color:#facc15 href=https://t.me/allsourcesbr_canal>AllSources BR</a></p>
<div class=card><h2>Sistema</h2><pre>{html.escape(saida('uptime; free -h; df -h /'))}</pre></div>
<div class=card><h2>Servicos</h2><pre>{html.escape(saida('for s in ssh dropbear stunnel4 squid openvpn-server@server wg-quick@wg0 fail2ban brabovps-bhttp brabovps-hcr brabovps-fastdns badvpn-udpgw; do echo "$s: $(systemctl is-active $s 2>/dev/null)"; done'))}</pre></div>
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
            if not ADMIN or chat!=ADMIN: continue
            if texto.startswith("/status"): enviar(chat,subprocess.getoutput("uptime; free -h; df -h /; for s in ssh brabovps-bhttp brabovps-hcr brabovps-fastdns; do echo $s: $(systemctl is-active $s 2>/dev/null); done"))
            elif texto.startswith("/usuarios"): enviar(chat,subprocess.getoutput("cat /etc/brabovps/dados/usuarios.db 2>/dev/null || echo nenhum"))
            elif texto.startswith("/start"): enviar(chat,"⚡ BraboVPS Manager\nAutor: @VEM_BRABO\n/status /usuarios")
    except Exception: time.sleep(5)
PY
chmod 700 /opt/brabovps/painel.py /opt/brabovps/bot.py; }
instalar_painel(){ root_ok || return; preparar; instalar_pacotes python3 || { pausa; return; }; escrever_painel
 local token; token=$(head -c 18 /dev/urandom | od -An -tx1 | tr -d ' \n')
 printf 'BRABOVPS_TOKEN=%s\n' "$token" >"$BASE/painel.env"; chmod 600 "$BASE/painel.env"
 cat >/etc/systemd/system/brabovps-painel.service <<EOF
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
 systemctl daemon-reload; systemctl enable --now brabovps-painel
 ok "Painel local: http://127.0.0.1:8899/?token=$token"; aviso "Acesse por tunel SSH; nao exponha a porta sem HTTPS."; pausa; }
instalar_bot(){ root_ok || return; preparar; instalar_pacotes python3 || { pausa; return; }; escrever_painel
 aviso "Token fica somente na VPS, nunca no chat."
 local token admin; token=$(pergunta "Token do bot Telegram: "); admin=$(pergunta "Seu ID numerico Telegram: ")
 [ -n "$token" ] && [ -n "$admin" ] || { erro "Token e ID sao obrigatorios."; pausa; return; }
 printf 'TELEGRAM_TOKEN=%s\nTELEGRAM_ADMIN_ID=%s\n' "$token" "$admin" >"$BASE/bot.env"; chmod 600 "$BASE/bot.env"
 cat >/etc/systemd/system/brabovps-bot.service <<EOF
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

# ---------- Instalacao / atualizacao / verificacao ----------
instalar_self(){ root_ok || return; preparar; instalar_pacotes curl ca-certificates iproute2 procps python3 || return
 mkdir -p "$MODULOS"
 local origem; origem="$(dirname "$0")/modulos"
 if [ -f "$origem/instalar-fastdns.sh" ]; then install -m 755 "$origem/instalar-fastdns.sh" "$MODULOS/instalar-fastdns.sh"
 else curl -fsSL "$REPO_RAW/modulos/instalar-fastdns.sh" -o "$MODULOS/instalar-fastdns.sh" && chmod 755 "$MODULOS/instalar-fastdns.sh"; fi
 escrever_bhttp; escrever_hcr
 if [ -f "$0" ] && [ "$0" != "/usr/local/bin/brabovps" ]; then install -m 755 "$0" /usr/local/bin/brabovps; fi
 ok "Comando instalado: brabovps (modulos em $MODULOS)"; aviso "Abra com: sudo brabovps"; }
atualizar_self(){ root_ok || return
 if curl -fsSL "$REPO_RAW/brabovps.sh" -o /tmp/brabovps.sh && bash -n /tmp/brabovps.sh \
  && curl -fsSL "$REPO_RAW/modulos/instalar-fastdns.sh" -o "$MODULOS/instalar-fastdns.sh" \
  && curl -fsSL "$REPO_RAW/modulos/bhttp-server.py" -o "$MODULOS/bhttp-server.py" \
  && curl -fsSL "$REPO_RAW/modulos/hcr-server.py" -o "$MODULOS/hcr-server.py" \
  && python3 -m py_compile "$MODULOS/bhttp-server.py" "$MODULOS/hcr-server.py"; then
  chmod 755 "$MODULOS/instalar-fastdns.sh" "$MODULOS/bhttp-server.py" "$MODULOS/hcr-server.py"
  systemctl restart brabovps-bhttp brabovps-hcr 2>/dev/null || true
  install -m 755 /tmp/brabovps.sh /usr/local/bin/brabovps; ok "Atualizado pelo GitHub do autor ($AUTOR)."
 else erro "Falha ao atualizar."; fi; pausa; }
desinstalar(){ root_ok || return; local c; c=$(pergunta "Digite REMOVER para desinstalar o gerenciador: "); [ "$c" = REMOVER ] || { aviso "Cancelado."; return 1; }
 systemctl disable --now brabovps-painel brabovps-bot brabovps-bhttp brabovps-hcr 2>/dev/null || true
 rm -f /usr/local/bin/brabovps /etc/systemd/system/brabovps-painel.service /etc/systemd/system/brabovps-bot.service /etc/systemd/system/brabovps-bhttp.service
 systemctl daemon-reload; ok "Gerenciador removido. Dados em $BASE preservados."; }
verificar(){ banner; echo "${D}VERIFICACAO DE MODULOS E DEPENDENCIAS${N}"; local c
 for c in bash curl systemctl ss apt-get python3; do command -v "$c" >/dev/null && ok "$c" || aviso "$c ausente (instalado sob demanda)"; done
 [ -f "$MODULOS/instalar-fastdns.sh" ] && ok "Modulo FastDNS proprio: $MODULOS/instalar-fastdns.sh" || aviso "Modulo FastDNS sera baixado do repo do autor"
 [ -f "$MODULOS/bhttp-server.py" ] && ok "Servidor BHTTP proprio: $MODULOS/bhttp-server.py" || aviso "BHTTP embutido no brabovps.sh (instalado pelo menu)"
 [ -f "$MODULOS/hcr-server.py" ] && ok "Servidor HCR proprio: $MODULOS/hcr-server.py" || aviso "HCR embutido no brabovps.sh (instalado pelo menu)"
 for s in ssh dropbear stunnel4 squid openvpn-server@server wg-quick@wg0 brabovps-bhttp brabovps-hcr brabovps-fastdns badvpn-udpgw; do printf '  %-26s %s\n' "$s" "$(servico_estado "$s")"; done
 echo "Autor: $AUTOR"; echo "Canal: $CANAL"; echo "Repo: https://github.com/allsourcesbroficial/brabovps-manager"; pausa; }
ajuda(){ banner; cat <<EOF
Uso:
  sudo brabovps              abre o menu premium
  sudo brabovps --instalar   instala o comando brabovps + modulos
  brabovps --status          estado da VPS
  sudo brabovps --bhttp      gerenciador BHTTP proprio
  sudo brabovps --hcr        gerenciador HCR proprio
  sudo brabovps --fastdns    gerenciador FastDNS proprio
  brabovps --verificar       confere modulos/dependencias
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
  3  Protocolos (OpenSSH/Dropbear/Stunnel/Squid/WireGuard/OpenVPN/BadVPN)
  4  FastDNS proprio (SlowDNS + SSH)
  5  BHTTP proprio (BHP1/BHP2 + SSH)
  6  HCR proprio (HTTP Custom + SSH)
  7  Painel web + Bot Telegram
  8  Firewall / Seguranca
  9  Diagnostico
 10  Backup completo
 11  Atualizar BraboVPS
 12  Desinstalar gerenciador
  0  Sair
EOF
 case "$(pergunta 'Escolha: ')" in 1)status_geral;;2)menu_ssh;;3)menu_protocolos;;4)menu_fastdns;;5)menu_bhttp;;6)menu_hcr;;7)menu_painel_bot;;8)menu_firewall;;9)diagnostico;;10)backup;;11)atualizar_self;;12)desinstalar && return;;0)ok "Ate logo. $AUTOR";return;;*)aviso "Opcao invalida";sleep 1;;esac; done; }
simulacao(){ banner; echo "${D}MENU PRINCIPAL (SIMULACAO)${N}"; echo " 1 Estado  2 SSH  3 Protocolos  4 FastDNS  5 BHTTP  6 HCR"; echo " 7 Painel+Bot  8 Firewall  9 Diagnostico  10 Backup"; echo "11 Atualizar  12 Desinstalar  0 Sair"; [ -n "$ACAO" ] && echo "Acao simulada: $ACAO"; ok "Simulacao: nada foi alterado."; }
if [ "$SIMULAR" = 1 ]; then
 case "$ACAO" in ""|--instalar|--bhttp|--fastdns|--hcr) simulacao;; --ajuda|-h)ajuda;; --status)status_geral;; --verificar)verificar;; esac
else
 case "$ACAO" in
  --ajuda|-h)ajuda;; --status)status_geral;; --verificar)verificar;;
  --instalar)instalar_self;; --bhttp)menu_bhttp;; --fastdns)menu_fastdns;; --hcr)menu_hcr;;
  "")menu_principal;;
 esac
fi
