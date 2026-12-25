# ⚡ BraboVPS Manager 2.7.3

Instalador + gerenciador premium de VPS, com **todos os módulos próprios**
e interface bonita no terminal.

**Autor:** @VEM_BRABO
**Canal:** https://t.me/allsourcesbr_canal

## Instalação (um comando na VPS)

Instalação com verificação (recomendado): baixa o script, a lista de
hashes e a assinatura do autor, confere a assinatura Ed25519 e o
SHA-256 do script, e só então instala. Um comando por linha:

```bash
curl -fsSL "https://raw.githubusercontent.com/allsourcesbroficial/brabovps-manager/main/brabovps.sh" -o /tmp/brabovps.sh
curl -fsSL "https://raw.githubusercontent.com/allsourcesbroficial/brabovps-manager/main/SHA256SUMS.txt" -o /tmp/SHA256SUMS.txt
curl -fsSL "https://raw.githubusercontent.com/allsourcesbroficial/brabovps-manager/main/ASSINATURA.txt" -o /tmp/ASSINATURA.txt
curl -fsSL "https://raw.githubusercontent.com/allsourcesbroficial/brabovps-manager/main/CHAVE-PUBLICA.pem" -o /tmp/CHAVE-PUBLICA.pem
base64 -d /tmp/ASSINATURA.txt > /tmp/assinatura.bin
openssl pkeyutl -verify -pubin -inkey /tmp/CHAVE-PUBLICA.pem -rawin -in /tmp/SHA256SUMS.txt -sigfile /tmp/assinatura.bin && echo ASSINATURA-OK
grep " brabovps.sh$" /tmp/SHA256SUMS.txt | sed "s| brabovps.sh| /tmp/brabovps.sh|" | sha256sum -c -
sudo bash /tmp/brabovps.sh --instalar
```

Ao concluir, a instalação interativa **abre o menu principal
sozinha**, com todas as opções. Para automação, use
`sudo bash /tmp/brabovps.sh --instalar-sem-abrir` e abra depois
com `sudo brabovps`.

Se a assinatura ou o hash não conferirem, não instale: baixe de novo
do repositório oficial. Sem `openssl` na VPS, instale antes com
`sudo apt-get update && sudo apt-get install -y openssl ca-certificates`
— o gerenciador nunca aceita atualização conferindo só o hash.

Depois, para gerenciar: `sudo brabovps` · `sudo brabovps --bhttp` · `sudo brabovps --hcr` · `sudo fastdns`

## Controle total, sem depender de outro autor

- Todo o código do gerenciador e dos módulos do terminal está **neste
  repositório** em distribuição protegida, sob controle do autor:
  `brabovps.sh`, `modulos/bhttp-server.py`, `modulos/hcr-server.py`,
  `modulos/instalar-fastdns.sh`, `modulos/udppro-auth.py`,
  `modulos/udppro-LICENSE.txt`, tutoriais e testes. Painel Web PRO e
  Loja SSH PRO são programas próprios do autor distribuídos só como
  binário nas Releases (`painel-pro-v1.2.1` e `loja-ssh-v1.2.2`), com
  hash conferido na lista assinada; a fonte deles fica com o autor.
- **Nenhum instalador de terceiros** é baixado ou executado. As únicas
  dependências externas são pacotes oficiais Debian/Ubuntu instalados
  via `apt`, o motor **dnstt** (software livre CC0/domínio público),
  compilado na VPS a partir da fonte oficial, e o núcleo aberto do
  **UDP PRO** (Hysteria 2, licença MIT, versão 2.14.1 fixada),
  baixado somente da origem oficial do projeto e conferido por
  SHA-256 fixado antes de instalar (amd64 e arm64). A autenticação,
  os menus, o perfil e as regras do UDP PRO são do BraboVPS.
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
| UDP PRO próprio | 36712/UDP | menu 18: túnel UDP em uma porta só, conta do dono + contas da Loja SSH PRO deste servidor com o mesmo usuário/senha, perfil exportado; grátis, como BHTTP/HCR/FastDNS |
| Painel web local | 8899 local | status com token, acesso por túnel SSH |
| Painel Web PRO (PAGO) | 8899 local | menu 14: painel web completo, licença Pix por instalação; desinstalar perde a licença |
| Loja SSH PRO (PAGO) | 8901 local | menu 15: site de venda de contas SSH, licença Pix por instalação; vendas caem no LivePix do dono |
| Acesso Root | SSH | menu 16: ativar/desativar login root por senha com backup, validação e reversão automática; também no Painel Web PRO e no bot |
| Bot Telegram | — | botões, emojis e MarkdownV2, só o admin: `/start`, `/status`, `/usuarios`, `/atualizacao`, `/monitor` (avisos automáticos), `/root` seguro, `/ajuda` |
| Firewall | — | UFW + Fail2ban com as regras dos módulos |
| Diagnóstico / Backup | — | rede, portas, erros; backup **somente manual** (seguro sem segredos ou completo com chaves) |

## Novidades da 2.7.3 (correção urgente)

- **Corrigida a opção inválida ao digitar números:** a borda da
  moldura não entra mais na resposta do menu. Opções 0–19 e
  submenus voltam a aceitar o número digitado, com ou sem espaços.
- **Topo em duas fileiras lado a lado** e **menu em colunas**
  (três no computador, duas no celular), textos mais curtos.
- **Moldura fechada embaixo**, inclusive abaixo do prompt.

## Novidades da 2.7.2

- **Moldura ao redor de tudo, bem centralizada:** menu principal,
  submenus, Estado e Diagnóstico dentro de uma moldura simétrica,
  menor que a tela, com margens equilibradas no celular estreito e
  no computador. Nenhuma linha quebra a moldura.
- **Informações no topo, antes das opções:** versão e estado de
  atualização, autor, canal, sistema, servidor, IP público,
  memória, disco, tempo ligada, data e tema escolhido.
- **Tema e cores (menu 19):** Brabo ciano/dourado (padrão), Verde
  menta, Roxo e rosa, Azul gelo, Laranja e vermelho e Branco e
  cinza. O tema fica salvo e continua nas próximas aberturas;
  voltar ao padrão é a opção 1 do menu 19. No mesmo menu dá para
  ligar/desligar a animação.
- **Animação leve:** abertura e transição de telas rápidas, pulso
  discreto em sucesso/atenção/erro e spinner no progresso, sempre
  respeitando o tema. Sem TTY, sem cor ou com animação desligada,
  vira texto simples, sem atrasar o uso.
- **Progresso animado ao instalar, ativar, desativar, reiniciar e
  atualizar:** etapa atual/total, atividade clara (baixando,
  conferindo assinatura/hash, instalando pacotes, configurando
  serviço), spinner e tempo decorrido. Sem percentual inventado:
  quando não há medida real, mostra etapa + atividade + tempo.
  Se falhar, a animação para e mostra a etapa e o motivo.
- **Instalação já abre o menu:** ao concluir a instalação
  interativa, o menu principal abre sozinho com todas as opções.
  Automação usa `--instalar-sem-abrir`.
- Estado inclui BadVPN/UDPGW, Painel Web PRO e Loja SSH PRO na
  lista de serviços.
- Nenhuma função, licença, preço, módulo ou regra de backup foi
  alterada. Backup continua somente manual.

## Novidades da 2.7.1

- **Visual do terminal menor, centralizado e responsivo:** menu
  principal, submenus, Estado e Diagnóstico adaptam a largura ao
  celular estreito e ao computador, com respiro lateral, opções
  alinhadas, descrição curta, cores consistentes e acentos corrigidos.
- **Estado da VPS em resumo limpo** e **Diagnóstico claro
  primeiro**, sem despejar lista completa de portas/logs por padrão.

## Novidades da 2.7.0

- **UDP PRO próprio (menu 18, grátis):** túnel UDP em **uma porta só**
  (padrão **36712/UDP**, configurável com recusa de porta protegida e
  de conflito; sem faixa ampla e sem redirecionamento de todas as
  portas). Instalar, estado, exportar perfil, trocar usuário/senha do
  dono (com tratamento da conta antiga), reiniciar, atualizar pelo
  menu 11 e desativar com confirmação. Certificado gerado na própria
  instalação, com código de conferência no perfil — nenhum
  certificado ou chave vem embutido. Contas da **Loja SSH PRO deste
  servidor** entram com o mesmo usuário e a mesma senha enquanto
  estiverem ativas, não vencidas, não bloqueadas e dentro do limite
  de conexões do plano; vencer ou bloquear derruba a sessão.
  Renovação e troca de senha refletem sem duplicar conta. Destinos
  privados, locais, de metadados e saída na porta 25 são recusados.
  **Não é HTTP Custom UDP e não é ZIVPN** e não funciona nesses
  modos: use aplicativo compatível aberto que aceite o link/perfil
  exportado. O BadVPN local 127.0.0.1:7300 continua sendo outro
  serviço, distinto. Contas criadas só no terminal/Painel, sem
  conferência segura de senha, não entram no UDP PRO — ele usa a
  conta de túnel do dono e as contas da loja. No multissservidor,
  instale o UDP PRO em cada servidor onde quiser oferecer: a conta
  vale no servidor onde ela vive, sem promessa automática por nó.
- **Painel Web PRO 1.2.1 e Loja SSH PRO 1.2.2:** painel com seção
  UDP PRO (estado, reiniciar, desativar e exportar perfil com
  confirmação extra; instalar continua no menu 18) e diagnóstico
  incluindo UDP; loja nova já nasce com UDP PRO 36712 no texto de
  portas, área do cliente e entrega com instruções simples sem
  mostrar a senha de novo, e loja existente sem alteração automática
  do texto de portas do dono.
- **Avisos automáticos no bot (só admin):** contas vencendo em 7, 3, 1 dia,
  hoje e vencidas (gerenciador, loja e sistema, com o servidor de cada
  conta quando houver), serviço instalado que caiu e quando voltou, disco
  em 85%/95%, memória, VPS sobrecarregada, certificado HTTPS e licença do
  painel/loja vencendo e atualização disponível. Cada aviso sai uma vez
  por marco, sem spam. Liga/desliga e limiares em `/monitor` no bot ou no
  menu 7, opção 3.
- **Menu 11 Atualizar componentes:** tabela com gerenciador, painel simples,
  bot, Painel Web PRO, Loja SSH PRO, FastDNS, BHTTP, HCR e UDP PRO (estado, versão
  atual, versão nova e aviso). Atualiza tudo ou um só, com assinatura e
  hash conferidos, sem pedir token, senha ou licença. Licença, dados,
  planos, preços e tokens são preservados, serviço desligado continua
  desligado e, se a conferência falhar, o componente volta sozinho para a
  versão anterior.
- **Assistente de domínio e HTTPS** nos menus 14 (opção 6) e 15 (opção 7):
  DNS guiado, conferência do apontamento, arquivo próprio por produto,
  certificado gratuito e volta automática se algo falhar, sem alterar
  sites que já existem na VPS.
- **Acesso Root no bot** continua consultivo e seguro: estado real do SSH,
  sem pedir nem mostrar senha. Ativar, desativar e trocar a senha é pelo
  menu 16 ou pelo Painel Web PRO. Ações do bot ficam registradas localmente.
- **Painel Web PRO 1.2.0 e Loja SSH PRO 1.2.1 (as 12 melhorias + correção de nome):** teste
  grátis e cupons na loja, área do cliente, avisos de vencimento com
  mensagem pronta para envio manual, segurança do painel (duas etapas,
  códigos de recuperação de uso único, sessões revogáveis, bloqueio
  progressivo, registro de ações e confirmação extra em ação sensível),
  backup somente manual sem segredos, personalização e preços sempre
  do dono (a loja nasce sem plano e sem preço pronto), status público
  limpo e manutenção sem derrubar conta ativa, relatórios/exportação
  sem segredo, assistente de domínio/HTTPS do painel, aviso de versão
  nova com estado interno local para o bot/monitor e multissservidor.
- **Outros servidores (multissservidor da Loja SSH PRO):** a loja
  central vende em vários servidores e cada servidor extra é uma
  instalação própria, com licença Loja SSH PRO própria, pareamento
  assinado de uso único, capacidade com reserva de vaga no checkout e
  escolha do cliente ou automática pela menor lotação. Servidor fora
  do ar sai da venda nova sem derrubar as contas dele; trabalho pago
  espera na fila e entrega quando ele volta. O Painel Web PRO
  gerencia a VPS onde está instalado.

## Backup: somente manual

Não existe backup automático, agendado ou periódico no BraboVPS. Backup
só quando o dono pede: botão manual no Painel Web PRO e na Loja SSH PRO,
ou menu 10 do gerenciador. O **backup seguro manual** guarda somente dados
não secretos (contas com validade, planos e preços da loja, domínios,
versões e estado dos serviços): sem senhas, tokens, chaves nem licença.
Por isso ele **não restaura licença nem senha** — licença continua por
instalação (desinstalar perde, reinstalar exige comprar de novo) e as
senhas devem ser guardadas separadas. O backup completo manual continua
existindo para quem quer as configurações e chaves, com o aviso de que
contém segredos. Atualizar pelo menu 11 não cria arquivo de backup para
o usuário.

## Verificação

```bash
brabovps --verificar
brabovps --simular
python3 testes/teste-bhttp.py
python3 testes/teste-hcr.py
python3 testes/teste-bot-monitor.py
bash testes/teste-atualizacao-dominio.sh
bash testes/teste-seguranca.sh
python3 testes/teste-udppro.py
bash testes/teste-udppro.sh
```

## Segurança e privacidade (auditoria 2.7.1, mantida na 2.7.3)

Auditoria concluiu: sem spyware, telemetria oculta, minerador,
backdoor, chave plantada, usuário fantasma nem senha padrão. Correções
incorporadas:

- **Contas de túnel (BHTTP/HCR/FastDNS/UDP PRO)** aparecem no gerenciador
  (menu 2, listar, e no estado de cada módulo). Trocar o usuário
  bloqueia, apaga ou mantém a conta antiga, com confirmação. Nome
  reservado, conta de sistema e colisão com conta de outro módulo são
  recusados; redefinir a senha de conta alheia exige digitar a
  confirmação.
- **Desinstalação (menu 12)** tem duas opções claras: remover só o
  gerenciador preservando dados/licença/contas/Acesso Root, ou limpeza
  completa apagando tudo do BraboVPS — e a licença do painel/loja é
  perdida, conforme a regra. A tela lista o que fica e o que sai.
- **Minimização:** avisos automáticos do bot nascem **desligados** e só
  ligam se você escolher; nomes de conta vão mascarados no Telegram e
  o journal vai sem IP, usuário, e-mail nem segredo; relatório de
  suporte sanitizado (inclusive usuários) em arquivo temporário
  seguro; IP público com cache de 1 hora. Menu **17 Privacidade**
  explica o que sai da VPS, para onde e por quê (GitHub na
  atualização, Telegram se configurar, LivePix do dono e do autor da
  licença, DNS/certificado, IP público e, no UDP PRO, a consulta de nomes
  pelo resolvedor seguro 1.1.1.1:443).
- **Rede/instalação:** sem `openssl`, o gerenciador instala o
  verificador ou aborta a atualização — nunca degrada para só hash.
  O motor dnstt é compilado de **commit fixado** da fonte oficial,
  conferido antes de compilar. Painel Web PRO e Loja SSH PRO só
  instalam depois de assinatura + hash conferidos e do programa
  responder à conferência.
- **Guardas automatizadas** em `testes/teste-seguranca.sh`: falham se
  surgirem termos de mineração, `useradd` fora dos pontos conhecidos,
  URL externa não aprovada ou escrita em sudoers, chave SSH, cron ou
  hosts.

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
e conferência de licença assinada, com até 72h sem contato com o servidor. O token LivePix fica só
no servidor de licenças do autor. A config assinada
`modulos/painel-pro.json` já aponta para o servidor de licenças oficial
e para a Release `painel-pro-v1.2.1`: o menu 14 baixa o binário, confere
assinatura e hash, instala e ativa com Pix automático.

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
e divulgar. A loja nasce sem nenhum plano e sem preço pronto: nome,
dias, limite e valor quem define é o dono, no admin. Tutorial:
`docs/tutorial-loja-ssh-pro.txt`.

Regras: 1 licença = 1 instalação; cada instalação ativa novamente;
**desinstalar perde a licença** (reinstalar = comprar de novo), sem
recuperação nem transferência. Licença vencida trava só a loja; as
contas já vendidas seguem até vencer. A config assinada
`modulos/loja-ssh.json` já aponta para o servidor de licenças oficial
e para a Release `loja-ssh-v1.2.2`: o menu 15 baixa o binário, confere
assinatura e hash, instala e ativa com Pix automático.
