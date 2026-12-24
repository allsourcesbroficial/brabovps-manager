#!/usr/bin/env bash
# FastDNS - instalador + gerenciador, implementacao propria do BraboVPS
# Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal
# Tunel DNS (SlowDNS) para o SSH da VPS usando o motor dnstt, software
# livre CC0/dominio publico, compilado na VPS a partir da fonte oficial
# (www.bamsoftware.com). Nenhum instalador de terceiros e usado.
set -uo pipefail
VERSAO="2.0.1"; AUTOR="@VEM_BRABO"; CANAL="https://t.me/allsourcesbr_canal"
BASE="/etc/brabovps/fastdns"; BIN="/usr/local/bin/dnstt-server"
SERVICO="brabovps-fastdns"; DNSTT_FONTE="https://www.bamsoftware.com/git/dnstt.git"
SIMULAR=0; SEM_COR=0; DOMINIO=""; ACAO=""
while [ $# -gt 0 ]; do case "$1" in
  --simular|--sim) SIMULAR=1;; --sem-cor) SEM_COR=1;;
  --dominio) [ -n "${2:-}" ] && [ "${2#--}" = "$2" ] || { echo "Falta o dominio depois de --dominio" >&2; exit 2; }; DOMINIO="$2"; shift;;
  --gerenciar|--menu|--status|--ajuda|-h)
    [ -z "$ACAO" ] || { echo "Opcoes conflitantes: $ACAO e $1" >&2; exit 2; }
    case "$1" in --gerenciar|--menu) ACAO=menu;; --status) ACAO=status;; *) ACAO=ajuda;; esac;;
  *) echo "Opcao desconhecida: $1" >&2; exit 2;;
esac; shift; done
if [ "$SEM_COR" = 1 ] || [ -n "${NO_COLOR:-}" ] || [ ! -t 1 ]; then C="";D="";G="";Y="";R="";N=""; else C=$'\033[36m';D=$'\033[1m';G=$'\033[32m';Y=$'\033[33m';R=$'\033[31m';N=$'\033[0m'; fi
linha(){ printf '%s\n' "${C}════════════════════════════════════════════════════════════${N}"; }
banner(){ clear 2>/dev/null || true; linha; printf '%s\n' "${D}${C}        ⚡  F A S T D N S  ⚡${N}"; printf '%s\n' "${Y}        SlowDNS com SSH  •  BraboVPS Manager${N}"; printf '%s\n' "        Autor: ${D}$AUTOR${N}  •  Canal: $CANAL"; printf '%s\n' "        Versao $VERSAO"; linha; }
ok(){ printf '%s\n' "${G}✓${N} $*"; }; aviso(){ printf '%s\n' "${Y}⚠${N} $*"; }; erro(){ printf '%s\n' "${R}✖${N} $*"; }
pausa(){ [ "$SIMULAR" = 1 ] && return; [ -t 0 ] || return 0; printf '\nEnter para voltar...'; read -r _ </dev/tty 2>/dev/null || true; }
pergunta(){ local p="$1" v=""; printf '%s' "${Y}➤${N} $p" >/dev/tty; read -r v </dev/tty || true; printf '%s' "$v"; }
root_ok(){ [ "$(id -u)" = 0 ] || { erro "Execute com sudo."; return 1; }; }
validar_dominio(){ [[ "$1" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?(\.[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?)+$ ]]; }
validar_usuario(){ [[ "$1" =~ ^[a-z_][a-z0-9_-]{2,30}$ ]]; }
cfg(){ grep -E "^$1=" "$BASE/fastdns.env" 2>/dev/null | head -1 | cut -d= -f2-; }
instalar_pacotes(){ export DEBIAN_FRONTEND=noninteractive; apt-get update -qq && apt-get install -y -qq "$@" || { erro "Falha nos pacotes: $*"; return 1; }; }

compilar_dnstt(){
  [ -x "$BIN" ] && { ok "Motor dnstt ja instalado: $BIN"; return 0; }
  aviso "Compilando o motor dnstt (CC0) da fonte oficial..."
  instalar_pacotes git golang-go ca-certificates || return 1
  local tmp; tmp=$(mktemp -d)
  git clone --depth 1 "$DNSTT_FONTE" "$tmp/dnstt" || { erro "Falha ao baixar a fonte oficial do dnstt."; rm -rf "$tmp"; return 1; }
  (cd "$tmp/dnstt/dnstt-server" && GOFLAGS=-mod=mod GOCACHE="$tmp/gocache" go build -o "$BIN" .) \
    || { erro "Falha ao compilar o dnstt-server."; rm -rf "$tmp"; return 1; }
  rm -rf "$tmp"; chmod 755 "$BIN"; ok "Motor dnstt compilado e instalado."
}

criar_conta_ssh(){
  local u="$1" p="$2"
  if id "$u" >/dev/null 2>&1; then echo "$u:$p" | chpasswd; ok "Senha da conta $u atualizada.";
  else useradd -m -s /bin/false "$u" && echo "$u:$p" | chpasswd && ok "Conta SSH $u criada."; fi
}

exportar_perfil(){
  local dir="/root/brabovps-fastdns-perfil-$(date +%F-%H%M%S)"
  mkdir -p "$dir"; chmod 700 "$dir"
  cat >"$dir/fastdns-perfil.json" <<EOF
{
  "tipo": "fastdns-slowdns-ssh",
  "autor": "$AUTOR",
  "canal": "$CANAL",
  "zona": "$(cfg ZONA)",
  "chave_publica": "$(cat "$BASE/server.pub" 2>/dev/null)",
  "usuario": "$(cfg USUARIO)",
  "senha": "$(cfg SENHA)",
  "servidor_ssh": "127.0.0.1:22 (via tunel)",
  "dns_resolver_sugerido": "8.8.8.8"
}
EOF
  cat >"$dir/LEIA-ME.txt" <<EOF
FastDNS (SlowDNS + SSH) - Autor: $AUTOR
No aplicativo compativel com SlowDNS/DNSTT, preencha:
  Zona/Dominio do tunel : $(cfg ZONA)
  Chave publica         : $(cat "$BASE/server.pub" 2>/dev/null)
  Usuario SSH           : $(cfg USUARIO)
  Senha SSH             : (a do arquivo fastdns-perfil.json)
  Resolver DNS          : 8.8.8.8 (ou o da operadora)
Este perfil contem a senha. Nao poste em grupo publico.
EOF
  chmod 600 "$dir"/*; ok "Perfil exportado: $dir"; aviso "Contem a senha do tunel. Nao poste em grupo publico."
}

instalar(){
  root_ok || return 1
  local dominio="$DOMINIO"
  [ -n "$dominio" ] || dominio=$(pergunta "Dominio (ex: seudominio.com): ")
  validar_dominio "$dominio" || { erro "Dominio invalido. Use seudominio.com, sem https://"; return 1; }
  local zona="fastdns.$dominio" ns="ns.$dominio" bind="0.0.0.0:53"
  if ss -uln 2>/dev/null | grep -q '127.0.0.53:53'; then
    local ip; ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    [ -n "$ip" ] && bind="$ip:53" && aviso "Porta 53 local ocupada pelo resolvedor interno; usando $bind."
  fi
  banner; printf '%s\n' "${D}PLANO FASTDNS${N}"
  echo "  Zona do tunel : $zona"
  echo "  Nameserver    : $ns (aponte o A para o IP desta VPS)"
  echo "  Escuta        : UDP $bind -> SSH 127.0.0.1:22"
  echo "  ☐ DNS manual  : A ns -> IP da VPS | NS fastdns -> $ns | proxy DESLIGADO"
  echo "  ☐ Provedor    : liberar 53/UDP no firewall do painel da VPS"
  local conf; conf=$(pergunta "Instalar agora? [s/N]: ")
  case "$conf" in s|S|sim|SIM) ;; *) aviso "Cancelado."; return 0;; esac
  compilar_dnstt || return 1
  mkdir -p "$BASE"; chmod 700 "$BASE"
  [ -f "$BASE/server.key" ] || "$BIN" -gen-key -privkey-file "$BASE/server.key" -pubkey-file "$BASE/server.pub" || return 1
  chmod 600 "$BASE/server.key"; chmod 644 "$BASE/server.pub"
  local usuario senha
  usuario=$(cfg USUARIO); usuario=${usuario:-fastdns}
  senha=$(cfg SENHA); [ -n "$senha" ] || senha=$(head -c 9 /dev/urandom | od -An -tx1 | tr -d ' \n')
  criar_conta_ssh "$usuario" "$senha" || return 1
  cat >"$BASE/fastdns.env" <<EOF
DOMINIO=$dominio
ZONA=$zona
NS=$ns
BIND=$bind
USUARIO=$usuario
SENHA=$senha
EOF
  chmod 600 "$BASE/fastdns.env"
  cat >"/etc/systemd/system/$SERVICO.service" <<EOF
[Unit]
Description=BraboVPS FastDNS (SlowDNS/DNSTT) - Autor: $AUTOR
After=network.target
[Service]
ExecStart=$BIN -udp $bind -privkey-file $BASE/server.key $zona 127.0.0.1:22
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target
EOF
  systemctl daemon-reload; systemctl enable --now "$SERVICO" || { erro "Servico nao subiu. Veja: journalctl -u $SERVICO -n 30"; return 1; }
  if command -v ufw >/dev/null && ufw status 2>/dev/null | grep -qi "Status: active"; then ufw allow 53/udp; ok "UFW liberou 53/udp"; fi
  # comando de gerenciamento
  if [ -f "$0" ] && [ "$0" != "/usr/local/bin/fastdns" ]; then install -m 755 "$0" /usr/local/bin/fastdns; ok "Comando instalado: fastdns"; fi
  sleep 1; status_fastdns
  exportar_perfil
  linha; ok "FastDNS instalado. Gerencie com: sudo fastdns"; linha
}

status_fastdns(){
  banner; printf '%s\n' "${D}ESTADO FASTDNS${N}"
  if [ -f "$BASE/fastdns.env" ]; then
    echo "  Zona    : $(cfg ZONA)"; echo "  Usuario : $(cfg USUARIO)"
    echo "  Chave   : $(cat "$BASE/server.pub" 2>/dev/null)"
  else aviso "FastDNS ainda nao instalado."; fi
  printf '  Servico : '; systemctl is-active "$SERVICO" 2>/dev/null || echo parado
  echo "  Porta 53:"; ss -ulnp 2>/dev/null | grep -E ':53[[:space:]]' || aviso "  nada ouvindo na 53/UDP"
}

menu(){
  while true; do banner; cat <<EOF
${D}GERENCIAR FASTDNS${N}  Autor: $AUTOR
 1 Instalar / reinstalar
 2 Estado do servidor
 3 Exportar perfil do cliente
 4 Trocar usuario e gerar nova senha
 5 Reiniciar rota
 6 Atualizar motor dnstt (fonte oficial)
 7 Desativar rota
 0 Sair
EOF
  case "$(pergunta 'Escolha: ')" in
   1) instalar; pausa;;
   2) status_fastdns; pausa;;
   3) root_ok && exportar_perfil; pausa;;
   4) root_ok || continue; local u p; u=$(pergunta "Novo usuario: "); validar_usuario "$u" || { erro "Usuario invalido."; pausa; continue; }
      p=$(head -c 9 /dev/urandom | od -An -tx1 | tr -d ' \n'); criar_conta_ssh "$u" "$p" \
      && sed -i "s/^USUARIO=.*/USUARIO=$u/;s/^SENHA=.*/SENHA=$p/" "$BASE/fastdns.env" \
      && { ok "Usuario/senha trocados. Senha antiga invalidada."; exportar_perfil; }; pausa;;
   5) root_ok && systemctl restart "$SERVICO" && ok "FastDNS reiniciado"; pausa;;
   6) root_ok || continue; rm -f "$BIN"; compilar_dnstt && systemctl restart "$SERVICO" && ok "Motor atualizado"; pausa;;
   7) root_ok || continue; local c; c=$(pergunta "Digite DESATIVAR para desligar o FastDNS: ")
      [ "$c" = DESATIVAR ] && systemctl disable --now "$SERVICO" && ok "FastDNS desativado" || aviso "Cancelado."; pausa;;
   0) return;; *) aviso "Opcao invalida"; sleep 1;;
  esac; done
}

ajuda(){ banner; cat <<EOF
Uso:
  sudo bash instalar-fastdns.sh --dominio seudominio.com   instala
  sudo fastdns                                              gerenciador
  sudo bash instalar-fastdns.sh --status                    estado
  bash instalar-fastdns.sh --simular                        previa
Autor: $AUTOR
Canal: $CANAL
EOF
}

simulacao(){ banner; echo "${D}GERENCIAR FASTDNS (SIMULACAO)${N}"; echo " 1 Instalar  2 Estado  3 Exportar  4 Trocar senha"; echo " 5 Reiniciar  6 Atualizar motor  7 Desativar  0 Sair"; [ -n "$DOMINIO" ] && echo "Dominio simulado: $DOMINIO"; ok "Simulacao: nada foi alterado."; }
if [ "$SIMULAR" = 1 ]; then
  case "$ACAO" in ajuda)ajuda;; status)status_fastdns;; *)simulacao;; esac
else
  case "$ACAO" in
    ajuda) ajuda;; status) status_fastdns;; menu) menu;;
    "") if [ -n "$DOMINIO" ]; then instalar; else menu; fi;;
  esac
fi
