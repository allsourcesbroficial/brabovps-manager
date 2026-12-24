# Dependências e controle
Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal

Próprios neste repo: brabovps.sh; modulos/instalar-fastdns.sh; docs. Autor unico: @VEM_BRABO (GitHub allsourcesbroficial, canal https://t.me/allsourcesbr_canal). Nenhum nome, ID ou codigo de outro autor foi copiado para ca.
Sistema (apt oficial, sob demanda): curl, ca-certificates, iproute2, procps, git, openssh-server, dropbear, stunnel4, openssl, squid, wireguard, qrencode, openvpn, easy-rsa, badvpn (se existir), ufw, fail2ban, python3.
Externos baixados na VPS: HTTP Tweak Server Installer oficial (rota BHTTP e base FastDNS), api.ipify.org apenas diagnóstico, api.telegram.org apenas bot configurado.
Limites: OpenVPN instala pacote/easy-rsa, geração completa cliente ainda não automatizada; BadVPN depende da distro; teste final exige VPS descartável.

Licenca da dependencia externa: o instalador HTTP Tweak Server (Wyr-Hub) nao declara licenca propria para seus scripts (sem LICENSE na raiz; apenas licencas dos componentes em licenses/). Por isso ele NAO foi espelhado/copiado neste repositorio: e baixado do repositorio oficial na VPS durante a instalacao, e o nome/comando httptweak-server permanece como identificador dessa dependencia. Pacotes apt sao oficiais Debian/Ubuntu, cada um sob sua licenca, instalados pelo gerenciador da distro.
Mapa completo de módulos, licenças e links quebrados: ver MODULOS.md (conferido 24/12/2026 a partir dos pacotes guardados pelo autor; nada de terceiro copiado).
