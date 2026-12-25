#!/usr/bin/env bash
# Teste visual BraboVPS 2.7.2: moldura simetrica centralizada,
# informacoes no topo, temas persistentes, animacao leve e
# progresso animado ao ativar/desativar/atualizar/instalar.
set -u
cd "$(dirname "$0")/.." || exit 1
falhas=0
confere(){ if [ "$2" = 0 ]; then echo "OK $1"; else echo "FALHA $1"; falhas=$((falhas+1)); fi; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
export BRABOVPS_BASE="$TMP/base"; mkdir -p "$BRABOVPS_BASE"

for colunas in 44 80 120; do
  saida=$(BRABOVPS_COLUNAS=$colunas bash brabovps.sh --simular --sem-cor)
  printf '%s' "$saida" | grep -q '19  Tema e cores'; confere "menu 19 tema em $colunas" $?
  printf '%s' "$saida" | grep -q 'Versão'; confere "info topo versao $colunas" $?
  printf '%s' "$saida" | grep -q 'IP público'; confere "info topo IP $colunas" $?
  COLUNAS_TESTE=$colunas SAIDA_TESTE="$saida" python3 - <<'PY'
import os,sys
lim=int(os.environ['COLUNAS_TESTE']); linhas=os.environ['SAIDA_TESTE'].splitlines()
assert linhas and max(len(x) for x in linhas)<=lim, "linha estourou"
mold=[x for x in linhas if x.strip()]
assert mold[0].strip().startswith('╭') and mold[0].strip().endswith('╮'), "topo moldura"
assert mold[-1].strip().startswith('╰') and mold[-1].strip().endswith('╯'), "fim moldura"
for x in mold:
    e=len(x)-len(x.lstrip(' ')); d=lim-len(x.rstrip(' '))
    assert abs(e-d)<=1, f"margens desequilibradas {e}/{d}: {x!r}"
    assert x.strip()[0] in '╭├│╰' and x.strip()[-1] in '╮┤│╯', f"fora da moldura: {x!r}"
txt="\n".join(linhas)
assert txt.index('Versão') < txt.index('Menu principal') < txt.index('Estado da VPS')
assert txt.index('Tema') < txt.index('Menu principal')
PY
  confere "moldura simetrica centralizada $colunas" $?
done

estado=$(BRABOVPS_COLUNAS=44 bash brabovps.sh --simular --status --sem-cor)
printf '%s' "$estado" | grep -q 'BadVPN/UDPGW'; confere "estado inclui BadVPN/UDPGW" $?
printf '%s' "$estado" | grep -q 'Painel Web PRO'; confere "estado inclui Painel Web PRO" $?
if printf '%s' "$estado" | grep -qE 'Netid|Local Address|users:\('; then echo "FALHA estado ss cru"; falhas=$((falhas+1)); else echo "OK estado sem ss cru"; fi

diag=$(BRABOVPS_COLUNAS=44 BRABOVPS_SOURCING=1 bash -c 'source ./brabovps.sh --sem-cor; SIMULAR=1; diagnostico')
printf '%s' "$diag" | grep -q 'Diagnóstico'; confere "diagnostico resumido" $?
if printf '%s' "$diag" | grep -qE 'Netid|journalctl|kex_exchange'; then echo "FALHA diag cru"; falhas=$((falhas+1)); else echo "OK diag sem cru"; fi

BRABOVPS_SOURCING=1 bash -c 'source ./brabovps.sh --sem-cor; tema_salvar roxo; anim_salvar desligada'
grep -q '^TEMA=roxo$' "$BRABOVPS_BASE/tema.env"; confere "tema salvo" $?
grep -q '^ANIMACAO=desligada$' "$BRABOVPS_BASE/tema.env"; confere "animacao salva" $?
saida=$(BRABOVPS_COLUNAS=80 bash brabovps.sh --simular --sem-cor)
printf '%s' "$saida" | grep -q 'Roxo e rosa'; confere "tema persiste na reabertura" $?
for tema in brabo menta roxo azul laranja branco; do
  BRABOVPS_TEMA=$tema BRABOVPS_SOURCING=1 bash -c 'source ./brabovps.sh --sem-cor; tema_valido "$TEMA" && [ -n "$(tema_nome)" ]'
  confere "tema $tema valido" $?
done
BRABOVPS_SOURCING=1 bash -c 'source ./brabovps.sh --sem-cor; tema_salvar brabo; anim_salvar ligada'
grep -q '^TEMA=brabo$' "$BRABOVPS_BASE/tema.env"; confere "volta ao tema padrao" $?

prog=$(BRABOVPS_COLUNAS=44 BRABOVPS_SOURCING=1 bash -c '
source ./brabovps.sh --sem-cor; banner; ui_titulo "Teste progresso"
progresso_inicio 3 "Instalando"
progresso_executar "Baixando arquivo" sleep 0.1
progresso_executar "Conferindo assinatura" true
progresso_executar "Configurando serviço" true
progresso_fim "Instalação concluída"
SERVICO_NOME="BHTTP" servico_acao desativar servico-inexistente-brabovps-teste || erro "Desativar falhou como esperado no teste"
ui_fechar' 2>&1)
printf '%s' "$prog" | grep -q '\[1/3\] Baixando arquivo'; confere "progresso etapa 1/3" $?
printf '%s' "$prog" | grep -q 'CONCLUÍDO'; confere "progresso concluido com tempo" $?
printf '%s' "$prog" | grep -q 'Desativando BHTTP falhou'; confere "progresso desativar com falha clara" $?
if printf '%s' "$prog" | grep -v 'Disco' | grep -qE '[0-9]+%'; then echo "FALHA percentual inventado"; falhas=$((falhas+1)); else echo "OK sem percentual inventado"; fi
if printf '%s' "$prog" | grep -q $'\r'; then echo "FALHA spinner sem TTY"; falhas=$((falhas+1)); else echo "OK sem spinner sem TTY"; fi

abriu=$(BRABOVPS_FORCAR_ABRIR=1 BRABOVPS_SOURCING=1 bash -c 'source ./brabovps.sh --sem-cor; menu_principal(){ echo MENU-ABERTO; }; abrir_menu_apos_instalar')
printf '%s' "$abriu" | grep -q 'MENU-ABERTO'; confere "instalacao interativa abre menu" $?
naoabriu=$(BRABOVPS_SOURCING=1 bash -c 'source ./brabovps.sh --sem-cor; menu_principal(){ echo NAO-DEVERIA; }; abrir_menu_apos_instalar')
if printf '%s' "$naoabriu" | grep -q 'NAO-DEVERIA'; then echo "FALHA abriu sem TTY"; falhas=$((falhas+1)); else echo "OK sem TTY nao abre menu"; fi
bash brabovps.sh --simular --instalar-sem-abrir --sem-cor >/dev/null; confere "opcao so instalar aceita" $?

fast=$(BRABOVPS_COLUNAS=44 bash modulos/instalar-fastdns.sh --simular --sem-cor)
printf '%s' "$fast" | grep -q 'FASTDNS PRÓPRIO'; confere "FastDNS moldura/topo" $?
printf '%s' "$fast" | grep -q 'Desativar FastDNS'; confere "FastDNS desativar visivel" $?

if [ "$falhas" = 0 ]; then echo "TODOS OS TESTES VISUAIS PASSARAM"; else echo "$falhas FALHAS VISUAIS"; exit 1; fi
