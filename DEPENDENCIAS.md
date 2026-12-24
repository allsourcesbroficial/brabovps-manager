# Dependências e controle — BraboVPS Manager 2.5.1
Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal

## Próprios neste repositório (controle total do autor)
- `brabovps.sh` — instalador + gerenciador em distribuição protegida/ofuscada (inclui BHTTP e HCR embutidos, também protegidos). A fonte fica com o autor.
- `SHA256SUMS.txt` + `ASSINATURA.txt` + `CHAVE-PUBLICA.pem` — integridade e assinatura Ed25519 do autor; atualizações sem assinatura válida são recusadas.
- `modulos/bhttp-server.py` — servidor BHTTP BHP1/BHP2 original (Python stdlib).
- `modulos/hcr-server.py` — servidor HCR v1 original (Python stdlib, TLS opcional).
- `modulos/instalar-fastdns.sh` — FastDNS próprio (instalador + gerenciador).
- `docs/`, `testes/`, `assets/`.
- `modulos/painel-pro.json` — config assinada do Painel Web PRO (URL de licenças + chave pública oficial). O binário do painel vai como asset da Release `painel-pro-v1.1.0`, baixado só com hash conferido na lista assinada.
- `modulos/loja-ssh.json` — config assinada da Loja SSH PRO (URL de licenças + chave pública oficial). O binário da loja vai como asset da Release `loja-ssh-v1.0.0`, baixado só com hash conferido na lista assinada. O token LivePix das vendas é do dono da loja e fica só na VPS dele, nunca neste repositório.

## Sistema (pacotes oficiais Debian/Ubuntu via apt, sob demanda)
curl, ca-certificates, iproute2, procps, python3, git, golang-go,
openssh-server, dropbear, stunnel4, openssl, squid, wireguard, qrencode,
openvpn, easy-rsa, badvpn (se existir na distro), ufw, fail2ban, iptables.
Cada pacote sob a sua licença, instalado pelo gerenciador da distro.

## Motor livre compilado da fonte oficial
- dnstt (SlowDNS): software CC0/domínio público. O módulo FastDNS compila
  o `dnstt-server` na VPS a partir da fonte oficial
  (www.bamsoftware.com/git/dnstt.git). Nenhum binário de terceiro é
  espelhado neste repositório.

## Serviços de rede usados só quando o recurso é acionado
- api.ipify.org — apenas para mostrar o IP público (diagnóstico/perfis).
- api.telegram.org — apenas o bot, se o autor configurar.

## O que NÃO existe mais (desde v2.0.0)
- Nenhum instalador/gerenciador de outro autor é baixado, executado ou
  copiado. BHTTP, HCR e FastDNS são implementação própria/legal.
- Nenhum nome, ID ou código de outro autor neste repositório.
