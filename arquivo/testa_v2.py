#!/usr/bin/env python3
"""Simulador de teste do INSTBOOT.SYSTEM: CPU 6502 (py65) + MLI ProDOS e
rotinas do Monitor emuladas em Python, com volumes falsos."""
import sys
from py65.devices.mpu6502 import MPU

BIN = sys.argv[1] if len(sys.argv) > 1 else 'INSTBOOT_v2.SYSTEM'

class Vol:
    def __init__(s, name, unit, boot=None, files=None, wp=False, free=280):
        s.name, s.unit, s.wp, s.free = name, unit, wp, free
        s.block0 = bytearray(boot if boot else bytes(512))
        s.files = files or {}

def mkfile(data, acc=0xC3, typ=0xFF, aux=0x2000):
    return dict(data=bytearray(data), acc=acc, type=typ, aux=aux,
                md=0x1234, mt=0x0A0B, cd=0x1111, ct=0x0102)

BOOTBLK = bytes([1]) + bytes(range(1, 256)) + bytes(256)

class Sim:
    def __init__(s, vols, keys, bootunit):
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

    def w16(s, a): return s.m[a] | (s.m[a + 1] << 8)
    def pstr(s, a): return bytes(s.m[a + 1:a + 1 + s.m[a]]).decode()
    def vol_by_unit(s, u): return next((v for v in s.vols if v.unit == u), None)
    def lookup(s, path):
        p = path.strip('/').split('/')
        v = next((v for v in s.vols if v.name == p[0]), None)
        if not v: return None, None, 0x45
        return v, p[1], 0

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
        if cmd == 0x65:
            s.quit = True; return 0
        raise Exception('MLI %02X' % cmd)

    def run(s, maxsteps=3_000_000):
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
            assert 0x2000 <= pc < 0x3000, hex(pc)
            s.cpu.step()
        else:
            raise Exception('loop')
        return s.text()

    def text(s): return ''.join(s.out).replace('\r', '\n')


def cenario(nome, vols, keys, boot=0x60):
    print('=' * 60, '\n', nome, '\n' + '=' * 60)
    sim = Sim(vols, keys, boot)
    print(sim.run())
    return sim

PRODOS = bytes((i * 7) & 255 for i in range(17128))
BASIC = bytes((i * 3) & 255 for i in range(10240))
ESC = '\x1b'

# 1) caso normal: opcao 1 no drive 2, depois opcao 2 no drive 2
src = Vol('BOOTDISK', 0x60, BOOTBLK, {'PRODOS': mkfile(PRODOS, 0x01),
                                     'BASIC.SYSTEM': mkfile(BASIC, 0xE3)})
dst = Vol('JOGOS', 0xE0)
other = Vol('HD1', 0x70, BOOTBLK)
sim = cenario('1: normal', [src, dst, other], ['1', '2', 's', '2', '2', ESC])
assert dst.block0 == bytearray(BOOTBLK)
assert dst.files['PRODOS']['data'] == PRODOS and dst.files['PRODOS']['acc'] == 0x01
assert dst.files['BASIC.SYSTEM']['data'] == BASIC and dst.files['BASIC.SYSTEM']['acc'] == 0xE3
assert dst.files['PRODOS']['md'] == 0x1234 and dst.files['PRODOS']['cd'] == 0x1111
assert 'AINDA NAO TEM' not in sim.text()
print('>> OK cenario 1')

# 2) repetir: boot igual; arquivos existem -> substituir (PRODOS travado)
sim = cenario('2: repetir', [src, dst, other], ['1', '2', '2', '2', 's', 's', ESC])
assert dst.files['PRODOS']['data'] == PRODOS
print('>> OK cenario 2')

# 3) origem, tecla invalida, R, ESC volta ao menu, tecla invalida, ESC sai
sim = cenario('3: navegacao', [src, dst], ['1', '1', '9', 'r', ESC, 'x', ESC])
assert dst.files['PRODOS']['data'] == PRODOS
print('>> OK cenario 3')

# 4) protegido contra gravacao nas duas opcoes
wp = Vol('PROTEGIDO', 0x50, None, wp=True)
sim = cenario('4: write-protect', [src, wp], ['1', '2', 's', '2', '2', ESC])
assert not wp.files and wp.block0 == bytearray(512)
print('>> OK cenario 4')

# 5) boot diferente (recusa) + disco cheio na copia
d5 = Vol('OUTRO', 0x50, bytes([1, 99]) + bytes(510), free=4)
sim = cenario('5: boot diferente + cheio', [src, d5], ['1', '2', 'n', '2', '2', ESC])
assert d5.block0[1] == 99 and not d5.files
print('>> OK cenario 5')

# 6) origem sem BASIC.SYSTEM; 1 drive so, troca de disco
src6 = Vol('BOOTDISK', 0x60, BOOTBLK, {'PRODOS': mkfile(PRODOS, 0x01)})
vols = [src6]
sim = Sim(vols, ['1'], 0x60)
try: sim.run()
except Exception as e: assert 'sem teclas' in str(e)
vols[0] = Vol('NOVO', 0x60)
sim.keys = ['r', '1', 's', '2', '1', ESC]
print('=' * 60, '\n 6: 1 drive com troca\n' + '=' * 60)
print(sim.run())
assert vols[0].block0 == bytearray(BOOTBLK) and vols[0].files['PRODOS']['data'] == PRODOS
print('>> OK cenario 6')

# 7) copiar arquivos num disco sem bootblock -> aviso
d7 = Vol('SEMBOOT', 0x50)
sim = cenario('7: copia sem bootblock', [src, d7], ['2', '2', ESC])
assert 'AINDA NAO TEM BOOTBLOCK' in sim.text() and len(d7.files) == 2
print('>> OK cenario 7')

# 8) origem sem nenhum arquivo de sistema
src8 = Vol('BOOTDISK', 0x60, BOOTBLK)
sim = cenario('8: origem sem arquivos', [src8, Vol('A', 0x50)], ['2', ESC])
assert 'NENHUM ARQUIVO' in sim.text()
print('>> OK cenario 8')

# 9) bloco 0 da origem invalido
sim = cenario('9: origem sem boot', [Vol('X', 0x60, None)], ['x'])
print('>> OK cenario 9')
print('\nTODOS OS CENARIOS PASSARAM')
