# Dependências e controle — BraboVPS Manager 2.7.5
Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal

## Próprios neste repositório (controle total do autor)
- `brabovps.sh` — instalador + gerenciador em distribuição protegida/ofuscada (inclui BHTTP e HCR embutidos, também protegidos). A fonte fica com o autor.
- `SHA256SUMS.txt` + `ASSINATURA.txt` + `CHAVE-PUBLICA.pem` — integridade e assinatura Ed25519 do autor; atualizações sem assinatura válida são recusadas.
- `modulos/bhttp-server.py` — servidor BHTTP BHP1/BHP2 original.
- `modulos/hcr-server.py` — servidor HCR v1 original (proteção TLS opcional).
- `modulos/instalar-fastdns.sh` — FastDNS próprio (instalador + gerenciador).
- `modulos/udppro-auth.py` — autenticador local original do UDP PRO (só 127.0.0.1).
- `modulos/udppro-LICENSE.txt` — aviso e texto MIT do núcleo aberto do UDP PRO.
- `docs/`, `testes/`, `assets/`.
- `modulos/painel-pro.json` — config assinada do Painel Web PRO (URL de licenças + chave pública oficial). O binário do painel vai como asset da Release `painel-pro-v1.2.1`, baixado só com hash conferido na lista assinada.
- `modulos/loja-ssh.json` — config assinada da Loja SSH PRO (URL de licenças + chave pública oficial). O binário da loja vai como asset da Release `loja-ssh-v1.2.2`, baixado só com hash conferido na lista assinada. O token LivePix das vendas é do dono da loja e fica só na VPS dele, nunca neste repositório.

## Sistema (pacotes oficiais Debian/Ubuntu via apt, sob demanda)
curl, ca-certificates, iproute2, procps, python3, git, golang-go,
openssh-server, dropbear, stunnel4, openssl, squid, wireguard, qrencode,
openvpn, easy-rsa, badvpn (se existir na distro), ufw, fail2ban, iptables,
nginx e certbot (somente no assistente de domínio e HTTPS dos menus 14/15,
com confirmação do dono).
Cada pacote sob a sua licença, instalado pelo gerenciador da distro.

## Núcleo aberto do UDP PRO (MIT, versão e hash fixados)
- Hysteria 2 **2.14.1** (licença MIT, Copyright 2023 Toby), baixado
  na VPS somente da origem oficial do projeto
  (github.com/HyNetworks/hysteria, release app/v2.14.1) e recusado
  se o SHA-256 divergir do fixado no gerenciador:
  amd64 `365d2ad2c8c3c5318930ed85f9ed2c204154af4159da327d44253f66fc200115`,
  arm64 `01dc94b66fbe0b59e8ccfcc9884bf86436f705aa85d5ad91b41e4392edc2ac18`.
  Nenhum binário dele é espelhado neste repositório. Autenticação,
  menus, perfil, ACL e regras são do BraboVPS. Não é HTTP Custom
  UDP nem ZIVPN; nenhum código, asset ou binário deles é usado.
- Consulta de nomes do UDP PRO pelo resolvedor seguro
  1.1.1.1:443 (SNI cloudflare-dns.com), declarado na privacidade.

## Motor livre compilado da fonte oficial
- dnstt (SlowDNS): software CC0/domínio público. O módulo FastDNS compila
  o `dnstt-server` na VPS a partir da fonte oficial
  (www.bamsoftware.com/git/dnstt.git). Nenhum binário de terceiro é
  espelhado neste repositório.

## Serviços de rede usados só quando o recurso é acionado
- api.ipify.org — apenas para mostrar o IP público (diagnóstico/perfis).
- api.telegram.org — apenas o bot, se o dono configurar. Os avisos
  automáticos do bot leem somente usuário, validade e servidor das contas
  e a validade/plano da licença: nunca senha, contato ou token.
- Emissor de certificado gratuito (Let's Encrypt via certbot) — somente no
  assistente de domínio e HTTPS, quando o dono confirma.
- Servidor de licenças do autor (`licencas.papoze.com`, HTTPS) — somente
  ao ativar/renovar Painel Web PRO ou Loja SSH PRO e na conferência periódica da licença
  assinado da licença; vai o identificador daquela instalação e o plano.
- LivePix — o Pix da licença é gerado pelo servidor de licenças do autor;
  as vendas de contas SSH caem no LivePix do dono da loja, com o token
  dele guardado só na VPS dele. Nenhum token LivePix vai neste repositório.
- GitHub (repositório e Releases do autor) — atualização do gerenciador e
  download dos binários do painel/loja, sempre com assinatura e hash
  conferidos antes de instalar.

## O que NÃO existe mais (desde v2.0.0)
- Nenhum instalador/gerenciador de outro autor é baixado, executado ou
  copiado. BHTTP, HCR e FastDNS são implementação própria/legal.
- Nenhum nome, ID ou código de outro autor neste repositório.
