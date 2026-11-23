#!/usr/bin/env python3
"""Simulador de teste do INSTBOOT.SYSTEM v3: CPU 6502 (py65) + MLI ProDOS e
rotinas do Monitor emuladas em Python, com volumes falsos."""
import sys
from py65.devices.mpu6502 import MPU

BIN = sys.argv[1] if len(sys.argv) > 1 else 'INSTBOOT_v3.SYSTEM'

class Vol:
    def __init__(s, name, unit, boot=None, files=None, wp=False, free=280, dirs=None):
        s.name, s.unit, s.wp, s.free = name, unit, wp, free
        s.block0 = bytearray(boot if boot else bytes(512))
        s.files = files or {}
        s.dirs = set(dirs or [])

def mkfile(data, acc=0xC3, typ=0xFF, aux=0x2000):
    return dict(data=bytearray(data), acc=acc, type=typ, aux=aux,
                md=0x1234, mt=0x0A0B, cd=0x1111, ct=0x0102)

INTERNO = open('bootblock.bin', 'rb').read()
BOOTBLK = bytes([1]) + bytes(range(1, 256)) + b'..PRODOS' + bytes(248)   # outro boot valido
ACBLK = bytes([1, 0x38, 0xB0]) + bytes(509)                               # tipo AppleCommander

class Sim:
    def __init__(s, vols, keys, bootunit, prefix=''):
        s.cpu = MPU()
        s.m = s.cpu.memory
        code = open(BIN, 'rb').read()
        for i, b in enumerate(code): s.m[0x2000 + i] = b
        s.m[0xBF30] = bootunit
        s.vols = vols
        s.keys = list(keys)
        s.out = []
        s.refs = {}
        s.cpu.pc = 0x2000
        s.quit = False
        s.prefix = prefix

    def w16(s, a): return s.m[a] | (s.m[a + 1] << 8)
    def pstr(s, a): return bytes(s.m[a + 1:a + 1 + s.m[a]]).decode()
    def vol_by_unit(s, u): return next((v for v in s.vols if v.unit == u), None)
    def lookup(s, path):
        p = path.strip('/').split('/')
        v = next((v for v in s.vols if v.name == p[0].upper()), None)
        if not v: return None, None, 0x45
        rel = '/'.join(p[1:]).upper()
        if len(p) > 2 and not any(k.startswith('/'.join(p[1:-1]).upper() + '/') for k in v.files) \
                and '/'.join(p[1:-1]).upper() not in v.dirs:
            return None, None, 0x44
        if len(path) > 64: return None, None, 0x40
        return v, rel, 0

    def rts(s):
        lo = s.cpu.stPop(); hi = s.cpu.stPop()
        s.cpu.pc = ((hi << 8) | lo) + 1

    def setc(s, err):
        if err:
            s.cpu.p |= 1; s.cpu.a = err
        else:
            s.cpu.p &= ~1; s.cpu.a = 0

    def mli(s):
        lo = s.cpu.stPop(); hi = s.cpu.stPop()
        ret = (hi << 8) | lo
        cmd = s.m[ret + 1]; pl = s.w16(ret + 2)
        s.cpu.pc = ret + 4
        err = s.do_mli(cmd, pl)
        s.calls.append((cmd, err))
        s.setc(err)

    def do_mli(s, cmd, pl):
        m = s.m
        if cmd == 0xC5:                      # ON_LINE
            unit, buf = m[pl + 1], s.w16(pl + 2)
            vs = [s.vol_by_unit(unit)] if unit else s.vols
            if unit and not vs[0]: return 0x28
            for i in range(256): m[buf + i] = 0
            for k, v in enumerate(vs):
                m[buf + 16 * k] = v.unit | len(v.name)
                for j, c in enumerate(v.name.encode()): m[buf + 16 * k + 1 + j] = c
            return 0
        if cmd in (0x80, 0x81):              # READ/WRITE_BLOCK
            v = s.vol_by_unit(m[pl + 1]); buf = s.w16(pl + 2); blk = s.w16(pl + 4)
            assert blk == 0
            if not v: return 0x28
            if cmd == 0x80:
                for i in range(512): m[buf + i] = v.block0[i]
            else:
                if v.wp: return 0x2B
                v.block0 = bytearray(m[buf:buf + 512])
            return 0
        if cmd == 0xC4:                      # GET_FILE_INFO
            v, n, e = s.lookup(s.pstr(s.w16(pl + 1)))
            if e: return e
            f = v.files.get(n)
            if not f: return 0x46
            m[pl + 3] = f['acc']; m[pl + 4] = f['type']
            m[pl + 5] = f['aux'] & 255; m[pl + 6] = f['aux'] >> 8
            m[pl + 7] = 1
            for o, k in ((10, 'md'), (12, 'mt'), (14, 'cd'), (16, 'ct')):
                m[pl + o] = f[k] & 255; m[pl + o + 1] = f[k] >> 8
            return 0
        if cmd == 0xC3:                      # SET_FILE_INFO
            v, n, e = s.lookup(s.pstr(s.w16(pl + 1)))
            if e: return e
            f = v.files.get(n)
            if not f: return 0x46
            if v.wp: return 0x2B
            f['acc'] = m[pl + 3]; f['type'] = m[pl + 4]; f['aux'] = s.w16(pl + 5)
            f['md'] = s.w16(pl + 10); f['mt'] = s.w16(pl + 12)
            return 0
        if cmd == 0xC1:                      # DESTROY
            v, n, e = s.lookup(s.pstr(s.w16(pl + 1)))
            if e: return e
            f = v.files.get(n)
            if not f: return 0x46
            if not f['acc'] & 0x80: return 0x4E
            if v.wp: return 0x2B
            del v.files[n]; return 0
        if cmd == 0xC0:                      # CREATE
            v, n, e = s.lookup(s.pstr(s.w16(pl + 1)))
            if e: return e
            if n in v.files: return 0x47
            if v.wp: return 0x2B
            f = mkfile(b'', m[pl + 3], m[pl + 4], s.w16(pl + 5))
            f['cd'] = s.w16(pl + 8); f['ct'] = s.w16(pl + 10)
            v.files[n] = f; return 0
        if cmd == 0xC8:                      # OPEN
            v, n, e = s.lookup(s.pstr(s.w16(pl + 1)))
            if e: return e
            if n not in v.files: return 0x46
            assert s.w16(pl + 3) & 0xFF == 0
            r = len(s.refs) + 1
            while r in s.refs: r += 1
            s.refs[r] = (v, n); m[pl + 5] = r; return 0
        if cmd == 0xD1:                      # GET_EOF
            v, n = s.refs[m[pl + 1]]; L = len(v.files[n]['data'])
            m[pl + 2] = L & 255; m[pl + 3] = (L >> 8) & 255; m[pl + 4] = L >> 16
            return 0
        if cmd == 0xCA:                      # READ
            v, n = s.refs[m[pl + 1]]; d = v.files[n]['data']
            buf, req = s.w16(pl + 2), s.w16(pl + 4)
            k = min(req, len(d))
            assert req > 0
            for i in range(k): m[buf + i] = d[i]
            m[pl + 6] = k & 255; m[pl + 7] = k >> 8
            return 0
        if cmd == 0xCB:                      # WRITE
            v, n = s.refs[m[pl + 1]]
            buf, req = s.w16(pl + 2), s.w16(pl + 4)
            if req > v.free * 512:
                v.files[n]['data'] += bytes(m[buf:buf + v.free * 512]); return 0x48
            v.files[n]['data'] += bytes(m[buf:buf + req])
            m[pl + 6] = req & 255; m[pl + 7] = req >> 8
            return 0
        if cmd == 0xCC:                      # CLOSE
            del s.refs[m[pl + 1]]; return 0
        if cmd == 0xC7:                      # GET_PREFIX
            buf = s.w16(pl + 1); p = s.prefix.encode()
            m[buf] = len(p)
            for i, c in enumerate(p): m[buf + 1 + i] = c
            return 0
        if cmd == 0x65:
            s.quit = True; return 0
        raise Exception('MLI %02X' % cmd)

    def run(s, maxsteps=6_000_000):
        s.calls = []
        traps = {0xFDED, 0xFD0C, 0xFC58, 0xFD8E, 0xFDDA, 0xFF3A,
                 0xFE93, 0xFE89, 0xFB2F, 0xFE84}
        for _ in range(maxsteps):
            pc = s.cpu.pc
            if pc == 0xBF00:
                s.mli()
                if s.quit: break
                continue
            if pc in traps:
                if pc == 0xFDED: s.out.append(chr(s.cpu.a & 0x7F))
                elif pc == 0xFD8E: s.out.append('\r')
                elif pc == 0xFDDA: s.out.append('%02X' % s.cpu.a)
                elif pc == 0xFF3A: s.out.append('<BEEP>')
                elif pc == 0xFD0C:
                    if not s.keys: raise Exception('sem teclas; saida:\n' + s.text())
                    s.cpu.a = ord(s.keys.pop(0)) | 0x80
                s.rts(); continue
            if s.m[pc] == 0x00:
                raise Exception('BRK em %04X\n' % pc + s.text())
            assert 0x2000 <= pc < 0x3800, hex(pc)
            s.cpu.step()
        else:
            raise Exception('loop')
        return s.text()

    def text(s): return ''.join(s.out).replace('\r', '\n')


def cenario(nome, vols, keys, boot=0x60, prefix=''):
    print('=' * 60, '\n', nome, '\n' + '=' * 60)
    sim = Sim(vols, keys, boot, prefix)
    print(sim.run())
    return sim

PRODOS = bytes((i * 7) & 255 for i in range(17128))
BASIC = bytes((i * 3) & 255 for i in range(10240))
ESC = '\x1b'

# A) programa num subdiretorio de um volume de 32 MB que NAO da boot;
#    PRODOS/BASIC.SYSTEM so na raiz; sem arquivo BOOTBLOCK -> interno
hd = Vol('HD32', 0x70, None, {'PRODOS': mkfile(PRODOS, 0x01),
                              'BASIC.SYSTEM': mkfile(BASIC, 0xE3),
                              'UTIL/INSTBOOT.SYSTEM': mkfile(b'x')}, free=65535)
fl = Vol('DADOS', 0x60)
sim = cenario('A: 32MB subdir, boot interno', [fl, hd],
              ['1', '1', 's',            # bootblock no disquete
               '2', '1',                 # arquivos no disquete
               '1', '2', 's',            # bootblock no proprio HD32
               '2', '2',                 # arquivos no proprio HD32 -> mesmo arquivo
               ESC], boot=0x70, prefix='/HD32/UTIL/')
t = sim.text()
assert fl.block0 == bytearray(INTERNO) and hd.block0 == bytearray(INTERNO)
assert fl.files['PRODOS']['data'] == PRODOS and fl.files['BASIC.SYSTEM']['data'] == BASIC
assert t.count('PROPRIO ARQUIVO') == 2 and 'INTERNO' in t
print('>> OK cenario A')

# B) arquivo BOOTBLOCK valido na pasta do programa tem prioridade;
#    PRODOS tambem na pasta (preferido ao da raiz)
P2 = bytes(5000)
hd = Vol('HD32', 0x70, None, {'PRODOS': mkfile(PRODOS, 0x01),
                              'UTIL/PRODOS': mkfile(P2, 0x01),
                              'UTIL/BOOTBLOCK': mkfile(BOOTBLK, typ=6, aux=0x800)})
fl = Vol('DADOS', 0x60)
sim = cenario('B: arquivo BOOTBLOCK', [fl, hd], ['1', '1', 's', '2', '1', '2', '2', 's', ESC],
              boot=0x70, prefix='/HD32/UTIL/')
assert fl.block0 == bytearray(BOOTBLK) and fl.files['PRODOS']['data'] == P2
assert hd.files['PRODOS']['data'] == P2          # subdir -> raiz do proprio volume: copia
print('>> OK cenario B')

# C) arquivo BOOTBLOCK invalido (bloco do AppleCommander) -> ignorado
hd = Vol('HD32', 0x70, None, {'UTIL/BOOTBLOCK': mkfile(ACBLK, typ=6)})
fl = Vol('DADOS', 0x60)
sim = cenario('C: BOOTBLOCK invalido', [fl, hd], ['1', '1', 's', ESC], boot=0x70, prefix='/HD32/UTIL/')
assert 'INVALIDO, IGNORADO' in sim.text() and fl.block0 == bytearray(INTERNO)
print('>> OK cenario C')

# D) destino com bloco 0 do AppleCommander; boot igual; boot diferente recusado
d1 = Vol('ACDISK', 0x60, ACBLK)
d2 = Vol('JAOK', 0xE0, INTERNO)
d3 = Vol('OUTRO', 0x50, BOOTBLK)
src = Vol('BOOT', 0x70, INTERNO, {'PRODOS': mkfile(PRODOS, 0x01)})
sim = cenario('D: tipos de bloco 0 no destino', [src, d1, d2, d3],
              ['1', '2', 's', '1', '3', '1', '4', 'n', ESC], boot=0x70, prefix='/BOOT/')
t = sim.text()
assert d1.block0 == bytearray(INTERNO) and 'NAO E BOOT PRODOS' in t
assert 'JA E IGUAL' in t and d3.block0 == bytearray(BOOTBLK)
assert 'FALTA O ARQUIVO PRODOS' in t
print('>> OK cenario D')

# E) captura: invalido recusado; valido salvo como BOOTBLOCK e passa a ser usado
hd = Vol('HD32', 0x70, None, {'UTIL/X': mkfile(b'1')})
other = Vol('OUTRO', 0x50, BOOTBLK)
ac = Vol('ACDISK', 0x60, ACBLK)
dst = Vol('NOVO', 0xE0)
sim = cenario('E: capturar', [hd, other, ac, dst],
              ['3', '3',                 # captura do ACDISK -> erro
               '3', '2', 's',            # captura do OUTRO
               '1', '4', 's',            # instala no NOVO
               '3', '2', 's', 'n',       # captura de novo -> ja existe, nao substitui
               ESC], boot=0x70, prefix='/HD32/UTIL/')
t = sim.text()
assert hd.files['UTIL/BOOTBLOCK']['data'] == BOOTBLK and hd.files['UTIL/BOOTBLOCK']['type'] == 6
assert dst.block0 == bytearray(BOOTBLK) and 'CAPTURADO' in t
print('>> OK cenario E')

# F) sem prefixo: usa a raiz do volume de DEVNUM
src = Vol('DISQ', 0x60, None, {'PRODOS': mkfile(PRODOS, 0x01), 'BASIC.SYSTEM': mkfile(BASIC)})
dst = Vol('DEST', 0xE0)
sim = cenario('F: sem prefixo', [src, dst], ['1', '2', 's', '2', '2', ESC], boot=0x60, prefix='')
assert dst.block0 == bytearray(INTERNO) and len(dst.files) == 2
assert 'PASTA DO PROGRAMA: /DISQ/' in sim.text()
print('>> OK cenario F')

# G) protegido e disco cheio
src = Vol('DISQ', 0x60, None, {'PRODOS': mkfile(PRODOS, 0x01), 'BASIC.SYSTEM': mkfile(BASIC)})
wp = Vol('WP', 0x50, None, wp=True)
cheio = Vol('CHEIO', 0xE0, free=4)
sim = cenario('G: protegido / cheio', [src, wp, cheio], ['1', '2', 's', '2', '2', '2', '3', ESC], boot=0x60, prefix='/DISQ/')
t = sim.text()
assert t.count('PROTEGIDO CONTRA') == 3 and t.count('DISCO CHEIO') == 2 and not cheio.files
print('>> OK cenario G')

# H) um drive so, troca de disco
src = Vol('DISQ', 0x60, None, {'PRODOS': mkfile(PRODOS, 0x01)})
vols = [src]
sim = Sim(vols, ['1'], 0x60, '/DISQ/')
try: sim.run()
except Exception as e: assert 'sem teclas' in str(e)
vols[0] = Vol('NOVO', 0x60)
sim.keys = ['r', '1', 's', '2', '1', ESC]
print('=' * 60, '\n H: 1 drive com troca\n' + '=' * 60)
print(sim.run())
assert vols[0].block0 == bytearray(INTERNO) and vols[0].files['PRODOS']['data'] == PRODOS
print('>> OK cenario H')

# I) navegacao: teclas invalidas, R, ESC; opcao 2 sem arquivos
src = Vol('DISQ', 0x60, None)
sim = cenario('I: navegacao', [src, Vol('A', 0x50)], ['9', '2', '1', 'z', 'r', ESC, ESC], boot=0x60, prefix='/DISQ/')
assert 'NENHUM ARQUIVO' in sim.text()
print('>> OK cenario I')
print('\nTODOS OS CENARIOS PASSARAM')
