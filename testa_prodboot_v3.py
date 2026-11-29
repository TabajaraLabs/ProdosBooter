#!/usr/bin/env python3
"""Simulador de teste do PRODBOOT.SYSTEM v3 (Apple II): testa_prodboot_v3.py
CPU 6502 (py65) + MLI do ProDOS e rotinas do Monitor emulados em Python.
Os volumes sao imagens ProDOS de verdade (prodosvol.py): as chamadas de
arquivo e as de bloco veem o mesmo disco, e tudo o que o programa grava
(volumes e arquivos de imagem) e conferido pelo AppleCommander."""
import sys, os, re, subprocess, struct
from py65.devices.mpu6502 import MPU
from prodosvol import ProVol, ProErr, formata, r16

AQUI = os.path.dirname(os.path.abspath(__file__))
BIN = sys.argv[1] if len(sys.argv) > 1 else os.path.join(AQUI, 'PRODBOOT_v3.SYSTEM')
INTERNO = open(os.path.join(AQUI, 'bootblock.bin'), 'rb').read()[:512]
AC = ['java', '-jar', os.environ.get('AC_JAR', '/home/claude/ac.jar')]
TMP = '/tmp/prodboot_v3'
os.makedirs(TMP, exist_ok=True)

# arquivos reais (PRODOS 2.4.3, BASIC.SYSTEM, QUIT.SYSTEM = Bitsy Bye)
_emb = [p for p in (os.path.join(AQUI, 'PC', 'embed_v4.h'), '/home/claude/v4work/PC/embed_v4.h')
        if os.path.exists(p)][0]
EMB = open(_emb).read()
def embarr(sym):
    t = EMB.split('static const unsigned char %s[' % sym)[1].split('};')[0].split('= {')[1]
    return bytes(int(x, 16) for x in t.replace('\n', '').split(',') if x.strip())
RPRO, RBAS, RQUI = embarr('EMB_PRODOS'), embarr('EMB_BASIC'), embarr('EMB_QUIT')

ESC, RET, UP, DN = '\x1b', '\r', '\x0b', '\n'


class Sim:
    def __init__(s, vols, keys, bootunit, prefix):
        s.cpu = MPU(); s.m = s.cpu.memory
        code = open(BIN, 'rb').read()
        for i, b in enumerate(code): s.m[0x2000 + i] = b
        s.m[0xBF30] = bootunit
        s.vols, s.keys, s.out, s.refs = vols, list(keys), [], {}
        s.cpu.pc = 0x2000; s.quit = False; s.prefix = prefix
        for i, b in enumerate([0x7D, 0x35, 0x2F, 0x0E]): s.m[0xBF90 + i] = b
        s.calls = []

    def w16(s, a): return s.m[a] | (s.m[a + 1] << 8)
    def pstr(s, a): return bytes(s.m[a + 1:a + 1 + (s.m[a] & 0x7F)]).decode('latin1')
    def byunit(s, u): return next((v for v in s.vols if v.unit == u), None)
    def path(s, a):
        p = s.pstr(a).upper()
        if not p.startswith('/'): p = s.prefix + p
        if len(p) > 64: raise ProErr(0x40)
        nm = [x for x in p.split('/') if x]
        if not nm: raise ProErr(0x40)
        v = next((v for v in s.vols if v.name == nm[0]), None)
        if not v: raise ProErr(0x45)
        return v, '/' + '/'.join(nm)

    def rts(s):
        lo = s.cpu.stPop(); hi = s.cpu.stPop(); s.cpu.pc = ((hi << 8) | lo) + 1

    def mli(s):
        lo = s.cpu.stPop(); hi = s.cpu.stPop(); ret = (hi << 8) | lo
        cmd = s.m[ret + 1]; pl = s.w16(ret + 2); s.cpu.pc = ret + 4
        try: err = s.do_mli(cmd, pl)
        except ProErr as e: err = e.code
        s.calls.append((cmd, err))
        if err: s.cpu.p |= 1; s.cpu.a = err
        else: s.cpu.p &= ~1; s.cpu.a = 0
        s.cpu.p = (s.cpu.p & ~2) | (0 if err else 2)

    def do_mli(s, cmd, pl):
        m = s.m
        if cmd == 0xC5:                                   # ON_LINE
            unit, buf = m[pl + 1], s.w16(pl + 2)
            vs = [s.byunit(unit)] if unit else s.vols
            if unit and not vs[0]: return 0x28
            for i in range(256 if not unit else 16): m[buf + i] = 0
            for k, v in enumerate(vs):
                m[buf + 16 * k] = v.unit | len(v.name)
                for j, c in enumerate(v.name.encode()): m[buf + 16 * k + 1 + j] = c
            return 0
        if cmd in (0x80, 0x81):                           # READ/WRITE_BLOCK
            v = s.byunit(m[pl + 1]); buf = s.w16(pl + 2); blk = s.w16(pl + 4)
            if not v: return 0x28
            if blk >= v.total: return 0x2D
            if cmd == 0x80:
                b = v.blk(blk)
                for i in range(512): m[buf + i] = b[i]
            else:
                if v.wp: return 0x2B
                # bloco 0, ou diretorio (troca de quem boota) sem arquivo aberto no volume
                assert blk == 0 or not any(r[0] is v for r in s.refs.values()), 'WRITE_BLOCK %d com arquivo aberto' % blk
                if not getattr(v, 'sem_bloco0', False) or blk != 0:   # /RAM do ProDOS: ignora o bloco 0
                    v.setblk(blk, bytearray(m[buf:buf + 512]))
            return 0
        if cmd == 0xC4:                                   # GET_FILE_INFO
            v, p = s.path(s.w16(pl + 1))
            if p == '/' + v.name:
                m[pl + 3] = 0xC3; m[pl + 4] = 0x0F
                m[pl + 5] = v.total & 255; m[pl + 6] = v.total >> 8; m[pl + 7] = 0x0F
                u = v.total - v.nfree(); m[pl + 8] = u & 255; m[pl + 9] = u >> 8
                return 0
            _, _, e = v.entry(p)
            m[pl + 3] = e[0x1E]; m[pl + 4] = e[0x10]; m[pl + 5] = e[0x1F]; m[pl + 6] = e[0x20]
            m[pl + 7] = e[0] >> 4; m[pl + 8] = e[0x13]; m[pl + 9] = e[0x14]
            for o, eo in ((10, 0x21), (12, 0x23), (14, 0x18), (16, 0x1A)):
                m[pl + o] = e[eo]; m[pl + o + 1] = e[eo + 1]
            return 0
        if cmd == 0xC3:                                   # SET_FILE_INFO
            v, p = s.path(s.w16(pl + 1))
            if v.wp: return 0x2B
            b, o, e = v.entry(p)
            e[0x1E] = m[pl + 3]; e[0x10] = m[pl + 4]; e[0x1F] = m[pl + 5]; e[0x20] = m[pl + 6]
            for o2, eo in ((10, 0x21), (12, 0x23)):
                e[eo] = m[pl + o2]; e[eo + 1] = m[pl + o2 + 1]
            v.setent(b, o, e); return 0
        if cmd == 0xC1:                                   # DESTROY
            v, p = s.path(s.w16(pl + 1))
            if any(r[0] is v and r[1] == p for r in s.refs.values()): return 0x50
            v.destroy(p); return 0
        if cmd == 0xC0:                                   # CREATE
            v, p = s.path(s.w16(pl + 1))
            st = m[pl + 7]
            v.create(p, m[pl + 4], s.w16(pl + 5), m[pl + 3], 0xD if st == 0x0D else 1,
                     s.w16(pl + 8), s.w16(pl + 10))
            return 0
        if cmd == 0xC8:                                   # OPEN
            v, p = s.path(s.w16(pl + 1))
            assert s.w16(pl + 3) & 0xFF == 0
            if p == '/' + v.name:
                data, isdir = v.read_data(bytes([0xD0]) + bytes(0x10) + bytes([2, 0]) + bytes(20)), True
            else:
                _, _, e = v.entry(p)
                data, isdir = v.read_data(e), e[0] >> 4 == 0xD
            r = 1
            while r in s.refs: r += 1
            cap = 0 if isdir or p == '/' + v.name else v.nfree() + r16(e, 0x13)
            s.refs[r] = [v, p, bytearray(data), 0, False, isdir, cap]
            m[pl + 5] = r; return 0
        if cmd == 0xD1:                                   # GET_EOF
            L = len(s.refs[m[pl + 1]][2])
            m[pl + 2] = L & 255; m[pl + 3] = (L >> 8) & 255; m[pl + 4] = L >> 16
            return 0
        if cmd == 0xCA:                                   # READ
            ref = s.refs[m[pl + 1]]; d, mk = ref[2], ref[3]
            buf, req = s.w16(pl + 2), s.w16(pl + 4)
            k = max(0, min(req, len(d) - mk))
            for i in range(k): m[buf + i] = d[mk + i]
            ref[3] += k; m[pl + 6] = k & 255; m[pl + 7] = k >> 8
            return 0 if k or not req else 0x4C
        if cmd == 0xCB:                                   # WRITE
            ref = s.refs[m[pl + 1]]; v, p, d, mk = ref[:4]
            assert not ref[5]
            if v.wp: return 0x2B
            buf, req = s.w16(pl + 2), s.w16(pl + 4)
            novo = max(len(d), mk + req)
            nb = lambda n: (lambda k: 1 if k <= 1 else k + 1 + (0 if k <= 256 else (k + 255) // 256))((n + 511) // 512)
            if nb(novo) > ref[6]: return 0x48
            if mk > len(d): d.extend(bytes(mk - len(d)))
            d[mk:mk + req] = bytes(m[buf:buf + req])
            ref[3] = mk + req; ref[4] = True
            m[pl + 6] = req & 255; m[pl + 7] = req >> 8
            return 0
        if cmd == 0xCE:                                   # SET_MARK
            ref = s.refs[m[pl + 1]]
            mk = m[pl + 2] | m[pl + 3] << 8 | m[pl + 4] << 16
            if mk > len(ref[2]): return 0x4D
            ref[3] = mk; return 0
        if cmd == 0xCC:                                   # CLOSE
            r = m[pl + 1]
            if r == 0:
                for x in list(s.refs.values()): s.flush(x)
                s.refs.clear(); return 0
            if r not in s.refs: return 0x43
            s.flush(s.refs.pop(r)); return 0
        if cmd == 0xCD:                                   # FLUSH
            return 0
        if cmd == 0xC7:                                   # GET_PREFIX
            buf = s.w16(pl + 1); p = s.prefix.encode()
            m[buf] = len(p)
            for i, c in enumerate(p): m[buf + 1 + i] = c
            return 0
        if cmd == 0x65:
            s.quit = True; return 0
        raise Exception('MLI %02X' % cmd)

    def flush(s, ref):
        if ref[4]:
            ref[0].write(ref[1], bytes(ref[2])); ref[4] = False

    def run(s, maxsteps=400_000_000):
        traps = {0xFC22, 0xFC9C, 0xFC42, 0xFDED, 0xFD0C, 0xFC58, 0xFD8E, 0xFDDA, 0xFF3A, 0xFE93, 0xFE89, 0xFB2F, 0xFE84, 0xFD6F}
        cpu, m = s.cpu, s.m
        for _ in range(maxsteps):
            pc = cpu.pc
            if pc == 0xBF00:
                s.mli()
                if s.quit: break
                continue
            if pc in traps:
                if pc == 0xFDED: s.out.append(chr(cpu.a & 0x7F))
                elif pc == 0xFC22 and m[0x24] == 0 and m[0x25] == 0: s.out.append('\r[HOME]\r')   # VTAB no topo = tela nova
                elif pc == 0xFD8E: s.out.append('\r'); cpu.a = 0x8D        # como a ROM: A = CR
                elif pc == 0xFC58: s.out.append('\r[HOME]\r'); cpu.a = 0xA0; cpu.y = 0
                elif pc == 0xFDDA: s.out.append('%02X' % cpu.a)
                elif pc == 0xFF3A: s.out.append('<BEEP>')
                elif pc == 0xFD6F:
                    if not s.keys or not s.keys[0].startswith('>'):
                        raise Exception('GETLN sem linha; saida:\n' + s.tail())
                    t = s.keys.pop(0)[1:]
                    for i, c in enumerate(t): m[0x200 + i] = ord(c) | 0x80
                    m[0x200 + len(t)] = 0x8D; cpu.x = len(t)
                    s.out.append(t + '\r')
                elif pc == 0xFD0C:
                    if not s.keys: raise Exception('sem teclas; saida:\n' + s.tail())
                    k = s.keys.pop(0)
                    assert len(k) == 1, 'esperava tecla, veio %r\n%s' % (k, s.tail())
                    cpu.a = ord(k) | 0x80; cpu.y = 0x27          # o KEYIN da ROM usa Y
                s.rts(); continue
            if m[pc] == 0x00: raise Exception('BRK em %04X\n' % pc + s.tail())
            assert 0x2000 <= pc < 0x9000, hex(pc)
            cpu.step()
        else:
            raise Exception('loop\n' + s.tail())
        return s.text()

    def text(s): return ''.join(s.out).replace('\r', '\n')
    def tail(s, n=2500): return s.text()[-n:]


# ---------------------------------------------------------------------
def novo_vol(nome, unit, blocos=1600, boot=None, wp=False):
    d = formata(nome, blocos)
    if boot: d[0:512] = boot
    return ProVol(d, unit, wp)

def put(v, path, data, typ=0xFF, aux=0x2000, acc=0xC3):
    v.create(path, typ, aux, acc); v.write(path, data)

def mkdir(v, path): v.create(path, 0x0F, 0, 0xC3, 0xD)

def hd_padrao():
    """/HD: PRODOS, BASIC.SYSTEM, QUIT.SYSTEM na raiz; programa em /HD/UTIL"""
    hd = novo_vol('HD', 0x70, 4000, INTERNO)
    put(hd, '/HD/PRODOS', RPRO, 0xFF, 0)
    put(hd, '/HD/BASIC.SYSTEM', RBAS)
    put(hd, '/HD/QUIT.SYSTEM', RQUI)
    mkdir(hd, '/HD/UTIL')
    put(hd, '/HD/UTIL/PRODBOOT.SYSTEM', b'x' * 100)
    return hd

def ac(*a): return subprocess.run(AC + list(a), capture_output=True).stdout

def ac_info(p):
    t = ac('-i', p).decode('latin1')
    g = lambda k: re.search(k + r':\s*(.*)', t).group(1).strip()
    return g('Disk Name'), int(g('Total Blocks')), int(g('Free Blocks'))

def ac_files(p):
    nomes = []
    for l in ac('-ll', p).decode('latin1').splitlines()[1:]:
        mm = re.match(r'^[ *] (\S+) ', l)
        if mm: nomes.append(mm.group(1))
    return {n: ac('-g', p, n) for n in nomes}

def salva_vol(v, nome):
    p = os.path.join(TMP, nome + '.po'); open(p, 'wb').write(bytes(v.d)); return p

def extrai(v, path, ext):
    _, _, e = v.entry(path)
    p = os.path.join(TMP, path.strip('/').replace('/', '_').replace('.', '_') + '.' + ext.lower())
    open(p, 'wb').write(v.read_data(e)); return p, v.read_data(e)

def bloco0(d, ext):
    if ext == 'PO': return bytes(d[:512])
    if ext == 'DSK': return bytes(d[0:256] + d[14 * 256:15 * 256])
    if ext == '2MG': return bytes(d[64:576])

def blocos(n):
    k = (n + 511) // 512
    return 1 if k <= 1 else k + 1

N = [0]
def cenario(nome, vols, keys, boot, prefix, show=True):
    N[0] += 1
    print('=' * 64 + '\n %s\n' % nome + '=' * 64)
    sim = Sim(vols, keys, boot, prefix)
    t = sim.run()
    if show: print(t[-1800:])
    return sim, t

def checa_vol(v, nome):
    """o volume tem que continuar integro para o AppleCommander"""
    p = salva_vol(v, nome)
    vn, tot, livres = ac_info(p)
    assert vn == '/' + v.name + '/' and tot == v.total, (vn, tot)
    assert livres == v.nfree(), (livres, v.nfree())
    return p


# =====================================================================
#  Cenarios
# =====================================================================
if __name__ == '__main__':
    # navegacao ate /HD/IMG (pasta) ; HD e o 1o volume
    PASTA_IMG = [RET, DN, DN, RET, RET]         # HD -> desce 2 (UTIL, IMG) -> entra -> <GRAVAR AQUI>

    def hd_img():
        hd = hd_padrao(); mkdir(hd, '/HD/IMG'); return hd

    # ---- A: opcoes 4 e 5 em todos os tipos, conferido pelo AppleCommander
    tipos = [('1', 'PO', 280), ('2', 'DSK', 280), ('3', '2MG', 280), ('4', 'PO', 1600), ('5', '2MG', 1600)]
    for modo, lanc in [('4', None), ('5', '1'), ('5', '2')]:
        for tk, ext, tot in tipos:
            hd = hd_img()
            nome = 'IMG%s%s' % (tk, lanc or 'V')
            keys = [' ', modo] + PASTA_IMG + ['>' + nome.lower(), tk, '>']
            if lanc: keys.append(lanc)
            keys += ['s', ' ', ESC]
            sim = Sim([hd], keys, 0x70, '/HD/UTIL/')
            out = sim.run()
            arq = '/HD/IMG/' + nome + '.' + ext
            p, d = extrai(hd, arq, ext)
            _, _, e = hd.entry(arq)
            assert len(d) == tot * 512 + (64 if ext == '2MG' else 0), len(d)
            assert e[0x10] == (0xE0 if ext == '2MG' else 0x06)
            vol, total, livres = ac_info(p)
            esperado = {} if not lanc else ({'PRODOS': RPRO, 'BASIC.SYSTEM': RBAS} if lanc == '1'
                                            else {'PRODOS': RPRO, 'QUIT.SYSTEM': RQUI})
            assert vol == '/' + nome + '/' and total == tot, (vol, total)
            assert livres == tot - 7 - sum(blocos(len(x)) for x in esperado.values()), (livres, nome)
            assert ac_files(p) == esperado, (nome, list(ac_files(p)))
            assert bloco0(d, ext) == INTERNO
            if ext == '2MG':
                h = bytes(d[:64])
                assert h[:4] == b'2IMG' and struct.unpack('<I', h[20:24])[0] == tot
                assert struct.unpack('<I', h[28:32])[0] == tot * 512
            checa_vol(hd, 'hd_' + nome)
        print('>> opcao %s %-12s: .PO/.DSK/.2MG 140K e .PO/.2MG 800K OK' % (
            modo, {None: 'vazia', '1': 'BASIC.SYSTEM', '2': 'Bitsy Bye'}[lanc]))
    print(out[-900:])
    print('>> OK cenario A (criacao, todos os tipos)')

    from prodosvol import po2do, do2po, mk2mg
    OUTRO = bytes([1]) + bytes(range(1, 256)) + b'..PRODOS' + bytes(248)   # outro boot valido
    ACBLK = bytes([1, 0x38, 0xB0]) + bytes(509)                            # bloco 0 do AppleCommander
    IMGNAV = [RET, DN, DN, RET]                     # HD -> /IMG/

    def hd_testes():
        hd = hd_padrao(); mkdir(hd, '/HD/IMG')
        put(hd, '/HD/IMG/T1.PO', formata('T1', 280), 6, 0)
        put(hd, '/HD/IMG/T2.DSK', po2do(formata('T2', 280)), 6, 0)
        put(hd, '/HD/IMG/T3.2MG', mk2mg(formata('T3', 280)), 0xE0, 0x130)
        return hd

    def img_po(hd, path):
        """dados ProDOS (ordem de blocos) de uma imagem do volume"""
        _, _, e = hd.entry(path); d = hd.read_data(e)
        if path.endswith('.DSK'): return do2po(d)
        if path.endswith('.2MG'): return d[64:]
        return d

    def checa_img(hd, path, esperado, boot):
        d = img_po(hd, path)
        p = os.path.join(TMP, path.strip('/').replace('/', '_') + '.po'); open(p, 'wb').write(d)
        vn, tot, livres = ac_info(p)
        assert d[:512] == boot, path
        assert livres == tot - 7 - sum(blocos(len(x)) for x in esperado.values()), (path, livres)
        assert ac_files(p) == esperado, (path, list(ac_files(p)))

    # ---- B: opcoes 1, 2 e 6 nas imagens .PO, .DSK e .2MG ----------------
    hd = hd_testes()
    keys = [' ']
    for i in range(3):
        sel = IMGNAV + [DN] * i + [RET]
        keys += ['1'] + sel + ['s', ' ']            # bootblock
        keys += ['2'] + sel + ['1', ' ']            # PRODOS + BASIC.SYSTEM
        keys += ['2'] + sel + ['2', 's', 'n', ' ']  # + Bitsy Bye (substitui o PRODOS); nao troca quem boota
        keys += ['6'] + sel + ['n', ' ']
    sim, t = cenario('B: opcoes 1/2/6 em .PO .DSK .2MG', [hd], keys + [ESC], 0x70, '/HD/UTIL/', show=False)
    tudo = {'PRODOS': RPRO, 'BASIC.SYSTEM': RBAS, 'QUIT.SYSTEM': RQUI}
    for f in ('/HD/IMG/T1.PO', '/HD/IMG/T2.DSK', '/HD/IMG/T3.2MG'):
        checa_img(hd, f, tudo, INTERNO)
    assert t.count('SUBSTITUIDO') + t.count('PRODOS GRAVADO') >= 6, t[-3000:]
    assert t.count('INICIALIZA   : BASIC.SYSTEM') == 3 and t.count('PRESENTE (V2.4.3)') == 3
    assert t.count('FORMATO: ORDEM DOS') >= 4
    checa_vol(hd, 'hd_B')
    print(t[t.rfind('ALVO:'):][:700])
    print('>> OK cenario B')

    # ---- C: alvo volume inteiro (bloco 0 por WRITE_BLOCK, arquivos pelo MLI)
    hd = hd_padrao(); dd = novo_vol('DADOS', 0x60, 280)
    vsel = [DN, RET, RET]                           # DADOS -> <TODO O VOLUME>
    sim, t = cenario('C: volume inteiro', [hd, dd],
                     [' ', '1'] + vsel + ['s', ' ', '2'] + vsel + ['3', ' ', '6'] + vsel + [' ', ESC],
                     0x70, '/HD/UTIL/', show=False)
    assert dd.blk(0) == INTERNO
    p = checa_vol(dd, 'dados_C')
    assert ac_files(p) == {'PRODOS': RPRO}
    assert 'PRODOS       : PRESENTE (V2.4.3)' in t
    print(t[t.rfind('ALVO:'):][:600])
    print('>> OK cenario C')

    # ---- D: capturar; usar o capturado; recusar bloco invalido ----------
    hd = hd_testes()
    put(hd, '/HD/IMG/OUTRO.PO', bytes(OUTRO) + bytes(formata('OUTRO', 280)[512:]), 6, 0)
    put(hd, '/HD/IMG/AC.PO', bytes(ACBLK) + bytes(formata('AC', 280)[512:]), 6, 0)
    dd = novo_vol('DADOS', 0x60, 280)
    k = [' ', '3'] + IMGNAV + [DN] * 4 + [RET, ' ']           # captura do AC.PO -> recusa
    k += ['3'] + IMGNAV + [DN] * 3 + [RET, 's', ' ']          # captura do OUTRO.PO
    k += ['1', DN, RET, RET, 's', ' ']                        # instala no DADOS
    k += ['3'] + IMGNAV + [DN] * 3 + [RET, 'n', ' ', ESC]     # de novo: ja existe, nao substitui
    sim, t = cenario('D: capturar', [hd, dd], k, 0x70, '/HD/UTIL/', show=False)
    _, _, e = hd.entry('/HD/UTIL/BOOTBLOCK')
    assert hd.read_data(e) == OUTRO and e[0x10] == 0x06
    assert dd.blk(0) == OUTRO and 'NAO E BOOT PRODOS' in t and 'CAPTURADO' in t
    checa_vol(hd, 'hd_D'); checa_vol(dd, 'dados_D')
    print('>> OK cenario D')

    # ---- E: erros: .NIB, tamanho estranho, sem espaco, protegido --------
    hd = hd_testes()
    put(hd, '/HD/IMG/NIB.DSK', bytes(232960), 6, 0)
    put(hd, '/HD/IMG/ESTRANHO.PO', bytes(1000), 6, 0)
    cheia = formata('CHEIA', 280)
    put(hd, '/HD/IMG/CHEIA.PO', cheia, 6, 0)
    wp = novo_vol('WP', 0x50, 280, wp=True)
    # enche CHEIA.PO deixando 20 blocos livres
    cv = ProVol(cheia, 0); put(cv, '/CHEIA/LIXO', bytes(512 * 252))
    assert cv.nfree() == 20
    b, o, _ = hd.entry('/HD/IMG/CHEIA.PO'); hd.write('/HD/IMG/CHEIA.PO', bytes(cv.d))
    k = [' ', '6'] + IMGNAV + [DN] * 3 + [RET, ' ']           # NIB
    k += ['6'] + IMGNAV + [DN] * 4 + [RET, ' ']               # ESTRANHO
    k += ['2'] + IMGNAV + [DN] * 5 + [RET, '1', ' ']          # CHEIA: sem espaco
    k += ['1', DN, RET, RET, 's', ' ', ESC]                   # protegido
    sim, t = cenario('E: erros', [hd, wp], k, 0x70, '/HD/UTIL/', show=False)
    assert 'IMAGEM .NIB NAO E SUPORTADA' in t and 'FORMATO NAO SUPORTADO' in t
    assert 'ESPACO INSUFICIENTE' in t and 'PROTEGIDO CONTRA' in t, t[-2500:]
    assert img_po(hd, '/HD/IMG/CHEIA.PO') == cv.d        # nada mudou na imagem cheia
    checa_vol(hd, 'hd_E')
    print('>> OK cenario E')

    # ---- F: criar 800K num disco de 140K: sem espaco, arquivo apagado ---
    hd = hd_padrao(); dd = novo_vol('DADOS', 0x60, 280)
    livre = dd.nfree()
    sim, t = cenario('F: sem espaco para a imagem (checado antes)', [hd, dd],
                     [' ', '4', DN, RET, RET, '>grande', '4', '>', 's', ' ', ESC], 0x70, '/HD/UTIL/', show=False)
    assert 'ESPACO INSUFICIENTE' in t and dd.nfree() == livre, t[-1500:]
    assert dd.lookup('/DADOS/GRANDE.PO')[1] is None
    checa_vol(dd, 'dados_F')
    print('>> OK cenario F')

    # ---- G: navegacao: ESC sobe niveis, R rele, teclas invalidas --------
    hd = hd_testes()
    sim, t = cenario('G: navegacao', [hd], [' ', '9', '6', 'R', RET, DN, DN, RET, 'X', ESC, ESC, ESC, ESC],
                     0x70, '/HD/UTIL/', show=False)
    assert sim.quit and t.count('VOLUMES ON-LINE') >= 3
    print('>> OK cenario G')

    # ---- H: criar por cima de arquivo existente (travado) --------------
    hd = hd_testes()
    b, o, e = hd.entry('/HD/IMG/T1.PO'); e[0x1E] = 0x01; hd.setent(b, o, e)   # travado
    sim, t = cenario('H: substituir imagem existente', [hd],
                     [' ', '5'] + PASTA_IMG + ['>t1', '1', '>', '2', 's', 'n', ' ',
                      '5'] + PASTA_IMG + ['>t1', '1', '>', '2', 's', 's', ' ', ESC], 0x70, '/HD/UTIL/', show=False)
    checa_img(hd, '/HD/IMG/T1.PO', {'PRODOS': RPRO, 'QUIT.SYSTEM': RQUI}, INTERNO)
    checa_vol(hd, 'hd_H')
    print('>> OK cenario H')

    # ---- I: pasta com 25 imagens: rolagem da lista ----------------------
    hd = hd_padrao(); mkdir(hd, '/HD/IMG')
    for i in range(25):
        put(hd, '/HD/IMG/D%02d.PO' % i, formata('D%02d' % i, 16), 6, 0)
    sim, t = cenario('I: rolagem', [hd], [' ', '1'] + IMGNAV + [DN] * 30 + [UP] * 2 + [RET, 's', ' ', ESC],
                     0x70, '/HD/UTIL/', show=False)
    assert 'ALVO: IMAGEM /HD/IMG/D22.PO' in t, t[-1500:]
    assert img_po(hd, '/HD/IMG/D22.PO')[:512] == INTERNO and img_po(hd, '/HD/IMG/D21.PO')[:512] != INTERNO
    tela = t[:t.find('ALVO: IMAGEM')].split('[HOME]')[-2]
    print(tela)
    assert 'D06.PO' not in tela and '> D22.PO' in tela and 'D24.PO' in tela
    print('>> OK cenario I')

    # ---- J: 2IMG em ordem DOS -------------------------------------------
    hd = hd_padrao(); mkdir(hd, '/HD/IMG')
    h = bytearray(mk2mg(po2do(formata('J', 280)))); h[12] = 0       # formato 0 = ordem DOS
    put(hd, '/HD/IMG/J.2MG', bytes(h), 0xE0, 0x130)
    sim, t = cenario('J: 2IMG ordem DOS', [hd], [' ', '1'] + IMGNAV + [RET, 's', ' ', '2'] + IMGNAV + [RET, '3', ' ', ESC],
                     0x70, '/HD/UTIL/', show=False)
    _, _, e = hd.entry('/HD/IMG/J.2MG'); d = do2po(hd.read_data(e)[64:])
    p = os.path.join(TMP, 'j.po'); open(p, 'wb').write(d)
    assert d[:512] == INTERNO and ac_files(p) == {'PRODOS': RPRO} and 'FORMATO: 2IMG, ORDEM DOS' in t, t[-1500:]
    print('>> OK cenario J')

    # ---- K: escolher o .SYSTEM que boota (opcao 6) e oferta da opcao 2 ----
    hd = hd_padrao(); dd = novo_vol('DADOS', 0x60, 280)
    put(dd, '/DADOS/ATPG.SYSTEM', b'A' * 700, 0xFF, 0x2000)
    put(dd, '/DADOS/LEIAME', b'x' * 10, 0x04, 0)
    put(dd, '/DADOS/BASIC.SYSTEM', RBAS)
    put(dd, '/DADOS/OUTRO.SYSTEM', b'O' * 10, 0xFF, 0x2000)
    vsel = [DN, RET, RET]
    sim, t = cenario('K: escolher quem boota', [hd, dd],
                     [' ', '6'] + vsel + ['s', 'B', ' ',          # opcao 6: lista e escolhe o B (BASIC.SYSTEM)
                      '2'] + vsel + ['2', 'n', 's', ' ', ESC],    # opcao 2 Bitsy: PRODOS nao substitui; QUIT boota
                     0x70, '/HD/UTIL/', show=False)
    p = checa_vol(dd, 'dados_K')
    nomes = [l.split()[0] for l in ac('-ls', p).decode('latin1').splitlines()[1:] if len(l.split()) >= 3 and not l.startswith('ProDOS')]
    print('ordem final:', nomes)
    assert 'A) ATPG.SYSTEM' in t and 'B) BASIC.SYSTEM' in t and 'C) OUTRO.SYSTEM' in t, t[-2000:]
    assert 'INICIALIZA O BASIC.SYSTEM.' in t and 'INICIALIZA O QUIT.SYSTEM.' in t, t[-2000:]
    sys_ = [n for n in nomes if n.endswith('.SYSTEM')]
    assert sys_[0] == 'QUIT.SYSTEM', nomes
    print('>> OK cenario K')

    # ---- L: raiz do volume cheia (51 arquivos): avisa antes de criar ----
    hd = hd_padrao(); dd = novo_vol('DADOS', 0x60, 1600)
    for i in range(51): put(dd, '/DADOS/F%02d' % i, b'x', 0x04, 0)
    sim, t = cenario('L: raiz cheia', [hd, dd], [' ', '4', DN, RET, RET, '>novo', '1', '>', 's', ' ', ESC],
                     0x70, '/HD/UTIL/', show=False)
    assert 'A RAIZ DO VOLUME ESTA CHEIA' in t and dd.lookup('/DADOS/NOVO.PO')[1] is None, t[-1500:]
    print('>> OK cenario L')

    # ---- M: dispositivo que nao guarda o bloco 0 (como o /RAM) ----
    hd = hd_padrao(); rd = novo_vol('RAM', 0xB0, 127); rd.sem_bloco0 = True
    sim, t = cenario('M: /RAM', [hd, rd], [' ', '1', DN, RET, RET, 's', ' ', ESC], 0x70, '/HD/UTIL/', show=False)
    assert 'BLOCO 0 NAO FICA GRAVADO' in t and 'BOOTBLOCK GRAVADO' not in t, t[-1200:]
    print('>> OK cenario M')

    # ---- N: instalar no proprio volume do programa (origem = destino) ----
    hd = hd_padrao()
    antes = bytes(hd.d)
    sim, t = cenario('N: origem = destino', [hd], [' ', '2', RET, RET, '1', ' ', ESC], 0x70, '/HD/UTIL/', show=False)
    assert t.count('E O PROPRIO ARQUIVO DE ORIGEM') == 2, t[-1500:]
    checa_vol(hd, 'hd_N')
    p, _ = salva_vol(hd, 'hd_N2'), None
    assert ac_files(p)['PRODOS'] == RPRO and ac_files(p)['BASIC.SYSTEM'] == RBAS
    # copia da subpasta para a raiz: PRODOS so em /HD/UTIL
    hd = novo_vol('HD', 0x70, 4000, INTERNO); mkdir(hd, '/HD/UTIL')
    put(hd, '/HD/UTIL/PRODOS', RPRO, 0xFF, 0); put(hd, '/HD/UTIL/QUIT.SYSTEM', RQUI)
    sim, t = cenario('N2: da pasta para a raiz', [hd], [' ', '2', RET, RET, '2', ' ', ESC], 0x70, '/HD/UTIL/', show=False)
    p = checa_vol(hd, 'hd_N3'); f = ac_files(p)
    assert f['PRODOS'] == RPRO and f['QUIT.SYSTEM'] == RQUI, list(f)
    print('>> OK cenario N')

    # ---- O: idiomas (ingles e espanhol) ----
    for tecla, palavras in (('E', ['1) INSTALL BOOTBLOCK', 'CHOOSE THE VOLUME', 'BOOTS        :', 'FREE BLOCKS:']),
                            ('S', ['1) INSTALAR BOOTBLOCK', 'ELIJA EL VOLUMEN', 'ARRANCA      :', 'BLOQUES LIBRES:'])):
        hd = hd_testes()
        sim, t = cenario('O: idioma ' + tecla, [hd], [' ', tecla, '6', RET, RET, 'n', ' ', ESC], 0x70, '/HD/UTIL/', show=False)
        for w in palavras: assert w in t, (w, t[-2000:])
    print('>> OK cenario O')

    print('\nTODOS OS CENARIOS PASSARAM')
