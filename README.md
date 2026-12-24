# ⚡ BraboVPS Manager 2.5.2

Instalador + gerenciador premium de VPS, com **todos os módulos próprios**
e interface bonita no terminal.

**Autor:** @VEM_BRABO
**Canal:** https://t.me/allsourcesbr_canal

## Instalação (um comando na VPS)

```bash
curl -fsSL "https://raw.githubusercontent.com/allsourcesbroficial/brabovps-manager/main/brabovps.sh" -o /tmp/brabovps.sh && sudo bash /tmp/brabovps.sh --instalar && sudo brabovps
```

Depois, para gerenciar: `sudo brabovps` · `sudo brabovps --bhttp` · `sudo brabovps --hcr` · `sudo fastdns`

## Controle total, sem depender de outro autor

- Todo o código do gerenciador e dos módulos está **neste repositório**,
  sob controle do autor: `brabovps.sh`, `modulos/bhttp-server.py`, `modulos/hcr-server.py`,
  `modulos/instalar-fastdns.sh`, tutoriais e testes.
- **Nenhum instalador de terceiros** é baixado ou executado. As únicas
  dependências externas são pacotes oficiais Debian/Ubuntu instalados
  via `apt` e o motor **dnstt** (software livre CC0/domínio público),
  compilado na VPS a partir da fonte oficial.
- Atualização aponta somente para este repositório.

## Módulos (todos funcionais pelo menu)

| Módulo | Porta | O que faz |
|---|---|---|
| Contas SSH | 22 | criar/listar/apagar/bloquear/senha/renovar, validade e limite de conexões (PAM) |
| OpenSSH | 22 | servidor SSH |
| Dropbear | 443 | SSH leve |
| Stunnel | 8443 | SSH sobre TLS (certificado próprio) |
| Squid | 3128 | proxy restrito a redes locais (não é proxy aberto) |
| WireGuard | 51820/UDP | servidor + cliente com QR Code, NAT |
| OpenVPN | 1194/UDP | PKI completa (easy-rsa) + cliente `.ovpn`, NAT |
| BadVPN UDPGW | 7300 local | pacote oficial da distro + serviço systemd |
| FastDNS próprio | 53/UDP | SlowDNS/DNSTT → SSH, gerenciador `fastdns`, perfil exportado |
| BHTTP próprio | 8081/TCP | servidor BHP1/BHP2 original → SSH, perfil exportado |
| HCR próprio | 8880/TCP | servidor HCR v1 original (HTTP Custom) → SSH, TLS opcional, perfil exportado |
| Painel web local | 8899 local | status com token, acesso por túnel SSH |
| Painel Web PRO (PAGO) | 8899 local | menu 14: painel web completo, licença Pix por instalação; desinstalar perde a licença |
| Loja SSH PRO (PAGO) | 8901 local | menu 15: site de venda de contas SSH, licença Pix por instalação; vendas caem no LivePix do dono |
| Acesso Root | SSH | menu 16: ativar/desativar login root por senha com backup, validação e reversão automática; também no Painel Web PRO e no bot |
| Bot Telegram | — | botões, emojis e Markdown: `/start`, `/status` completo, `/usuarios`, `/atualizacao`, `/root` seguro, `/ajuda`, só o admin |
| Firewall | — | UFW + Fail2ban com as regras dos módulos |
| Diagnóstico / Backup | — | rede, portas, erros; backup completo com chaves |

## Verificação

```bash
brabovps --verificar
brabovps --simular
python3 testes/teste-bhttp.py
python3 testes/teste-hcr.py
```

## Limites honestos

- Teste final de cada protocolo exige uma VPS descartável real
  (DNS, firewall do provedor e conexão pelo celular).
- FastDNS precisa dos registros DNS manuais (A `ns` + NS `fastdns`,
  proxy desligado) e da porta 53/UDP liberada no provedor.
- BadVPN depende do pacote oficial existir na distro (universe).
- HCR foi implementado do zero a partir dos fatos públicos do protocolo
  e testado com cliente próprio; a prova final é conectar o HTTP Custom
  real na VPS.

## Proteção do código (desde 2.2.0)

- A distribuição pública é **ofuscada**: `brabovps.sh`, o módulo FastDNS e
  os servidores BHTTP/HCR não vão em texto aberto neste repositório.
  A fonte fica guardada com o autor.
- Cada arquivo confere o próprio **SHA-256** ao abrir: se alguém alterar
  o código, ele se recusa a rodar e manda baixar o original.
- **Atualizações assinadas**: o gerenciador só aceita atualização se a
  assinatura **Ed25519** do autor (`ASSINATURA.txt`, conferida com a
  `CHAVE-PUBLICA.pem` embutida) e o SHA-256 de cada arquivo baterem.
  Sem a chave privada do autor, ninguém publica atualização válida.
- Limite honesto: ofuscação dificulta ler/copiar e a assinatura impede
  alteração disfarçada, mas quem tem root na própria VPS pode inspecionar
  o processo em execução. Não existe criptografia absoluta para script
  que roda na máquina de outra pessoa.

Conferir a assinatura manualmente (opcional, na VPS):

```bash
curl -fsSL "https://raw.githubusercontent.com/allsourcesbroficial/brabovps-manager/main/SHA256SUMS.txt" -o /tmp/SHA256SUMS.txt
curl -fsSL "https://raw.githubusercontent.com/allsourcesbroficial/brabovps-manager/main/ASSINATURA.txt" -o /tmp/ASSINATURA.txt
curl -fsSL "https://raw.githubusercontent.com/allsourcesbroficial/brabovps-manager/main/CHAVE-PUBLICA.pem" -o /tmp/CHAVE-PUBLICA.pem
base64 -d /tmp/ASSINATURA.txt > /tmp/assinatura.bin
openssl pkeyutl -verify -pubin -inkey /tmp/CHAVE-PUBLICA.pem -rawin -in /tmp/SHA256SUMS.txt -sigfile /tmp/assinatura.bin && echo ASSINATURA-OK
```

## 🐛 Suporte — reportar erro

Menu **13** do gerenciador (ou `sudo brabovps --suporte`): gera relatório **sanitizado** (sem senha, token, chave, IP nem hostname) e link pronto para abrir issue em https://github.com/allsourcesbroficial/brabovps-manager/issues — você revisa e posta com sua conta GitHub. Nenhum token fica no script e nada é enviado sozinho.

## 💎 Painel Web PRO — opção paga (menu 14)

O gerenciador no terminal continua grátis. O **Painel Web PRO** é a opção
paga: painel web completo (Dashboard, Contas SSH, Protocolos,
FastDNS, BHTTP, HCR, Bot, Firewall, Diagnóstico, Backup, Suporte),
ativado com Pix dentro do próprio painel — pagou, liberou automático.

No terminal: `sudo brabovps` → menu **14** (ou `sudo brabovps --painel-pro`).
Lá dentro está o passo a passo completo: instalar, criar a senha do
painel, abrir o túnel SSH, acessar `http://127.0.0.1:8899`, escolher o
plano e pagar o QR Pix. Tutorial: `docs/tutorial-painel-web-pro.txt`.

Regras: 1 licença = 1 instalação; cada instalação ativa novamente;
**desinstalar perde a licença** (reinstalar = comprar de novo), sem
recuperação nem transferência. Anti-crack: chave pública oficial fixada
no binário (trocar no config não libera), servidor de licenças só via
HTTPS, gate de licença também no agente root, anti-retrocesso de relógio
e heartbeat assinado com graça offline de 72h. O token LivePix fica só
no servidor de licenças do autor. Enquanto `licencas_url` em
`modulos/painel-pro.json` estiver vazio, as vendas não abriram e o menu
14 avisa sem cobrar nada.

## 🛒 Loja SSH PRO — opção paga (menu 15)

A **Loja SSH PRO** é o site de venda de contas SSH rodando na VPS do
dono: o cliente escolhe o plano, paga via Pix e recebe a conta criada
automaticamente. São **dois pagamentos separados**: a licença da loja,
paga ao autor pelo QR Pix na tela de ativação, e as vendas de contas,
pagas no **LivePix do dono da loja** — o token dele fica só na VPS
dele, e o autor não vê nem recebe esse dinheiro.

No terminal: `sudo brabovps` → menu **15** (ou `sudo brabovps --loja-ssh`).
Lá dentro está o passo a passo completo: instalar, criar a senha do
admin da loja, domínio e token LivePix do dono, abrir o túnel SSH,
acessar `http://127.0.0.1:8901`, escolher o plano da licença e pagar o
QR Pix; depois, apontar o domínio com HTTPS (Nginx) para a loja local
e divulgar. Tutorial: `docs/tutorial-loja-ssh-pro.txt`.

Regras: 1 licença = 1 instalação; cada instalação ativa novamente;
**desinstalar perde a licença** (reinstalar = comprar de novo), sem
recuperação nem transferência. Licença vencida trava só a loja; as
contas já vendidas seguem até vencer. Enquanto `licencas_url` em
`modulos/loja-ssh.json` estiver vazio, as vendas não abriram e o menu
15 avisa sem cobrar nada.
