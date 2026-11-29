#!/usr/bin/env python3
"""gera_embed_v4.py - extrai de uma imagem ProDOS (.po) o bootblock (bloco 0),
o PRODOS, o BASIC.SYSTEM e o QUIT.SYSTEM (lancador do Bitsy Bye), com os
atributos do diretorio, e gera embed_v4.h para o PRODBOOT (versao PC).

uso: python3 gera_embed_v4.py imagem.po [embed_v4.h] [nome_basic]
  nome_basic: nome do BASIC.SYSTEM na imagem (padrao BASIC.SYSTEM)
"""
import sys

img = open(sys.argv[1], 'rb').read()
out = sys.argv[2] if len(sys.argv) > 2 else 'embed_v4.h'
bname = sys.argv[3] if len(sys.argv) > 3 else 'BASIC.SYSTEM'

def blk(n): return img[n * 512:(n + 1) * 512]

def root_entries():
    b = 2
    first = True
    while b:
        d = blk(b)
        for i in range(13):
            if first and i == 0: continue
            e = d[4 + i * 39:4 + i * 39 + 39]
            if e[0] >> 4: yield e
        first = False
        b = d[2] | d[3] << 8

def read_file(e):
    st = e[0] >> 4; key = e[0x11] | e[0x12] << 8
    eof = e[0x15] | e[0x16] << 8 | e[0x17] << 16
    def idx(b): d = blk(b); return [d[i] | d[256 + i] << 8 for i in range(256)]
    if st == 1: data = blk(key)
    elif st == 2: data = b''.join(blk(p) if p else bytes(512) for p in idx(key))
    elif st == 3:
        data = b''
        for m in idx(key):
            data += b''.join(blk(p) if p else bytes(512) for p in (idx(m) if m else [0] * 256))
    else: raise SystemExit('tipo de armazenamento nao suportado')
    return data[:eof]

files = {}
for e in root_entries():
    files[e[1:1 + (e[0] & 15)].decode()] = e

def emit(f, sym, data, e=None, name=None):
    f.write('/* %d bytes */\n' % len(data))
    f.write('static const unsigned char %s[%d] = {\n' % (sym, len(data)))
    for i in range(0, len(data), 16):
        f.write('  ' + ','.join('0x%02X' % b for b in data[i:i + 16]) + ',\n')
    f.write('};\n')
    if e is not None:
        # atributos: tipo, aux, acesso, versao, min_versao, criacao(4), modificacao(4)
        attrs = [e[0x10], e[0x1F], e[0x20], e[0x1E], e[0x1C], e[0x1D]] + list(e[0x18:0x1C]) + list(e[0x21:0x25])
        f.write('static const unsigned char %s_ATTR[14] = {%s};\n' % (sym, ','.join('0x%02X' % a for a in attrs)))
        f.write('#define %s_NAME "%s"\n' % (sym, name))
    f.write('\n')

boot = blk(0)
assert boot[0] == 1 and b'PRODOS' in boot, 'bloco 0 nao e boot ProDOS'
pro = read_file(files['PRODOS'])
bas = read_file(files[bname])
qui = read_file(files['QUIT.SYSTEM'])
# versao do kernel (texto "PRODOS 8 Vx.y" ou "ProDOS 8 Vx.y" com/sem bit 7)
txt = bytes(c & 0x7F for c in pro)
i = txt.upper().find(b'PRODOS 8 V')
ver = txt[i:i + 16].split(b' ')[2].decode() if i >= 0 else '?'
vol = blk(2)[5:5 + (blk(2)[4] & 15)].decode()
with open(out, 'w') as f:
    f.write('/* gerado por gera_embed_v4.py a partir de %s (volume /%s) */\n' % (sys.argv[1].split('/')[-1], vol))
    f.write('/* bootblock: Apple Computer (o mesmo desde o ProDOS 8 1.x).\n')
    f.write('   PRODOS, BASIC.SYSTEM e QUIT.SYSTEM %s: versao mantida pela comunidade\n' % ver)
    f.write('   (ProDOS 2.4: John Brooks e colaboradores, github.com/ProDOS-8),\n')
    f.write('   derivada do ProDOS 8 da Apple. Nao e uma versao oficial da Apple. */\n')
    f.write('#define EMB_ORIGEM "%s"\n#define EMB_PRODOS_VER "%s"\n\n' % (sys.argv[1].split('/')[-1], ver))
    emit(f, 'EMB_BOOT', boot)
    emit(f, 'EMB_PRODOS', pro, files['PRODOS'], 'PRODOS')
    emit(f, 'EMB_BASIC', bas, files[bname], 'BASIC.SYSTEM')
    emit(f, 'EMB_QUIT', qui, files['QUIT.SYSTEM'], 'QUIT.SYSTEM')
print('%s: boot 512, PRODOS %s %d bytes, BASIC.SYSTEM %d bytes, QUIT.SYSTEM %d bytes' % (out, ver, len(pro), len(bas), len(qui)))
