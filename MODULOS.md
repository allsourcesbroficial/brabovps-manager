# Mapa de módulos e licenças — BraboVPS Manager
Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal
Conferido em 24/12/2026 a partir dos pacotes de módulos guardados pelo autor.

## Regra deste projeto
Só entra neste repositório código próprio ou código cuja licença permite
redistribuir, mantendo aviso de copyright e licença. Módulo sem licença
declarada NÃO é copiado, renomeado nem republicado aqui: ele é baixado da
origem oficial na VPS durante a instalação, ou substituído por
implementação própria.

## O que já é próprio (neste repo)
- `brabovps.sh` — instalador + gerenciador (SSH, protocolos, painel, bot,
  firewall, diagnóstico, backup, atualização).
- `modulos/instalar-fastdns.sh` — FastDNS próprio (instalador + gerenciador).

## Dependência externa baixada na VPS (não copiada)
- HTTP Tweak Server Installer (Wyr-Hub): scripts do instalador sem licença
  própria declarada na raiz; por isso nada dele é espelhado aqui. Os motores
  que ele traz têm licenças próprias incluídas no pacote oficial
  (DNSTT CC0, Hysteria MIT, MasterDnsVPN MIT, Xray MPL-2.0,
  OpenSSL Apache-2.0, Slipstream, Soar, Go BSD).
  Uso: download do pacote oficial da Release na instalação, com SHA-256.

## Referência estudada, sem cópia
- VPS-MANAGER (PhoenixxZ2023): sem LICENSE na raiz para o código principal.
  Só duas licenças pontuais dentro dele: `core/xray/LICENSE` (MIT,
  PhoenixxZ2023 — vale para aquela pasta) e
  `core/masterdns/LICENSE-MasterDnsVPN` (MIT, Amin Mahmoudi).
  `vendor/new-slow` declara republicação com autorização dada àquele
  projeto — autorização não transferível para este.
  Conclusão: menus/scripts/binários dele não entram aqui.

## Componentes abertos que podem ser baixados da origem oficial
Baixar da Release oficial na VPS (não precisa espelhar binário no GitHub):
- Xray-core (XTLS) — MPL-2.0, com LICENSE no pacote.
- Hysteria (apernet) v1.3.5 e app/v2.2.1 — MIT.
- BadVPN (ambrop72) — BSD-3-Clause (COPYING no fonte); preferir pacote apt.
- DNSTT — CC0. MasterDnsVPN — MIT. OpenSSL — Apache-2.0.
Sem licença confirmada nos pacotes recebidos (não espelhar):
- udp-zivpn, New-Slow/slowdns, hcr-server, BHTTP superflash, Xray-install
  (script), painel web de terceiro.

## Links quebrados encontrados nos pacotes (não usar)
- Xray-install `install-release.sh.sha256` — 404.
- Hysteria `v2.2.1` (tag errada; certo é `app/v2.2.1`) — 404.
- zivpn v1.0.8, udp-custom (hexpn e ADMRufu), rogellevi/VPS-MANAGER
  (BHTTP.py, hcr-server, wsproxy.py, sshws.sh), gol/php-8.5.12-vps — 404.

## Inventário conferido (guardado pelo autor, fora do GitHub)
- parte1: 184 entradas, 77,9 MB — módulos do próprio repo de referência.
- parte2: 41 entradas, 90,8 MB — binários externos (Xray, Hysteria,
  BadVPN fonte, zivpn, slowdns, hcr, BHTTP superflash).
- parte3: 7 entradas, 58,1 MB — pacote oficial HTTP Tweak (13 motores).
- Nenhum script recebido foi executado nesta conferência; só listagem e
  leitura de licenças/LEIA-ME.
- O Drive sinalizou os ZIPs como malware/spam na API; download feito como
  dono dos arquivos, sem executar conteúdo. Tratar binário de terceiro
  sempre como não confiável até conferir SHA-256 da origem oficial.

## Para controle total de verdade
1. Manter neste repo tudo que é próprio (já feito).
2. Dependência sem licença: ou autorização escrita do autor, ou
   implementação própria da rota (BHTTP/FastDNS) em etapa futura.
3. Binário aberto: baixar da Release oficial com SHA-256 conferido —
   espelhar 150 MB de binário no GitHub não aumenta controle e quebra
   a regra de licença quando ela não existe.
