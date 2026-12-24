# Mapa de módulos — BraboVPS Manager 2.5.2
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
| BHTTP (BHP1/BHP2) | servidor próprio em Python stdlib, testado local | completo |
| HCR (HTTP Custom Relay) | servidor próprio em Python stdlib (plain/TLS), testado local | completo; prova final no app real |
| Painel web / Bot Telegram | próprios (Python stdlib) | completo |
| Painel Web PRO (PAGO, menu 14) | programa próprio (Release, hash assinado) + licença Pix por instalação | completo; vendas abrem com o servidor de licenças do autor |
| Acesso Root (menu 16) | próprio, no script + Painel Web PRO + bot Telegram | completo; backup datado, drop-in sshd_config.d, sshd -t e reversão automática |
| Loja SSH PRO (PAGO, menu 15) | programa próprio (Release, hash assinado) + licença Pix por instalação; vendas SSH no LivePix do dono | completo; vendas abrem com o servidor de licenças do autor |
| Firewall / Diagnóstico / Backup | próprios (UFW/Fail2ban) | completo |

Testes locais: sintaxe bash, simulação, verificação, opção inválida,
teste BHP1/BHP2 com payload HTTP e eco de 65.000 bytes
(`testes/teste-bhttp.py`), HCR plain/TLS com eco de 65.000 bytes
(`testes/teste-hcr.py`), painel com token (401/200).
Prova final de cada protocolo: VPS descartável real + celular.
| Proteção | ofuscação + SHA-256 em cada arquivo + assinatura Ed25519 nas atualizações | completo (desde 2.2.0) |

- **Suporte GitHub Issues** (menu 13): relatório sanitizado + link pré-preenchido; template `.github/ISSUE_TEMPLATE/erro.yml`.
