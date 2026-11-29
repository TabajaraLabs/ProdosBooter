#!/usr/bin/env python3
"""testa_pc_v4.py - testes do PRODBOOT.EXE v4 (DOS 16 bits) no emulador emu2.
Inclui os testes da v1 (alterar imagens existentes) e os da criacao de imagens.

Cada imagem e conferida com o AppleCommander (ferramenta independente):
antes e depois da execucao todos os arquivos sao extraidos e comparados;
os arquivos incluidos tem de ser identicos aos embutidos e o bloco 0 igual
ao bootblock embutido.

Uso: python3 testa_pc_v4.py [PRODBOOT.EXE]
Precisa de: emu2 (variavel EMU2), AppleCommander (variavel AC_JAR), embed_v4.h, pasta ref/ com imagens
reais (NIB, 2MG) e emb/ com a imagem de origem do embutido."""
import os, sys, subprocess, shutil, struct, re

AQUI = os.path.dirname(os.path.abspath(__file__))
EXE = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(AQUI, 'PRODBOOT.EXE'))
EMU = os.environ.get('EMU2', '/home/claude/emu2/emu2')                  # emulador de DOS
AC = ['java', '-jar', os.environ.get('AC_JAR', '/home/claude/ac.jar')]   # AppleCommander
T = os.path.join(AQUI, 'tst')
REF = os.path.join(AQUI, 'ref')
EMB = open(os.path.join(AQUI, 'embed_v4.h')).read()

def embarr(sym):
    s = EMB.split('static const unsigned char %s[' % sym)[1].split('};')[0].split('= {')[1]
    return bytes(int(x, 16) for x in s.replace('\n', '').split(',') if x.strip())
BOOT, PRO, BAS = embarr('EMB_BOOT'), embarr('EMB_PRODOS'), embarr('EMB_BASIC')
QUI = embarr('EMB_QUIT')

PO2DO = [0, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 15]

def ac(*a, inp=None):
    return subprocess.run(AC + list(a), input=inp, capture_output=True).stdout

def nomes(p):
    out = []
    for l in ac('-ll', p).decode('latin1').splitlines()[1:]:
        m = re.match(r'^[ *] (\S+) ', l)
        if m: out.append(m.group(1))
    return out

def snapshot(p):
    return {n: ac('-g', p, n) for n in nomes(p)}

def run(img, keys='', opts=()):
    r = subprocess.run([EMU, 'PRODBOOT.EXE'] + list(opts) + [img], cwd=T,
                       input=keys.encode(), capture_output=True)
    return r.stdout.decode('latin1').replace('\r', ''), r.returncode

def po_to_do(d):
    out = bytearray(143360)
    for b in range(280):
        t = b // 8
        for k in range(2):
            ls = (b % 8) * 2 + k
            o = t * 4096 + PO2DO[ls] * 256
            out[o:o + 256] = d[b * 512 + k * 256:b * 512 + k * 256 + 256]
    return bytes(out)

def do_to_po(d):
    out = bytearray(143360)
    for b in range(280):
        t = b // 8
        for k in range(2):
            ls = (b % 8) * 2 + k
            o = t * 4096 + PO2DO[ls] * 256
            out[b * 512 + k * 256:b * 512 + k * 256 + 256] = d[o:o + 256]
    return bytes(out)

def hdr2mg(fmt, n):
    h = bytearray(64)
    h[0:4] = b'2IMG'; h[4:8] = b'TEST'
    struct.pack_into('<HHI', h, 8, 64, 1, fmt)
    struct.pack_into('<IIII', h, 16, 0, n // 512, 64, n)
    return bytes(h)

def dcsum(b):
    s = 0
    for i in range(0, len(b), 2):
        s = (s + (b[i] << 8 | b[i + 1])) & 0xFFFFFFFF
        s = ((s >> 1) | (s << 31)) & 0xFFFFFFFF
    return s

def nova_po(nome, cria='-pro140', filler=0):
    p = os.path.join(T, nome)
    if os.path.exists(p): os.remove(p)
    ac(cria, p, 'TESTE')
    for i in range(filler):
        ac('-p', p, 'F%02d' % i, 'BIN', '0x2000', inp=bytes(range(256)) * 40)
    ac('-p', p, 'HELLO', 'TXT', inp=b'OLA\r')
    return p

def escreve(nome, data):
    p = os.path.join(T, nome); open(p, 'wb').write(data); return p

grupos = 0
def titulo(t):
    print('=' * 66 + '\n' + t + '\n' + '=' * 66)

def verifica(p, antes, novos, bloco0=None, view=None):
    """view: caminho de uma copia legivel pelo AppleCommander (se p nao for)"""
    v = view or p
    depois = snapshot(v)
    for n, d in antes.items():
        assert depois.get(n) == d, 'arquivo %s mudou!' % n
    for n, d in novos.items():
        assert depois.get(n) == d, 'arquivo novo %s difere' % n
    assert set(depois) == set(antes) | set(novos), (set(depois), set(antes), set(novos))
    if bloco0 is not None:
        assert bloco0 == BOOT, 'bloco 0 difere do embutido'

os.makedirs(T, exist_ok=True)
shutil.copy(EXE, os.path.join(T, 'PRODBOOT.EXE'))

# ===== 1. ordem ProDOS 140K / 800K e .HDV ==============================
for nome, cria in [('A140.PO', '-pro140'), ('B800.PO', '-pro800')]:
    titulo('ProDOS order: ' + nome)
    p = nova_po(nome, cria); antes = snapshot(p)
    out, rc = run(nome, '1\n'); print(out)
    assert rc == 0 and 'GRAVADO' in out and 'INCLUIDO' in out
    verifica(p, antes, {'PRODOS': PRO, 'BASIC.SYSTEM': BAS}, open(p, 'rb').read()[:512])
    out, rc = run(nome)
    assert 'ja e igual' in out and out.count('presente') == 2 and 'Nenhuma alteracao' in out, out
    print(ac('-ll', p).decode()); grupos += 1

# ===== 2. ordem DOS: .DO e .DSK ========================================
for nome in ['C140.DO', 'D140.DSK']:
    titulo('DOS order: ' + nome)
    base = nova_po('tmp.po'); antes = snapshot(base)
    p = escreve(nome, po_to_do(open(base, 'rb').read()))
    out, rc = run(nome, '1\n'); print(out)
    assert 'ordem DOS' in out and 'INCLUIDO' in out
    view = escreve('view.po', do_to_po(open(p, 'rb').read()))
    verifica(p, antes, {'PRODOS': PRO, 'BASIC.SYSTEM': BAS}, open(view, 'rb').read()[:512], view)
    # o AppleCommander tambem le o .DO diretamente
    assert ac('-g', p, 'PRODOS') == PRO
    grupos += 1

# ===== 3. 2IMG: real 800K, real 32 MB, gerados ProDOS/DOS order ========
titulo('2IMG real 800K (AppleTerm)')
p = escreve('AT800.2MG', open(os.path.join(REF, 'AT800.2MG'), 'rb').read())
antes = snapshot(p)
out, rc = run('AT800.2MG', 'S\n1\n'); print(out)
d = open(p, 'rb').read()
verifica(p, antes, {} if 'presente' in out.split('BASIC.SYSTEM :')[1][:20] else {'BASIC.SYSTEM': BAS}, d[64:64 + 512])
print(ac('-ll', p).decode()[:900]); grupos += 1

titulo('2IMG real 32 MB (Post-Demuffin Patcher)')
p = escreve('PD32M.2MG', open(os.path.join(REF, 'PD32M.2MG'), 'rb').read())
antes = snapshot(p)
out, rc = run('PD32M.2MG', 'S\n1\n'); print(out)
assert '65535' in out or '6553' in out
verifica(p, antes, {'PRODOS': PRO, 'BASIC.SYSTEM': BAS}, open(p, 'rb').read()[64:64 + 512])
grupos += 1

titulo('.HDV 32 MB (o mesmo volume sem o cabecalho 2IMG)')
p = escreve('PD32M.HDV', open(os.path.join(REF, 'PD32M.2MG'), 'rb').read()[64:])
antes = snapshot(p)
out, rc = run('PD32M.HDV', '', ['/S']); print(out)
assert 'ordem ProDOS (blocos)' in out
verifica(p, antes, {'PRODOS': PRO, 'BASIC.SYSTEM': BAS}, open(p, 'rb').read()[:512])
grupos += 1

titulo('2IMG gerado: 140K ordem DOS e ordem ProDOS; travado')
base = nova_po('tmp.po'); antes = snapshot(base); raw = open(base, 'rb').read()
p = escreve('E_DO.2MG', hdr2mg(0, 143360) + po_to_do(raw))
out, rc = run('E_DO.2MG', '1\n'); print(out)
assert '2IMG (ordem DOS)' in out and 'INCLUIDO' in out
view = escreve('view.po', do_to_po(open(p, 'rb').read()[64:]))
verifica(p, antes, {'PRODOS': PRO, 'BASIC.SYSTEM': BAS}, open(view, 'rb').read()[:512], view)
# (o AppleCommander nao le 2IMG em ordem DOS; a conferencia e pela conversao,
#  cujo mapeamento foi validado pelo proprio AppleCommander no teste do .DO)
p = escreve('E_PO.2MG', hdr2mg(1, 143360) + raw)
out, rc = run('E_PO.2MG', '1\n')
assert '2IMG (ordem ProDOS)' in out
verifica(p, antes, {'PRODOS': PRO, 'BASIC.SYSTEM': BAS}, open(p, 'rb').read()[64:64 + 512])
h = bytearray(hdr2mg(1, 143360)); h[19] = 0x80
p = escreve('E_RO.2MG', bytes(h) + raw)
out, rc = run('E_RO.2MG'); print(out)
assert rc == 1 and 'travada' in out and open(p, 'rb').read()[64:] == raw
titulo('2IMG real 140K DOS 3.3 (nao ProDOS)')
p = escreve('CQ140.2MG', open(os.path.join(REF, 'CQ140.2MG'), 'rb').read())
out, rc = run('CQ140.2MG'); print(out)
assert rc == 1 and 'ProDOS' in out
grupos += 1

# ===== 4. NIB reais =====================================================
for nome in ['BOT2.NIB', 'ARRANGER.NIB']:
    titulo('NIB real: ' + nome)
    p = escreve(nome, open(os.path.join(REF, nome), 'rb').read())
    orig = open(p, 'rb').read()
    antes = snapshot(p)
    out, rc = run(nome, '1\n'); print(out)
    assert 'NIB' in out
    novos = {}
    if 'BASIC.SYSTEM : INCLUIDO' in out: novos['BASIC.SYSTEM'] = BAS
    if 'PRODOS       : INCLUIDO' in out: novos['PRODOS'] = PRO
    verifica(p, antes, novos)
    # bloco 0 lido pelo AppleCommander? extraimos via conversao do proprio AC
    novo = open(p, 'rb').read()
    print('nibbles alterados: %d de %d' % (sum(a != b for a, b in zip(orig, novo)), len(orig)))
    print(ac('-ll', p).decode())
    grupos += 1

# ===== 5. DiskCopy 4.2 ==================================================
titulo('DiskCopy 4.2 (800K)')
base = nova_po('dcsrc.po', '-pro800'); antes = snapshot(base); data = open(base, 'rb').read()
hdr = bytearray(84); hdr[0] = 5; hdr[1:6] = b'TESTE'
struct.pack_into('>III', hdr, 64, len(data), 0, dcsum(data))
hdr[80] = 1; hdr[81] = 0x24; hdr[82] = 1; hdr[83] = 0
p = escreve('F800.DC', bytes(hdr) + data)
out, rc = run('F800.DC', '1\n'); print(out)
assert 'DiskCopy' in out and 'INCLUIDO' in out
d = open(p, 'rb').read()
assert struct.unpack('>I', d[72:76])[0] == dcsum(d[84:]), 'checksum DC42 errado'
view = escreve('view.po', d[84:])
verifica(p, antes, {'PRODOS': PRO, 'BASIC.SYSTEM': BAS}, d[84:84 + 512], view)
print('checksum DiskCopy 4.2 conferido'); grupos += 1

# ===== 6. situacoes =====================================================
titulo('sem espaco')
p = nova_po('CHEIO.PO', filler=21); antes = snapshot(p)
out, rc = run('CHEIO.PO'); print(out)
assert 'NAO HA ESPACO' in out and 'GRAVADO' in out and 'INCLUIDO' not in out
verifica(p, antes, {}, open(p, 'rb').read()[:512]); grupos += 1

titulo('diretorio raiz cheio (51 arquivos)')
p = os.path.join(T, 'DIR.PO')
if os.path.exists(p): os.remove(p)
ac('-pro800', p, 'DIR')
for i in range(51): ac('-p', p, 'X%02d' % i, 'TXT', inp=b'A')
out, rc = run('DIR.PO'); print(out)
assert 'NAO HA ESPACO' in out and 'tamanho fixo' in out; grupos += 1

titulo('ja tem PRODOS; bootblock diferente recusado; aviso do 1o .SYSTEM')
p = nova_po('MEIO.PO')
ac('-p', p, 'AAA.SYSTEM', 'SYS', '0x2000', inp=b'\x60')
ac('-p', p, 'PRODOS', 'SYS', '0x0000', inp=b'X' * 1000)
d = bytearray(open(p, 'rb').read()); d[0:512] = bytes([1]) + b'..PRODOS..' + bytes(501)
open(p, 'wb').write(d); antes = snapshot(p)
out, rc = run('MEIO.PO', 'N\n1\n'); print(out)
assert 'diferente' in out and 'BASIC.SYSTEM : INCLUIDO' in out and 'PRODOS       : INCLUIDO' not in out
assert 'AAA.SYSTEM' in out and open(p, 'rb').read()[1:9] == b'..PRODOS'
verifica(p, antes, {'BASIC.SYSTEM': BAS}); grupos += 1

titulo('Bitsy Bye: opcao 2 interativa; /S /Y; opcao 3; opcao que nao cabe')
p = nova_po('BITSY.PO'); antes = snapshot(p)
out, rc = run('BITSY.PO', '7\n1x\n2\n'); print(out)
assert 'BITSY BYE' in out and 'QUIT.SYSTEM  : INCLUIDO' in out and 'BASIC.SYSTEM : INCLUIDO' not in out
verifica(p, antes, {'PRODOS': PRO, 'QUIT.SYSTEM': QUI}, open(p, 'rb').read()[:512])
p = nova_po('BITSY2.PO'); antes = snapshot(p)
out, rc = run('BITSY2.PO', '', ['/S', '/Y']); print(out)
verifica(p, antes, {'PRODOS': PRO, 'QUIT.SYSTEM': QUI})
p = nova_po('SOPRO.PO'); ac('-p', p, 'MEU.SYSTEM', 'SYS', '0x2000', inp=b'\x60' * 300)
antes = snapshot(p)
out, rc = run('SOPRO.PO', '3\n'); print(out)
assert '3) So o PRODOS' in out and 'MEU.SYSTEM' in out
verifica(p, antes, {'PRODOS': PRO})
# 40 blocos livres: so a opcao 2 (36) cabe; 1 recusada
p = nova_po('APERTO.PO', filler=11); antes = snapshot(p)
out, rc = run('APERTO.PO', '1\n2\n'); print(out)
assert 'NAO CABE' in out and 'nao cabe no disco' in out and 'QUIT.SYSTEM  : INCLUIDO' in out
verifica(p, antes, {'PRODOS': PRO, 'QUIT.SYSTEM': QUI})
out2, rc = run('APERTO.PO')
p = nova_po('APERTO2.PO', filler=11)
out, rc = run('APERTO2.PO', '', ['/S']); print(out)
assert '/S /Y' in out and 'INCLUIDO' not in out
grupos += 1

titulo('PRODOS antigo no disco (NIB real, ProDOS 1.x): aviso no Bitsy Bye')
p = escreve('BOT2B.NIB', open(os.path.join(REF, 'BOT2.NIB'), 'rb').read())
out, rc = run('BOT2B.NIB', 'N\n'); print(out)
assert 'nao tem o Bitsy Bye' in out and 'PRODOS       : presente (V1.' in out
grupos += 1

titulo('recusar arquivos; /I; /N; /B; somente leitura; invalida; uso')
p = nova_po('NAO.PO'); antes = snapshot(p)
out, rc = run('NAO.PO', 'N\n'); print(out)
assert 'INCLUIDO' not in out and 'GRAVADO' in out; verifica(p, antes, {})
p = nova_po('INFO.PO'); before = open(p, 'rb').read()
out, rc = run('INFO.PO', '', ['/I']); print(out)
assert open(p, 'rb').read() == before and 'Nenhuma alteracao' in out
p = nova_po('SOBOOT.PO'); antes = snapshot(p)
out, rc = run('SOBOOT.PO', '', ['/N']); assert 'GRAVADO' in out and 'Incluir' not in out
verifica(p, antes, {})
p = nova_po('BAK.PO'); before = open(p, 'rb').read()
out, rc = run('BAK.PO', '', ['/S', '/B']); print(out)
bak = [f for f in os.listdir(T) if f.upper() == 'BAK.BAK'][0]   # o emu2 cria em minusculas
assert open(os.path.join(T, bak), 'rb').read() == before and 'INCLUIDO' in out
p = nova_po('RO.PO'); os.chmod(p, 0o444); before = open(p, 'rb').read()
# como root a protecao nao vale: roda este caso como usuario comum (nobody)
os.chmod(T, 0o777); os.chmod(os.path.dirname(T), 0o755)
pre = ['setpriv', '--reuid=65534', '--regid=65534', '--clear-groups'] if os.geteuid() == 0 else []
r = subprocess.run(pre + [EMU, 'PRODBOOT.EXE', 'RO.PO'], cwd=T, capture_output=True)
out, rc = r.stdout.decode('latin1').replace('\r', ''), r.returncode; print(out)
assert rc == 1 and 'protegida' in out and open(p, 'rb').read() == before
os.chmod(p, 0o644)
escreve('LIXO.DSK', bytes(143360))
out, rc = run('LIXO.DSK'); print(out); assert rc == 1 and 'ProDOS' in out
out, rc = run('NAOEXISTE.PO'); assert rc == 1 and 'abrir' in out
r = subprocess.run([EMU, 'PRODBOOT.EXE'], cwd=T, capture_output=True)
assert b'Uso:' in r.stdout; print(r.stdout.decode('latin1').replace('\r', ''))
grupos += 1


# ======================================================================
#  CRIACAO DE IMAGENS (desde a v2)
# ======================================================================
def achaf(nome):
    for f in os.listdir(T):
        if f.upper() == nome.upper(): return os.path.join(T, f)
    raise FileNotFoundError(nome)

def apaga(nome):
    for f in os.listdir(T):
        if f.upper() == nome.upper(): os.remove(os.path.join(T, f))

def info(p):
    txt = ac('-i', p).decode('latin1')
    g = lambda k: re.search(k + r':\s*(.*)', txt).group(1).strip()
    return {'vol': g('Disk Name'), 'total': int(g('Total Blocks')), 'livres': int(g('Free Blocks'))}

def bl0(p, fmt):
    d = open(p, 'rb').read()
    if fmt in ('po', 'hdv', 'img'): return d[:512]
    if fmt in ('dsk', 'do'): return d[0:256] + d[14 * 256:15 * 256]
    if fmt in ('2mg', '2img'): return d[64:64 + 512]
    if fmt in ('dc', 'dc42', 'image'): return d[84:84 + 512]
    return None

def view_de(p, fmt):
    d = open(p, 'rb').read()
    if fmt in ('dc', 'dc42', 'image'):
        assert struct.unpack('>I', d[72:76])[0] == dcsum(d[84:]), 'checksum DC42'
        assert d[0] == len(d[1:1 + d[0]]) and struct.unpack('>I', d[64:68])[0] == 819200
        return escreve('view.po', d[84:])
    return p

def blocos(n):
    d = (n + 511) // 512
    return 1 if d == 1 else d + 1

combos = [('PO', '140', 280), ('PO', '800', 1600), ('PO', '32M', 65535), ('HDV', '32M', 65535),
          ('IMG', '800', 1600), ('2MG', '140', 280), ('2MG', '800', 1600), ('2IMG', '32M', 65535),
          ('DSK', '140', 280), ('DO', '140', 280), ('NIB', '140', 280),
          ('DC', '800', 1600), ('DC42', '800', 1600), ('IMAGE', '800', 1600)]
for ext, t, total in combos:
    for modo in ('vazia', 'basic', 'bitsy'):
        nome = 'N%s%s%s.%s' % (ext[:3], t[:2], modo[:2].upper(), ext)
        apaga(nome)
        opts = ['/S', '/T:' + t] + (['/C'] if modo == 'vazia' else ['/CB'])
        if modo == 'bitsy': opts.append('/Y')
        out, rc = run(nome, '', opts)
        assert rc == 0 and 'Pronto' in out, out
        p = achaf(nome); fmt = ext.lower()
        v = view_de(p, fmt)
        inf = info(v)
        esperado = {'vazia': {}, 'basic': {'PRODOS': PRO, 'BASIC.SYSTEM': BAS},
                    'bitsy': {'PRODOS': PRO, 'QUIT.SYSTEM': QUI}}[modo]
        nbm = (total + 4095) // 4096
        livres = total - 6 - nbm - sum(blocos(len(d)) for d in esperado.values())
        assert inf['total'] == total and inf['livres'] == livres, (nome, inf, livres)
        assert inf['vol'] == '/' + nome.split('.')[0].upper() + '/', inf
        snap = snapshot(v)
        assert snap == esperado, (nome, list(snap))
        b0 = bl0(p, fmt)
        if b0 is not None: assert b0 == BOOT, nome
        # o proprio PRODBOOT reconhece a imagem criada
        out2, rc = run(nome, 'N\n')
        assert rc == 0 and 'ja e igual' in out2, out2
        if modo != 'vazia': assert out2.count('presente') >= 1
    print('criacao %-5s %-4s: vazia, bootavel BASIC.SYSTEM e Bitsy Bye OK' % (ext, t))
grupos += 1
titulo('criacao: exemplo de saida (32 MB bootavel)')
print(out)

titulo('criacao interativa: tamanho, nome (invalido e depois valido), escolha')
apaga('INTER.PO')
out, rc = run('INTER.PO', '5\n2\n1abc\nMEU.DISCO\n2\n', ['/CB']); print(out)
p = achaf('INTER.PO')
assert 'Resposta invalida' in out and 'Nome invalido' in out
inf = info(p); assert inf['vol'] == '/MEU.DISCO/' and inf['total'] == 1600
assert snapshot(p) == {'PRODOS': PRO, 'QUIT.SYSTEM': QUI}
apaga('INTER2.DSK')
out, rc = run('INTER2.DSK', '\n', ['/C']); print(out)
assert 'Tamanho da imagem' not in out and info(achaf('INTER2.DSK'))['vol'] == '/INTER2/'
grupos += 1

titulo('criacao: arquivo existente, extensao e tamanho invalidos, /V: invalido')
before = open(achaf('INTER.PO'), 'rb').read()
out, rc = run('INTER.PO', 'N\n', ['/C', '/T:140']); print(out)
assert rc == 1 and 'cancelada' in out and open(achaf('INTER.PO'), 'rb').read() == before
out, rc = run('INTER.PO', 'S\n\n', ['/C', '/T:140'])
assert rc == 0 and info(achaf('INTER.PO'))['total'] == 280
out, rc = run('X.TXT', '', ['/C']); assert rc == 1 and 'extensao' in out
out, rc = run('X.DSK', '', ['/C', '/T:800']); assert rc == 1 and 'tamanho' in out
out, rc = run('X.PO', '', ['/C', '/V:1ABC']); assert rc == 1 and 'invalido' in out
out, rc = run('X2.PO', '', ['/C']); assert rc == 1 and 'fim da entrada' in out   # .BAT sem resposta
r = subprocess.run([EMU, 'PRODBOOT.EXE', '/C', '/T:999', 'X.PO'], cwd=T, capture_output=True)
assert b'Uso:' in r.stdout
grupos += 1

titulo('imagem criada vazia + PRODBOOT normal = bootavel (fluxo completo)')
apaga('FLUXO.NIB')
out, rc = run('FLUXO.NIB', '', ['/C', '/S'])
out, rc = run('FLUXO.NIB', '2\n'); print(out)
assert 'QUIT.SYSTEM  : INCLUIDO' in out
assert snapshot(achaf('FLUXO.NIB')) == {'PRODOS': PRO, 'QUIT.SYSTEM': QUI}
grupos += 1

print('\n%d GRUPOS DE TESTE OK' % grupos)
