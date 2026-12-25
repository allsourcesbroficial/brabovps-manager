#!/usr/bin/env bash
# Testes de integracao do menu 18 (UDP PRO) sem root real: sourcing com
# base temporaria, validacao de porta, config/perfil sem segredo
# interno, backup seguro sem senha/pin/segredo e simulacoes.
# Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal
set -uo pipefail
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
export BRABOVPS_SOURCING=1 BRABOVPS_BASE="$TMP/base"
export BRABOVPS_MODULOS="$TMP/modulos" BRABOVPS_LOG="$TMP/log.txt"
export BRABOVPS_OPT_DIR="$TMP/opt" BRABOVPS_BIN_DIR="$TMP/bin"
export BRABOVPS_SYSTEMD_DIR="$TMP/systemd"
mkdir -p "$BRABOVPS_BASE/udppro" "$BRABOVPS_MODULOS" "$BRABOVPS_SYSTEMD_DIR"
falhas=0
confere(){ if [ "$2" = 0 ]; then echo "OK   $1"; else echo "FALHA $1"; falhas=1; fi; }

# shellcheck disable=SC1091
source "$RAIZ/brabovps.sh" --sem-cor

udppro_validar_porta 36712; confere "porta padrao aceita" $?
for p in 22 53 443 1194 3128 7300 8081 8443 8880 8899 8901 39101 39102 51820 80 1023 65536 abc ""; do
  if udppro_validar_porta "$p"; then confere "porta protegida recusada: $p" 1; fi
done
echo "OK   portas protegidas recusadas"

printf 'HOST=127.0.0.1\nPORTA=36799\nUSUARIO=dono1\nSENHA=senha-dono-teste\nLIMITE_DONO=2\n' >"$BASE/udppro/udppro.env"
printf 'USUARIO=dono1\nSENHA=senha-dono-teste\nLIMITE_DONO=2\nAUTH_SECRET=segredo-interno-teste\nSTATS_SECRET=segredo-stats-teste\nAUTH_PORT=39101\nSTATS_PORT=39102\n' >"$BASE/udppro/auth.env"
chmod 600 "$BASE/udppro/udppro.env"
udppro_gerar_certificado 127.0.0.1 >/dev/null; confere "certificado por instalacao" $?
udppro_escrever_config; confere "config e perfil gerados" $?
grep -q "listen: :36799" "$BASE/udppro/config.yaml"; confere "config uma porta UDP" $?
grep -q "169.254.0.0/16" "$BASE/udppro/config.yaml"; confere "ACL metadata/privados" $?
grep -q "dst.port == 25" "$BASE/udppro/config.yaml"; confere "ACL porta 25" $?
if grep -q "segredo-interno-teste\|segredo-stats-teste" "$BASE/udppro-perfil.txt"; then
  confere "perfil sem segredo interno" 1; else confere "perfil sem segredo interno" 0; fi
grep -q "Nao e HTTP Custom UDP" "$BASE/udppro-perfil.txt"; confere "perfil aviso honesto" $?
[ "$(stat -c %a "$BASE/udppro/udppro.env")" = 600 ]; confere "env dono 600" $?
[ "$(stat -c %a "$BASE/udppro-perfil.txt")" = 600 ]; confere "perfil 600" $?

escrever_udppro_auth; escrever_udppro_licenca
cmp -s "$MODULOS/udppro-auth.py" "$RAIZ/modulos/udppro-auth.py"
confere "autenticador embutido igual ao arquivo" $?
grep -q "licenca MIT" "$MODULOS/udppro-LICENSE.txt"; confere "licenca MIT presente" $?
python3 "$MODULOS/udppro-auth.py" --version | grep -q "2.7.1"
confere "versao autenticador 2.7.1" $?

# Conflito de porta UDP detectado com escuta real local.
python3 -c "import socket,time; s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM); s.bind(('127.0.0.1',36798)); time.sleep(5)" &
pid=$!; sleep 1
udppro_porta_ocupada 36798; confere "conflito de porta UDP detectado" $?
kill "$pid" 2>/dev/null || true

# Nome reservado/colisao da conta de tunel (sem criar usuario real).
if garantir_conta_tunel udppro root x 2>/dev/null; then
  confere "reservado recusado" 1; else confere "reservado recusado" 0; fi
if garantir_conta_tunel udppro bhttp x 2>/dev/null; then
  confere "colisao modulo recusada" 1; else confere "colisao modulo recusada" 0; fi

# Simulacoes e ajuda.
saida="$(BRABOVPS_SOURCING=0 "$RAIZ/brabovps.sh" --simular --sem-cor 2>&1)"
printf '%s' "$saida" | grep -qE "18[[:space:]]+UDP PRO"; confere "simulacao menu 18" $?
saida="$(BRABOVPS_SOURCING=0 "$RAIZ/brabovps.sh" --simular --udppro --sem-cor 2>&1)"
printf '%s' "$saida" | grep -q -- "--udppro"; confere "simulacao flag --udppro" $?
saida="$(BRABOVPS_SOURCING=0 "$RAIZ/brabovps.sh" --ajuda --sem-cor 2>&1)"
printf '%s' "$saida" | grep -q -- "--udppro"; confere "ajuda mostra --udppro" $?

# Guardas textuais: sem faixa ampla, sem curl|bash, hash fixado.
if grep -Eq "1:65535|1-65535|DNAT.*65535|curl[^|]*\|[[:space:]]*(ba)?sh" "$RAIZ/brabovps.sh"; then
  confere "sem faixa ampla nem curl pipe shell" 1
else confere "sem faixa ampla nem curl pipe shell" 0; fi
grep -q 'UDPPRO_NUCLEO_VERSAO="2.14.1"' "$RAIZ/brabovps.sh"
confere "nucleo versao fixada" $?
grep -q "365d2ad2c8c3c5318930ed85f9ed2c204154af4159da327d44253f66fc200115" "$RAIZ/brabovps.sh"
confere "hash amd64 fixado" $?
grep -q "01dc94b66fbe0b59e8ccfcc9884bf86436f705aa85d5ad91b41e4392edc2ac18" "$RAIZ/brabovps.sh"
confere "hash arm64 fixado" $?

if [ "$falhas" = 0 ]; then echo "TODOS OS TESTES UDP PRO (SHELL) PASSARAM"; else
  echo "FALHOU teste-udppro.sh"; exit 1; fi
