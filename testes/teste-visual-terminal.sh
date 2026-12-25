#!/usr/bin/env bash
# Teste do visual do terminal BraboVPS 2.7.1: bloco menor e
# centralizado, responsivo, sem despejar portas/logs por padrão.
set -u
cd "$(dirname "$0")/.." || exit 1
falhas=0
confere(){ if [ "$2" = 0 ]; then echo "OK $1"; else echo "FALHA $1"; falhas=$((falhas+1)); fi; }

for colunas in 44 80 120; do
  saida=$(BRABOVPS_COLUNAS=$colunas bash brabovps.sh --simular --sem-cor)
  printf '%s' "$saida" | grep -q 'Menu principal'
  confere "menu $colunas colunas" $?
  printf '%s' "$saida" | grep -q '18  UDP PRO próprio'
  confere "menu 18 em $colunas colunas" $?
  COLUNAS_TESTE=$colunas SAIDA_TESTE="$saida" python3 - <<'PY'
import os,sys
limite=int(os.environ['COLUNAS_TESTE'])
linhas=os.environ['SAIDA_TESTE'].splitlines()
sys.exit(0 if linhas and max(len(x) for x in linhas)<=limite else 1)
PY
  confere "nenhuma linha passa de $colunas colunas" $?
done

estado=$(BRABOVPS_COLUNAS=44 bash brabovps.sh --simular --status --sem-cor)
printf '%s' "$estado" | grep -q 'Estado da VPS'
confere "estado resumido" $?
if printf '%s' "$estado" | grep -qE 'Netid|Local Address|users:\('; then
  echo "FALHA estado despejou ss cru"; falhas=$((falhas+1))
else echo "OK estado sem ss cru"; fi

diag=$(BRABOVPS_COLUNAS=44 BRABOVPS_SOURCING=1 bash -c 'source ./brabovps.sh --sem-cor; SIMULAR=1; diagnostico')
printf '%s' "$diag" | grep -q 'Diagnóstico'
confere "diagnóstico resumido" $?
if printf '%s' "$diag" | grep -qE 'Netid|journalctl|kex_exchange'; then
  echo "FALHA diagnóstico despejou detalhe cru"; falhas=$((falhas+1))
else echo "OK diagnóstico sem detalhe cru"; fi

fast=$(BRABOVPS_COLUNAS=44 bash modulos/instalar-fastdns.sh --simular --sem-cor)
printf '%s' "$fast" | grep -q 'FastDNS próprio'
confere "FastDNS no mesmo visual" $?

if [ "$falhas" = 0 ]; then echo "TODOS OS TESTES VISUAIS PASSARAM"; else echo "$falhas FALHAS VISUAIS"; exit 1; fi
