import subprocess, re, sys, os
INV={'bne':'beq','beq':'bne','bcc':'bcs','bcs':'bcc','bpl':'bmi','bmi':'bpl','bvc':'bvs','bvs':'bvc'}
f=sys.argv[1]   # uso: python3 fixbr_v1.py fonte.s  (CA65 em /home/claude/cc65/bin ou ajuste abaixo)
for it in range(30):
    r=subprocess.run([os.environ.get('CA65','/home/claude/cc65/bin/ca65'),f,'-o','/tmp/x.o'],capture_output=True,text=True)
    errs=[int(m.group(1)) for m in re.finditer(r':(\d+): Error: Range error',r.stderr)]
    other=[l for l in r.stderr.splitlines() if 'Error' in l and 'Range error' not in l]
    if other: print('\n'.join(other)); sys.exit(1)
    if not errs: print('ok apos',it,'passadas'); break
    L=open(f).read().split('\n')
    for n in sorted(set(errs),reverse=True):
        line=L[n-1]
        m=re.match(r'^(\s*)(@?\w+:\s*)?(b(?:ne|eq|cc|cs|pl|mi|vc|vs))\s+(\S+)(.*)$',line,re.I)
        if not m: print('nao sei corrigir:',n,line); sys.exit(1)
        ind,lab,op,dest,rest=m.groups()
        lab=lab or ''
        new=[(lab.ljust(8) if lab else '        ')+'%s :+%s'%(INV[op.lower()],rest), '        jmp %s'%dest, ':']
        L[n-1:n]=new
    open(f,'w').write('\n'.join(L))
