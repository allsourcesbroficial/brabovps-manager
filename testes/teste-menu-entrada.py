#!/usr/bin/env python3
# Regressao 2.7.3: digitar numeros de verdade num PTY.
# A 2.7.3 capturava a borda da moldura junto da resposta em $(pergunta)
# e qualquer numero virava "Opcao invalida". Este teste falha nela.
import os, pty, select, signal, sys, tempfile, time
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def rodar(colunas, passos):
    pid, fd = pty.fork()
    if pid == 0:
        os.chdir(RAIZ)
        base=tempfile.mkdtemp(); open(os.path.join(base,"cache-atualizacoes.env"),"w").write("ALERTA_SCRIPT=\nALERTA_PAINEL=\nALERTA_LOJA=\nALERTA_BOT=\n")
        import shutil; shutil.copy(os.path.join(RAIZ,"modulos/painel-pro.json"),os.path.join(base,"cache-painel-pro.json")); shutil.copy(os.path.join(RAIZ,"modulos/loja-ssh.json"),os.path.join(base,"cache-loja-ssh.json"))
        os.environ.update(BRABOVPS_BASE=base, BRABOVPS_COLUNAS=str(colunas),
                          TERM="xterm", BRABOVPS_ANIMACAO="desligada")
        os.execvp("bash", ["bash", "brabovps.sh", "--sem-cor"])
    saida = b""
    def ler(espera=0.35):
        nonlocal saida
        fim = time.time() + espera
        while time.time() < fim:
            r, _, _ = select.select([fd], [], [], 0.1)
            if r:
                try: d = os.read(fd, 65536)
                except OSError: break
                if not d: break
                saida += d; fim = time.time() + espera
    ler(1.2)
    for passo in passos:
        os.write(fd, passo.encode() + b"\n"); ler(0.8)
    try: os.kill(pid, signal.SIGTERM)
    except ProcessLookupError: pass
    try: os.waitpid(pid, 0)
    except ChildProcessError: pass
    return saida.decode(errors="replace")
falhas = []
def confere(nome, ok):
    print(("OK " if ok else "FALHA ") + nome)
    if not ok: falhas.append(nome)
# fluxo principal: invalido de verdade, vazio, espacos, estado, protocolos,
# tema, diagnostico, privacidade e sair -- sem ativar modulo nenhum
txt = rodar(44, ["99", "", " 1 ", "", "3", "0", "19", "2", "", "0",
                 "9", "0", "17", "", "0"])
confere("99 e opcao invalida de verdade", txt.count("Opção inválida") == 2)  # 99 + Enter vazio
confere("1 com espacos abre Estado", "Estado da VPS" in txt and "BadVPN/UDPGW" in txt)
confere("3 abre Protocolos com BadVPN", "Protocolos" in txt and "BadVPN" in txt)
confere("19 abre Tema e troca", "Tema e cores" in txt and "Verde menta aplicado" in txt)
confere("9 abre Diagnostico", "Diagnóstico" in txt)
confere("17 abre Privacidade", "PRIVACIDADE" in txt)
confere("0 sai do menu", "Até logo" in txt)
confere("topo em duas fileiras", "Versão" in txt and "IP" in txt and "RAM" in txt)
# cada submenu seguro abre e volta com 0
for op, nome in [("2","Contas SSH"),("5","BHTTP"),("6","HCR"),("7","bot"),
                 ("8","Firewall"),("10","Backup"),("13","Suporte"),
                 ("14","Painel Web PRO"),("15","Loja SSH PRO"),
                 ("16","Acesso Root"),("18","UDP PRO")]:
    t = rodar(80, [op, "0", "0"])
    confere(f"submenu {op} abre e volta", nome.lower() in t.lower() and "Até logo" in t
            and "Opção inválida" not in t)
# 4 FastDNS e 11 Atualizar podem pedir rede/root: so confere que nao
# respondem "opcao invalida" ao numero certo (mata apos abrir)
for op in ["4", "11", "12"]:
    t = rodar(80, [op, "0", "0"])
    confere(f"opcao {op} nao e invalida", "Opção inválida" not in t)
if falhas:
    print(f"{len(falhas)} FALHAS DE ENTRADA"); sys.exit(1)
print("TODOS OS TESTES DE ENTRADA PASSARAM")
