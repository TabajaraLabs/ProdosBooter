#!/usr/bin/env python3
"""pb_host_v1.py - testes do PRODBOOT.SYSTEM (v2+) no Apple IIe pela Super Serial (slot 1).

Reaproveita o protocolo do AppleTree (Apple II/appletree/tools/atpg_host.py: loader v2 em $0300,
upload com ACK por bloco de 256 bytes, 'J' para rodar, $1C volta ao loader).  Diferencas:
  snap  : o PRODBOOT e de 40 colunas -> mostra so a pagina principal ($0400-$07FF)
  keys  : aceita {TIME}: espera as marcas $11+letra que o PRODBOOT manda nas fases da gravacao
          (A = inicio, Z = zeros gravados, C = conteudo pronto, F = fim) e mostra os tempos.
Chamado pela ponte serial v7 (#atpg ...) atraves do tools/atpg_host.py deste projeto.
"""
import os, sys, time, importlib.util

_AT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'appletree', 'tools', 'atpg_host.py')
_spec = importlib.util.spec_from_file_location('atpg_host_appletree', _AT)
AT = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(AT)

boot, upload, run, monitor, opn = AT.boot, AT.upload, AT.run, AT.monitor, AT.opn
KEYS = AT.KEYS

def _ch(b):
    if b >= 0xA0: return chr(b & 0x7F)
    if b >= 0x80: return chr((b & 0x7F) + 0x40)          # controle normal
    if b < 0x20: return chr(b + 0x40).lower()            # inverso (letras)
    if b < 0x40: return chr(b) if b != 0x20 else '#'     # inverso (simbolos)
    return chr(b & 0x3F | 0x40).lower() if b < 0x60 else chr(b - 0x40).lower()   # piscante

def snap(s):
    s.timeout = 0.3
    while s.read(4096): pass
    s.timeout = 5; s.write(b'\x1e'); s.flush()
    d = s.read(2049); s.timeout = 2
    if len(d) != 2049 or d[0] != ord('S'):
        print('snap falhou (%d bytes)' % len(d)); return
    main = d[1:1025]
    print('+' + '-' * 80 + '+')                           # (a ponte grava a tela ao ver esta linha)
    for r in range(24):
        base = (r & 7) * 128 + (r >> 3) * 40
        print('|' + ''.join(_ch(main[base + c]) for c in range(40)) + ' ' * 40 + '|')
    print('+' + '-' * 80 + '+   (40 colunas; minusculas / # = video inverso)')

def timing(s, limite=600):
    """espera as marcas $11 + letra ate a 'F' (ou o limite) e mostra os tempos"""
    t0 = time.time(); marks = []; prev = None; s.timeout = 0.5
    while time.time() - t0 < limite:
        c = s.read(1)
        if not c: continue
        if prev == 0x11:
            marks.append((chr(c[0]), time.time()))
            print('  marca %s em %.2f s' % (chr(c[0]), time.time() - t0)); sys.stdout.flush()
            if c[0] == ord('F'): break
        prev = c[0]
    s.timeout = 2
    nomes = {'A': 'inicio', 'Z': 'zeros gravados', 'C': 'conteudo pronto', 'F': 'fim (arquivo fechado)'}
    for (a, ta), (b, tb) in zip(marks, marks[1:]):
        print('  %-16s -> %-22s %7.2f s' % (nomes.get(a, a), nomes.get(b, b), tb - ta))
    if len(marks) >= 2:
        print('  TOTAL %s -> %s: %.2f s' % (marks[0][0], marks[-1][0], marks[-1][1] - marks[0][1]))
    else:
        print('  (marcas recebidas: %s)' % ''.join(m for m, _ in marks))

def keys(s, k):
    i = 0
    while i < len(k):
        if k[i] == '{':
            j = k.index('}', i); t = k[i+1:j]; i = j + 1
            if t == 'SNAP': snap(s); continue
            if t == 'WAIT': time.sleep(1); continue
            if t == 'TIME': timing(s); continue
            if t in KEYS: s.write(bytes([KEYS[t]]))
            elif t[0] == '^': s.write(bytes([ord(t[1].upper()) & 0x1F]))
        else:
            s.write(k[i].encode()); i += 1
        s.flush()
        time.sleep(0.6)       # o PRODBOOT so le a serial quando espera tecla; a SSC guarda 1 byte

if __name__ == '__main__':
    s = opn(sys.argv[1]); cmd = sys.argv[2]
    {'boot': lambda: boot(s), 'upload': lambda: upload(s, sys.argv[3]), 'run': lambda: run(s),
     'monitor': lambda: monitor(s), 'snap': lambda: snap(s), 'keys': lambda: keys(s, sys.argv[3])}[cmd]()
