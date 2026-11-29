"""tela40_v1.py - roda um passeio pelo PRODBOOT v3 nos 3 idiomas com uma tela 40x24 emulada
(quebra de linha automatica, VTAB, CLREOL/CLREOP) e lista as linhas que encheram as 40 colunas.
Todas devem ser intencionais (traços, titulo, linha "(PRODOS + ...)"); qualquer outra e texto
passando da tela. As telas ficam em /tmp/telas_P.txt, _E.txt e _S.txt."""
import sys, os; sys.argv = ['x']; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from testa_prodboot_v3 import *
from prodosvol import po2do
class Scr:
    def __init__(s): s.clear(); s.wraps=[]
    def clear(s): s.b=[[' ']*40 for _ in range(24)]; s.r=0; s.c=0
    def nl(s):
        s.c=0; s.r+=1
        if s.r==24: s.b.pop(0); s.b.append([' ']*40); s.r=23
    def put(s,ch):
        if ch=='\r': s.nl(); return
        s.b[s.r][s.c]=ch; s.c+=1
        if s.c==40: s.wraps.append(''.join(s.b[s.r])); s.nl()
    def text(s): return '\n'.join(''.join(l) for l in s.b)
class TSim(Sim):
    def run(s, maxsteps=400_000_000):
        sc=s.scr=Scr(); s.shots=[]
        cpu,m=s.cpu,s.m
        for _ in range(maxsteps):
            pc=cpu.pc
            if pc==0xBF00:
                s.mli()
                if s.quit: break
                continue
            if pc in (0xFDED,0xFD8E,0xFC58,0xFC22,0xFC9C,0xFC42,0xFD0C,0xFD6F,0xFF3A,0xFDDA,0xFE93,0xFE89,0xFB2F,0xFE84):
                if pc==0xFDED: sc.put(chr(cpu.a&0x7F) if (cpu.a&0x7F)!=13 else '\r')
                elif pc==0xFD8E: sc.put('\r'); cpu.a=0x8D
                elif pc==0xFDDA: [sc.put(c) for c in '%02X'%cpu.a]
                elif pc==0xFC58: sc.clear(); cpu.a=0xA0; cpu.y=0
                elif pc==0xFC22: sc.r=m[0x25]; sc.c=m[0x24]
                elif pc==0xFC9C:
                    for c in range(sc.c,40): sc.b[sc.r][c]=' '
                elif pc==0xFC42:
                    for c in range(sc.c,40): sc.b[sc.r][c]=' '
                    for r in range(sc.r+1,24): sc.b[r]=[' ']*40
                elif pc in (0xFD0C,0xFD6F):
                    s.shots.append(sc.text())
                    if not s.keys: raise Exception('fim')
                    k=s.keys.pop(0)
                    if pc==0xFD6F:
                        t=k[1:]
                        for i,c in enumerate(t): m[0x200+i]=ord(c)|0x80
                        m[0x200+len(t)]=0x8D; cpu.x=len(t)
                        for c in t: sc.put(c)
                        sc.put('\r')
                    else:
                        cpu.a=ord(k)|0x80; cpu.y=0x27
                m[0x24]=sc.c; m[0x25]=sc.r
                s.rts(); continue
            cpu.step()
            if pc in (): pass
        return ''
def tour(tecla):
    hd=hd_padrao(); mkdir(hd,'/HD/IMG')
    put(hd,'/HD/IMG/T1.PO',formata('T1',280),6,0)
    put(hd,'/HD/IMG/NIB.DSK',bytes(232960),6,0)
    dd=novo_vol('DADOS',0x60,280)
    k=[' ',tecla]
    k+=['1',RET,DN,DN,RET,RET,'s',' ']
    k+=['2',RET,DN,DN,RET,RET,'1','s',' ']
    k+=['6',RET,DN,DN,RET,RET,'s','B',' ']
    k+=['6',RET,DN,DN,RET,DN,RET,' ']
    k+=['5',RET,DN,DN,RET,RET,'>1x','>novo','1','>','1','s',' ']
    k+=['4',DN,RET,RET,'>grande','4','>','s',' ']
    k+=['3',RET,DN,DN,RET,RET,'s',' ']
    k+=['1',DN,RET,RET,'s',' ']
    sim=TSim([hd,dd],k,0x70,'/HD/UTIL/')
    try: sim.run()
    except Exception as e: pass
    return sim
for tecla in 'PES':
    sim=tour(tecla)
    seen=[]
    for sh in sim.shots:
        if sh not in seen: seen.append(sh)
    print('######## idioma',tecla,'telas',len(seen))
    print('quebras de linha (40 cheias):'); [print('   [%s]'%w) for w in sorted(set(sim.scr.wraps))]
    open('/tmp/telas_%s.txt'%tecla,'w').write('\n\n'.join('+'+'-'*40+'+\n'+'\n'.join('|'+l+'|' for l in x.split('\n')) for x in seen))
