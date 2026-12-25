# Mapa de módulos — BraboVPS Manager 2.7.2
Autor: @VEM_BRABO | Canal: https://t.me/allsourcesbr_canal

Regra do projeto: só entra código próprio ou código cuja licença permite
usar, mantendo os avisos. Módulo sem licença declarada não é copiado nem
executado: é substituído por implementação própria.

| Módulo | Implementação | Estado |
|---|---|---|
| Contas SSH | própria (useradd/PAM limits) | completo |
| OpenSSH / Dropbear / Stunnel / Squid | pacotes apt + config própria | completo |
| WireGuard | pacote apt + servidor/cliente/QR próprios | completo |
| OpenVPN | pacote apt + PKI easy-rsa + cliente .ovpn próprios | completo |
| BadVPN UDPGW | pacote apt oficial + serviço próprio | completo onde a distro oferece |
| FastDNS (SlowDNS) | módulo próprio + motor dnstt CC0 compilado da fonte oficial | completo (DNS manual) |
| BHTTP (BHP1/BHP2) | servidor próprio, testado local | completo |
| HCR (HTTP Custom Relay) | servidor próprio (com ou sem proteção TLS), testado local | completo; prova final no app real |
| Painel simples / Bot Telegram | próprios | completo; bot com avisos automáticos proativos só para o admin (vencimentos, serviços, disco, memória, carga, certificado, licença, atualização), com cooldown e recuperação |
| UDP PRO próprio (menu 18) | autenticação/menus/perfil próprios + núcleo aberto Hysteria 2 MIT 2.14.1 oficial com SHA-256 fixado | completo local; porta única 36712/UDP padrão, conta do dono + contas da loja deste servidor, limite, vigia que derruba vencida/bloqueada, ACL privados/metadados/porta 25, certificado por instalação com pin; não é HTTP Custom UDP/ZIVPN; prova final VPS+celular |
| Painel Web PRO 1.2.1 (PAGO, menu 14) | programa próprio (Release `painel-pro-v1.2.1`, hash assinado, fonte com o autor) + licença Pix por instalação | completo; segurança com duas etapas/sessões/registro, backup somente manual, domínio/HTTPS, Acesso Root, seção UDP PRO e diagnóstico UDP |
| Acesso Root (menu 16) | próprio, no script + Painel Web PRO + bot Telegram | completo; backup datado, drop-in sshd_config.d, sshd -t e reversão automática |
| Loja SSH PRO 1.2.2 (PAGO, menu 15) | programa próprio (Release `loja-ssh-v1.2.2`, hash assinado, fonte com o autor) + licença Pix por instalação; vendas SSH no LivePix do dono | completo; teste grátis, cupons, área do cliente, personalização/preços do dono (nasce sem plano/preço pronto), relatórios, backup somente manual, multissservidor central+nós com licença própria por servidor, UDP PRO com mesmo usuário/senha neste servidor |
| Firewall / Diagnóstico | próprios (UFW/Fail2ban) | completo |
| Atualizar componentes (menu 11) | próprio, assinatura + hash | completo; tabela de 9 componentes, tudo ou um, volta automática se a conferência falhar, serviço desligado continua desligado, sem pedir token |
| Domínio e HTTPS (menus 14/15) | próprio (Nginx + certificado gratuito via webroot) | completo; arquivo próprio por produto, sem alterar sites existentes, volta automática |
| Backup | próprio | **somente manual** (botão do dono no painel/loja ou menu 10); seguro sem segredos ou completo com chaves; nada automático/agendado |

Testes locais: sintaxe bash, simulação, verificação, opção inválida,
teste BHP1/BHP2 com payload HTTP e eco de 65.000 bytes
(`testes/teste-bhttp.py`), HCR plain/TLS com eco de 65.000 bytes
(`testes/teste-hcr.py`), bot sem token real: marcos de vencimento,
cooldown, contas sem segredos e MarkdownV2 (`testes/teste-bot-monitor.py`),
atualização com volta automática, backup manual e domínio/HTTPS com
comandos falsos (`testes/teste-atualizacao-dominio.sh`), guardas de
segurança/privacidade (`testes/teste-seguranca.sh`), UDP PRO
(`testes/teste-udppro.py` e `testes/teste-udppro.sh`: dono/loja,
limite, vigia, ACL e núcleo oficial local), painel com token (401/200).
Prova final de cada protocolo: VPS descartável real + celular.

| Proteção | ofuscação + SHA-256 em cada arquivo + assinatura Ed25519 nas atualizações | completo (desde 2.2.0) |

- **Suporte GitHub Issues** (menu 13): relatório sanitizado + link pré-preenchido; template `.github/ISSUE_TEMPLATE/erro.yml`.
