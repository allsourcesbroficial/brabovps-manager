#!/usr/bin/env python3
# Regressao: digitar numeros no menu antigo funcional (sem ativar modulos).
import fcntl, os, pty, select, subprocess, sys, tempfile, termios, time, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
script = sys.argv[1] if len(sys.argv) > 1 else str(root / 'brabovps.sh')
tmp = tempfile.mkdtemp(prefix='brabovps-teste-')
mock = pathlib.Path(tmp) / 'bin'; mock.mkdir()
for name, body in {
 'systemctl': '#!/bin/sh\ncase "$*" in *is-active*|cat*) exit 3;; *) exit 0;; esac\n',
 'ss': '#!/bin/sh\nexit 0\n',
 'curl': '#!/bin/sh\necho 203.0.113.10\n',
 'ping': '#!/bin/sh\necho "2 packets transmitted, 2 received, 0% packet loss"\n',
 'journalctl': '#!/bin/sh\nexit 0\n',
}.items():
    p = mock / name; p.write_text(body); p.chmod(0o755)
base = pathlib.Path(tmp) / 'base'; base.mkdir()
(base / 'cache-atualizacoes.env').write_text('ALERTA_SCRIPT=\nALERTA_PAINEL=\nALERTA_LOJA=\nALERTA_BOT=\nREMOTA_SCRIPT=2.7.0\nREMOTA_PAINEL=1.2.1\nREMOTA_LOJA=1.2.2\n')
env = dict(os.environ)
env.update({
 'PATH': str(mock) + ':' + env.get('PATH',''),
 'BRABOVPS_BASE': tmp + '/base', 'BRABOVPS_OPT_DIR': tmp + '/opt',
 'BRABOVPS_MODULOS': tmp + '/opt/modulos', 'BRABOVPS_BIN_DIR': tmp + '/bin2',
 'BRABOVPS_SYSTEMD_DIR': tmp + '/systemd', 'BRABOVPS_LOG': tmp + '/log',
 'TERM': 'xterm', 'NO_COLOR': '1',
})
master, slave = pty.openpty()
def _ctty():
    os.setsid(); fcntl.ioctl(slave, termios.TIOCSCTTY, 0)
proc = subprocess.Popen(['bash', script], stdin=slave, stdout=slave, stderr=slave, env=env, close_fds=True, preexec_fn=_ctty)
os.close(slave)
out = b''
def read_until(needle, timeout=15):
    global out
    end = time.time() + timeout
    while needle.encode() not in out:
        if time.time() > end:
            raise AssertionError(f'timeout esperando {needle!r}\n' + out.decode(errors='ignore')[-3000:])
        r,_,_ = select.select([master], [], [], 0.2)
        if r:
            try: data = os.read(master, 65536)
            except OSError: break
            if not data: break
            out += data
def send(s):
    os.write(master, (s + '\r').encode()); time.sleep(0.35)
try:
    read_until('MENU PRINCIPAL'); read_until('Escolha:')
    send('99'); read_until('Opcao invalida')
    out = b''; send(' 1 '); read_until('ESTADO DA VPS'); read_until('Enter para voltar')
    assert 'badvpn-udpgw' in out.decode(errors='ignore'), 'Estado sem BadVPN'
    send(''); read_until('MENU PRINCIPAL')
    out = b''; send('3'); read_until('PROTOCOLOS'); read_until('BadVPN UDPGW')
    send('0'); read_until('MENU PRINCIPAL')
    out = b''; send('9'); read_until('DIAGNOSTICO'); read_until('Enter para voltar')
    send(''); read_until('MENU PRINCIPAL')
    out = b''; send('11'); read_until('ATUALIZAR COMPONENTES'); read_until('Gerenciador')
    txt = out.decode(errors='ignore')
    assert '2.7.0' not in txt, 'menu 11 ofereceu downgrade 2.7.0\n' + txt[-3000:]
    assert 'em dia' in txt, 'menu 11 sem em dia'
    send('10'); read_until('Confirmar atualizacao')
    out = b''; send('s'); read_until('PULADO script: em dia'); read_until('Enter para voltar')
    assert 'FALHA' not in out.decode(errors='ignore'), out.decode(errors='ignore')[-3000:]
    send(''); read_until('ATUALIZAR COMPONENTES')
    send('0'); read_until('MENU PRINCIPAL')
    send('0'); read_until('Ate logo')
    proc.wait(timeout=10)
    assert proc.returncode == 0, proc.returncode
    print('teste-menu-entrada: OK (99 invalido, 1 Estado/BadVPN, 3 Protocolos/BadVPN, 0 voltar, 9 Diagnostico, 11 sem downgrade/em dia, 0 sair)')
finally:
    if proc.poll() is None:
        proc.kill()
