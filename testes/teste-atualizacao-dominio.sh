#!/usr/bin/env bash
# Teste simulado BraboVPS 2.6.1: atualizacao com volta automatica,
# servico desligado continua desligado, backup SOMENTE manual e
# assistente de dominio/HTTPS com comandos falsos (nada real e tocado).
# Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal
set -uo pipefail
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
FALHAS=0
confere(){ if eval "$2"; then echo "OK   $1"; else echo "FALHA $1"; FALHAS=$((FALHAS+1)); fi; }

mkdir -p "$TMP/bin" "$TMP/base/dados" "$TMP/opt/modulos" "$TMP/systemd" \
  "$TMP/nginx-available" "$TMP/nginx-enabled" "$TMP/webroot" "$TMP/le" \
  "$TMP/loja" "$TMP/painel" "$TMP/estado-servicos" "$TMP/backups"
# Comandos falsos: systemctl, nginx, certbot, getent, curl
cat >"$TMP/bin/systemctl" <<EOF
#!/usr/bin/env bash
echo "\$*" >>"$TMP/systemctl.log"
case "\$1" in
  is-active) nome="\${@: -1}"; [ -f "$TMP/estado-servicos/\$nome.ativo" ] && { echo active; exit 0; }
             echo inactive; exit 3;;
  cat) [ -f "$TMP/estado-servicos/\$2.existe" ] || [ -f "$TMP/systemd/\$2.service" ];;
  restart) [ -f "$TMP/estado-servicos/\$2.falha-restart" ] && exit 1
           touch "$TMP/estado-servicos/\$2.ativo";;
  reload) exit 0;;
  enable) shift; [ "\$1" = "--now" ] && shift; touch "$TMP/estado-servicos/\$1.ativo";;
  daemon-reload) exit 0;;
  *) exit 0;;
esac
EOF
cat >"$TMP/bin/nginx" <<EOF
#!/usr/bin/env bash
echo "\$*" >>"$TMP/nginx.log"
if [ "\$1" = "-t" ]; then
  grep -rq "ERRO-NGINX" "$TMP/nginx-available" 2>/dev/null && exit 1
  [ -f "$TMP/nginx-falha" ] && exit 1
fi
exit 0
EOF
cat >"$TMP/bin/certbot" <<EOF
#!/usr/bin/env bash
echo "\$*" >>"$TMP/certbot.log"
dominio=""; anterior=""
for a in "\$@"; do [ "\$anterior" = "-d" ] && dominio="\$a"; anterior="\$a"; done
mkdir -p "$TMP/le/\$dominio"
echo certificado-falso >"$TMP/le/\$dominio/fullchain.pem"
echo chave-falsa >"$TMP/le/\$dominio/privkey.pem"
EOF
cat >"$TMP/bin/getent" <<'EOF'
#!/usr/bin/env bash
echo "203.0.113.10 $2"
EOF
cat >"$TMP/bin/curl" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$TMP/bin/"*
touch "$TMP/estado-servicos/brabovps-bhttp.existe" "$TMP/estado-servicos/nginx.existe" \
      "$TMP/estado-servicos/nginx.ativo"

export PATH="$TMP/bin:$PATH"
export BRABOVPS_SOURCING=1 BRABOVPS_BASE="$TMP/base" BRABOVPS_OPT_DIR="$TMP/opt" \
  BRABOVPS_MODULOS="$TMP/opt/modulos" BRABOVPS_BIN_DIR="$TMP/bin-real" \
  BRABOVPS_SYSTEMD_DIR="$TMP/systemd" BRABOVPS_LOG="$TMP/brabovps.log" \
  BRABOVPS_PAINEL_BASE="$TMP/painel" BRABOVPS_LOJA_BASE="$TMP/loja" \
  BRABOVPS_NGINX_AVAILABLE="$TMP/nginx-available" \
  BRABOVPS_NGINX_ENABLED="$TMP/nginx-enabled" \
  BRABOVPS_WEBROOT="$TMP/webroot" BRABOVPS_LE_LIVE="$TMP/le" \
  BRABOVPS_BACKUP_DIR="$TMP/backups"
mkdir -p "$TMP/bin-real"
# shellcheck disable=SC1091
. "$RAIZ/brabovps.sh" --sem-cor
pausa(){ :; }
ip_publico(){ echo 203.0.113.10; }
RESPOSTAS="$TMP/respostas"; : >"$RESPOSTAS"
pergunta(){ local v; v=$(head -1 "$RESPOSTAS"); sed -i '1d' "$RESPOSTAS"; printf '%s' "$v"; }

# --- semver ---
confere "semver maior" 'semver_maior 2.6.1 2.5.2 && ! semver_maior 2.5.2 2.6.1 && ! semver_maior 1.2.0 1.2.0'

# --- atualizacao: sucesso, servico desligado continua desligado ---
echo versao-antiga >"$TMP/componente"; echo versao-nova >"$TMP/novo"
saida=$(atualizar_arquivo_componente Teste "$TMP/novo" "$TMP/componente" 755 brabovps-bhttp "true")
confere "update troca o arquivo" '[ "$(cat "$TMP/componente")" = versao-nova ]'
confere "servico desligado nao ligou" '[ ! -f "$TMP/estado-servicos/brabovps-bhttp.ativo" ]'
confere "sem copia interna sobrando" '[ ! -e "$TMP/componente.bak-interno-$$" ]'
confere "resumo simples" 'printf "%s" "$saida" | grep -q "^OK Teste"'

# --- atualizacao: conferencia falha, volta automatica ---
echo versao-ruim >"$TMP/ruim"
saida=$(atualizar_arquivo_componente Teste "$TMP/ruim" "$TMP/componente" 755 brabovps-bhttp "false") || true
confere "rollback restaura anterior" '[ "$(cat "$TMP/componente")" = versao-nova ]'
confere "rollback nao deixa copia" '[ ! -e "$TMP/componente.bak-interno-$$" ]'
confere "resumo da falha" 'printf "%s" "$saida" | grep -q "versao anterior restaurada"'

# --- servico ativo reinicia; se nao sobe, volta ---
touch "$TMP/estado-servicos/brabovps-bhttp.ativo"
echo versao-3 >"$TMP/novo3"
atualizar_arquivo_componente Teste "$TMP/novo3" "$TMP/componente" 755 brabovps-bhttp "true" >/dev/null
confere "servico ativo foi reiniciado" 'grep -q "restart brabovps-bhttp" "$TMP/systemctl.log"'

# --- backup seguro SOMENTE manual, sem segredos ---
echo "cliente|2027-01-31|1|2026-12-01" >"$DADOS/usuarios.db"
cat >"$LOJA_SSH_BASE/loja.json" <<'JSON'
{"settings":{"store_name":"Minha Loja","livepix_token":"SEGREDO-TOKEN"},
 "plans":[{"name":"Mensal","days":30,"price_cents":1490,"limit":1,"active":true}],
 "accounts":[{"username":"cliente","expires_at":1798761600,"limit":1,"blocked":false,"password_hash":"hash-secreto","contact":"contato-secreto"}],
 "orders":[],"resellers":[]}
JSON
arquivo=$(backup_seguro_manual)
confere "backup manual criado 600" '[ -f "$arquivo" ] && [ "$(stat -c %a "$arquivo")" = 600 ]'
mkdir -p "$TMP/extraido"; tar -xzf "$arquivo" -C "$TMP/extraido"
confere "backup sem segredos" '! grep -rq "SEGREDO-TOKEN\|hash-secreto\|contato-secreto" "$TMP/extraido"'
confere "backup com planos e contas" 'grep -rq "Mensal" "$TMP/extraido" && grep -rq "cliente" "$TMP/extraido"'
confere "backup explica limite" 'grep -rq "NAO restaura licenca" "$TMP/extraido"'
confere "nenhum backup automatico/agendado no script" \
  '! grep -qiE "crontab|systemd.*timer|OnCalendar|backup automatico.*(criado|ativado)" "$RAIZ/brabovps.sh"'
confere "menu diz backup somente manual" 'grep -q "BACKUP (SOMENTE MANUAL)" "$RAIZ/brabovps.sh"'

# --- dominio/HTTPS: sucesso sem tocar site existente ---
cat >"$TMP/nginx-available/site-existente" <<'EOF'
server { listen 80; server_name outro.exemplo.com; }
EOF
ln -s "$TMP/nginx-available/site-existente" "$TMP/nginx-enabled/site-existente"
printf 'loja.exemplo.com\n\n' >"$RESPOSTAS"
dominio_configurar loja 8901 "Loja SSH PRO" >/dev/null
confere "site proprio criado com https" 'grep -q "listen 443 ssl" "$TMP/nginx-available/brabovps-loja"'
confere "proxy para porta da loja" 'grep -q "proxy_pass http://127.0.0.1:8901" "$TMP/nginx-available/brabovps-loja"'
confere "site existente intacto" 'grep -q "outro.exemplo.com" "$TMP/nginx-available/site-existente"'
confere "dominio salvo" '[ "$(dominio_salvo loja)" = loja.exemplo.com ]'
confere "certbot webroot usado" 'grep -q "certonly --webroot" "$TMP/certbot.log"'

# --- conflito: nao quebra site existente ---
printf 'outro.exemplo.com\n' >"$RESPOSTAS"
dominio_configurar painel 8899 "Painel Web PRO" >/dev/null
confere "conflito nao cria site" '[ ! -f "$TMP/nginx-available/brabovps-painel" ]'

# --- nginx -t falha: volta sozinho ---
touch "$TMP/nginx-falha"
printf 'painel.exemplo.com\n\n' >"$RESPOSTAS"
dominio_configurar painel 8899 "Painel Web PRO" >/dev/null
rm -f "$TMP/nginx-falha"
confere "falha no nginx reverte" '[ ! -f "$TMP/nginx-available/brabovps-painel" ] && [ ! -e "$TMP/nginx-enabled/brabovps-painel" ]'

# --- remover somente o proprio ---
printf 'REMOVER\n' >"$RESPOSTAS"
dominio_remover loja "Loja SSH PRO" >/dev/null
confere "remove so o proprio" '[ ! -f "$TMP/nginx-available/brabovps-loja" ] && [ -f "$TMP/nginx-available/site-existente" ]'

# --- tabela de componentes (sem rede: cache fresco) ---
printf 'ALERTA_SCRIPT=\nALERTA_PAINEL=\nALERTA_LOJA=\nALERTA_BOT=\nREMOTA_SCRIPT=2.7.0\nREMOTA_PAINEL=1.2.1\nREMOTA_LOJA=1.2.2\n' >"$CACHE_UPDATE"
tabela=$(tabela_componentes)
confere "tabela lista 9 componentes com UDP PRO" \
  'printf "%s" "$tabela" | grep -q "Gerenciador" && printf "%s" "$tabela" | grep -q "Loja SSH PRO" && printf "%s" "$tabela" | grep -q "HCR" && printf "%s" "$tabela" | grep -q "UDP PRO"'

echo
if [ "$FALHAS" -gt 0 ]; then echo "FALHOU: $FALHAS conferencia(s)"; exit 1; fi
echo "TODOS OS TESTES SIMULADOS PASSARAM"
