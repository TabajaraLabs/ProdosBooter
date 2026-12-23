# HANDOFF — ProdosBooter (PRODBOOT.SYSTEM para Apple II)

Versão 6 deste handoff — 23/12/2026. Serve para retomar o trabalho numa conversa nova. Substitui o HANDOFF_v5, que está em `arquivo/`.

## 1. Estado

**PRODBOOT.SYSTEM v3** está pronto e **testado no Apple IIe real, Enhanced (pela serial) e não Enhanced (6502 original, 23/12/2026: a opção 2 trocou o ProDOS 2.0.3 pelo 2.4.3)**. Tem **português, inglês e espanhol** no mesmo programa (teclas P, E, S na última linha do menu). A v3 está **publicada no GitHub** (commit `6c4c6e0`, 29/11/2026 19:30; a v2 é o `d6b7856`). A ideia de embutir PRODOS/BASIC.SYSTEM comprimidos foi **abandonada**. Ver `PROXIMA_VERSAO_v5.pdf`.

Menu:
1. **Instalar bootblock.** Lê o bloco 0 de volta para conferir; o `/RAM` não guarda o bloco 0 e dá erro $F5.
2. **Incluir arquivos de sistema:** PRODOS + BASIC.SYSTEM, + Bitsy Bye ou só PRODOS. Oferece fazer o lançador ser o que inicializa.
3. **Capturar bootblock.**
4. **Criar imagem vazia.**
5. **Criar imagem inicializável.**
6. **Informações**, com *TROCAR O QUE INICIALIZA*.

ESC volta ao ProDOS.

## 2. Decisões e pedidos do autor (29/11/2026)

- Só Apple II. Sem parâmetros. Sem exigir expansão de memória (pedido cancelado). Sem imagem de 32 MB.
- **Textos:**
  - "inicializa"/"inicializar"/"inicializável", nunca "boota"/"bootável";
  - o bootblock aparece como `PRODOS (PADRAO)` ou `PRODOS (VARIANTE)`;
  - a 1ª linha do menu é `PRODBOOT V3        (C)2026 TABAJARA LABS`, ocupando as 40 colunas.
- **Nenhuma linha pode passar de 40 colunas.**
  - Uma linha de exatamente 40 caracteres **não leva CR**, porque o Apple já pula de linha sozinho.
  - Mensagens de erro: no máximo 27 caracteres, porque vão depois de `  ERRO $xx: `.
- **Idiomas (v3):**
  - todo texto que aparece na tela fica nos 3 idiomas;
  - `jsr PRINTL` + `.word pt,en,es` (strings T000…T2xx no fim do fonte, antes do BOOTINT);
  - erros: `Exx: .word Exx_0,Exx_1,Exx_2`, que o PRERR resolve com LSELP;
  - linhas especiais do navegador: SPECV/SPECF, também triplas;
  - LANG: 0 pt, 1 en, 2 es; começa sempre em 0;
  - textos neutros ("> ", ": ", "----") continuam em PRINTI.
  - **Regras:** linha até 40 colunas; pergunta (S/N) com até 29 caracteres antes (cabe " (S/N)? SIM"); erro até 27. Conferir com `tela40_v1.py`.
- O ProDOS 2.4.x **não é oficial da Apple**. O autor assume a distribuição dos arquivos de sistema (uso não comercial).

## 3. Onde está tudo

- **Pasta:** `C:\Users\Alexandre\Documents\Claude\Apple II\ProDOS_InstBoot`. No device_bash fica em `$HOME/mnt/Claude/Apple II/ProDOS_InstBoot`; normalmente a pasta conectada é `Documents/Claude` inteira.
- **GitHub:** https://github.com/TabajaraLabs/ProdosBooter, branch `main`, último commit `6c4c6e0` (v3) mais o commit deste handoff. A pasta local e o repositório estavam idênticos (MD5 de todos os arquivos conferido). Ainda não há "release" no GitHub; o autor perguntou como fazer uma com o `prodboot_v3.po`.
- **Raiz:**
  - fonte `prodboot_v3.s`, `prodboot.cfg`, `bootblock.bin`;
  - binário `PRODBOOT_v3.SYSTEM` (22.717 bytes, $2000-$78BC; limite $8FFF, `prodboot.cfg` com size $7000);
  - disco `prodboot_v3.po`, 140K inicializável, com PRODOS, PRODBOOT.SYSTEM (1º .SYSTEM), BASIC.SYSTEM e QUIT.SYSTEM;
  - `prodboot_v3.lst/.map`;
  - testes `testa_prodboot_v3.py` e `prodosvol.py`, com saída em `teste_prodboot_v3_saida.txt` (15 cenários);
  - `fixbr_v1.py`, que corrige desvios fora de alcance; rode depois de editar e antes de montar;
  - `LEIA-ME_PRODBOOT_v3`, `README`, `PROXIMA_VERSAO_v5` (.md + .pdf) e este HANDOFF;
  - `tools/` com `pb_host_v1.py` e `atpg_host.py`.
- **Fora do git:**
  - `ProDOS_2_4_3.po`, `IC_Tester_ProDOS_v12.po`;
  - `serial.log`, `envio/`, `telas/`;
  - `teste_v2/`, com o binário que foi carregado pela serial.
- **`arquivo/`:** INSTBOOT v1–v4, PRODBOOT v1–v2, PROXIMA_VERSAO v1–v4, HANDOFF v1–v5, README_v4, README_prodboot_v1, README_prodboot_v2.
- **`PC/`:** PRODBOOT para PC v4, congelado. O `PC/embed_v4.h` é usado pelo teste, porque traz o PRODOS, o BASIC.SYSTEM e o QUIT.SYSTEM reais.

## 4. Regras do autor
- Versão no nome de tudo (`_vN`). Na raiz, só a versão corrente; as antigas vão para `arquivo/`, **movendo, nunca apagando**.
- Pedir autorização antes de apagar.
- Todo `.md` tem PDF ao lado, menos os HANDOFF.
- Atualizar todos os arquivos do projeto a cada mudança.
- Respostas longas e didáticas, em português.

## 5. Ferramentas (o ambiente do Claude não guarda nada)
```
git clone --depth 1 https://github.com/cc65/cc65.git && make -C cc65 -j8 bin
curl -sSL -o ac.jar https://github.com/AppleCommander/AppleCommander/releases/download/1.9.0/AppleCommander-ac-1.9.0.jar
pip install py65 --break-system-packages
```
- **Montar:**
  ```
  python3 fixbr_v1.py prodboot_v3.s      # (variavel CA65 = caminho do ca65)
  ca65 prodboot_v3.s -o prodboot_v3.o -l prodboot_v3.lst
  ld65 -C prodboot.cfg prodboot_v3.o -o PRODBOOT_v3.SYSTEM -m prodboot_v3.map
  ```
- **Disco:** use os comandos do LEIA-ME (AppleCommander), depois copie o `bootblock.bin` para os primeiros 512 bytes da imagem.
- **Testes:** `AC_JAR=... python3 testa_prodboot_v3.py`. Leva alguns minutos.
- **PDF:** `pandoc -f gfm-tex_math_dollars X.md -s -c estilo.css --metadata pagetitle=X -o X.html && wkhtmltopdf -s A4 X.html X.pdf`.

## 6. Teste no Apple IIe real, pela serial (funciona; usado em 29/11/2026)
- **Hardware:**
  - Super Serial no slot 1, COM9 a 19200 8N2;
  - BOOTI e CFFA, com volumes `/SAN32` S7,D1 (raiz cheia, com 51 entradas usadas) e `/PRODBOOT` S5,D1 (140K);
  - `/RAM` em S3,D2 e mais `/PATCH` (dois), `/TOTAL.REPLAY`, `/ROM`, `/GAMES`.
  - A ordem da lista de volumes muda; confira com `{SNAP}` antes de contar setas.
- **O autor:**
  1. abre `pontes\ponte_serial_prodboot_v1.bat` (ponte v7, a mesma do AppleTree);
  2. no IIe, roda o SM: `IN#1`, `PR#1`, `BLOAD ATLOADER` (loader v2 em $0300), `CALL -151`.
- **O Claude** grava `envio/tNN.txt`:
  ```
  #raw
  #atpg upload teste_v2\PRODBOOT_v3.SYSTEM
  #atpg run
  #pause 5
  #atpg keys {RET}{WAIT}4{WAIT}{SNAP}
  ```
  Depois lê `serial.log` e `telas/tela_*.txt`. Um `keys` com dois `{SNAP}` grava os dois no mesmo arquivo de tela.
  - O upload funciona com o PRODBOOT rodando, porque o `$1C` volta ao loader.
  - Sempre `{WAIT}` entre as teclas, porque a SSC guarda 1 byte só.
  - `{TIME}` mede as fases da criação de imagem: marcas $11+A/Z/C/F.
- **Modo de teste** (só com o loader v2 residente, "AT" em $0303 e JMP em $0308):
  - o KSW aponta para SERKEY, que lê o teclado e a serial;
  - `$1E` manda a tela;
  - `$1C` e Ctrl-Reset voltam ao loader.
- **Medido:** criar 140K .PO em `/SAN32/ADTPRO` levou 9,7 s, dos quais 8,8 s foram os zeros (cerca de 30 ms por bloco no dispositivo).
  - Ficou lá o `TESTE1.PO`, vazio; o autor pode apagar.
  - Sem querer, o `/SAN32` passou a inicializar o QUIT.SYSTEM em vez do ATPG.SYSTEM. Foi trocado à mão ou em algum teste; o autor sabe e pode trocar de volta pela opção 6.

## 7. Como o programa funciona (pontos da v2 e da v3)
- **Cache de trilha** (TIO, só arquivo de imagem): CACHE=$6000, 4 KB = 8 blocos.
  - CTRK guarda a trilha (16 bits, $FFFF = nenhuma); CDIRTY marca o cache alterado.
  - CSETUP calcula a posição TOFF + T*4096 e o tamanho min(8, TBLKS-8T) blocos.
  - Na ordem DOS, as metades do bloco vão para os setores PO2DO[k*2+h] da trilha.
  - CFLUSH grava a trilha no WBOOT, depois de cada WRITEFILE, no SWAPNAME e no TCLOSE. O TCLOSE devolve o erro do flush.
  - CINVAL é chamado no TOPEN, ao trocar de ordem PO/DO e no CREATE.
- **CREATE:**
  - zeros de 16 KB (ZPAGES=$40) a partir de FBUF;
  - antes de destruir ou criar: espaço (NEEDC = dados + 1 se 2MG + índices + 1 de folga, contra AVAIL = total − usados + REPB do arquivo substituído) e ROOTCHK (raiz cheia: lê o diretório pelo BUNIT do navegador).
- **SYSCHOOSE/SYSLIST/SWAPNAME:** lista os SYS `*.SYSTEM` da raiz (em FBUF, 16 bytes cada) e troca as duas entradas de 39 bytes.
  - Num volume montado, a gravação do diretório é feita bloco a bloco, sem arquivo aberto.
- **WBOOT:** grava, lê de volta e compara (CMPBOOT). Se for diferente, dá ERR_NB0=$F5.
- **Navegador sem piscar:**
  - na 1ª vez, HOME (BCLR); depois, VTAB no topo e reescrita linha a linha com CLRCR (CLREOL+CROUT) e CLREOP no fim;
  - o slot/drive fica na coluna SDCOL=20 (via CH).
- **v3, memória:**
  - CACHE e ENTS ficam em $9000, ZBUF (zeros, 4 KB) em $A000 e SLBUF (nomes dos .SYSTEM) em $B000. Não existe mais FBUF.
  - LOADSRC só abre a origem (SRCREF, IOBUF2) e guarda SRCPATH.
  - WRDATA lê o bloco IBI (SET_MARK só fora de sequência, via SRCNEXT).
  - SAVEFILE copia 512 bytes por vez com SRCREAD.
  - SRCCLOSE é chamado depois de cada arquivo e no NEXT.
  - SAVEFILE pula quando o destino é a própria origem.
- **PRINTL:** ponteiro próprio LPTR=$1D, porque o PTR2 é usado por quem chama. Textos com mais de 256 bytes (o menu) são tratados com `inc LPTR+1`.
- **Lição:** o CROUT da ROM devolve A=$8D. Nunca usar A depois de um CROUT. O simulador agora imita isso, e também o HOME e o Y do KEYIN.

## 8. Próximo passo
- **v3:** compressão dos arquivos de sistema (ver PROXIMA_VERSAO_v5).
- Falta testar num II+.
