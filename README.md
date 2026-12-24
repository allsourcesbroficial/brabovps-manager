# ⚡ BraboVPS Manager

Instalador + gerenciador premium de VPS em um único comando.

**Autor:** @VEM_BRABO  
**Canal:** https://t.me/allsourcesbr_canal

## Instalação
```bash
curl -fsSL "https://raw.githubusercontent.com/allsourcesbroficial/brabovps-manager/main/brabovps.sh" -o /tmp/brabovps.sh && sudo bash /tmp/brabovps.sh --instalar && sudo brabovps
```

## Controle total
Todos os arquivos próprios estão neste repositório: `brabovps.sh`, módulo FastDNS em `modulos/`, e tutoriais em `docs/`. Atualização e FastDNS apontam para repositórios de `allsourcesbroficial`.

Dependências externas são somente pacotes oficiais Debian/Ubuntu instalados sob demanda e o instalador oficial HTTP Tweak Server para a rota BHTTP/FastDNS, baixado na VPS durante a instalação. Nenhum código de terceiros foi copiado para este repositório: o instalador externo não declara licença própria, então não foi espelhado — é baixado do repositório oficial na VPS. Detalhe em `DEPENDENCIAS.md`.

## Recursos
Contas SSH, OpenSSH, Dropbear, Stunnel, Squid, WireGuard, OpenVPN (pacote), BadVPN quando disponível na distro, FastDNS próprio, BHTTP, painel web local, bot Telegram, firewall, diagnóstico, backup, atualização e desinstalação.

## Verificação
```bash
brabovps --verificar
brabovps --simular
```
