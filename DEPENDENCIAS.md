# Dependências e controle
Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal

Próprios neste repo: brabovps.sh; modulos/instalar-fastdns.sh; docs; assets.
Sistema (apt oficial, sob demanda): curl, ca-certificates, iproute2, procps, git, openssh-server, dropbear, stunnel4, openssl, squid, wireguard, qrencode, openvpn, easy-rsa, badvpn (se existir), ufw, fail2ban, python3.
Externos baixados na VPS: HTTP Tweak Server Installer oficial (rota BHTTP e base FastDNS), api.ipify.org apenas diagnóstico, api.telegram.org apenas bot configurado.
Limites: OpenVPN instala pacote/easy-rsa, geração completa cliente ainda não automatizada; BadVPN depende da distro; teste final exige VPS descartável.
