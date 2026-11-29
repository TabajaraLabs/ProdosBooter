# HANDOFF — ProdosBooter (PRODBOOT.SYSTEM para Apple II)

Versão 2 deste handoff — 29/11/2026. Serve para retomar o trabalho numa conversa nova. Substitui o HANDOFF_v1, que está em `arquivo/`.

## 1. O que é o projeto

**PRODBOOT.SYSTEM v1** é um utilitário **ProDOS 8 para Apple II** (6502, assembly ca65). Ele torna bootáveis volumes e **arquivos de imagem** ProDOS e cria imagens de disquete. É o sucessor do INSTBOOT.SYSTEM v1–v4, que está em `arquivo/`.

Menu:
1. **Instalar bootblock.**
2. **Incluir arquivos de sistema:** PRODOS + BASIC.SYSTEM, PRODOS + Bitsy Bye (QUIT.SYSTEM) ou só PRODOS.
3. **Capturar bootblock** para o arquivo `BOOTBLOCK`.
4. **Criar imagem vazia** (`.PO`/`.DSK`/`.2MG`, 140K ou 800K) em qualquer pasta.
5. **Criar imagem bootável**, idem.
6. **Informações** sobre o alvo.

ESC volta ao ProDOS.

Nas opções 1, 2, 3 e 6, o **navegador** escolhe o alvo: `<TODO O VOLUME>` ou um arquivo de imagem em qualquer pasta. Nas opções 4 e 5, escolhe a pasta (`<GRAVAR AQUI>`).

O PRODBOOT para PC (DOS/Windows) está **congelado na v4**, na pasta `PC/`. Não mexer nele, a não ser que o autor peça.

## 2. Decisões em vigor (29/11/2026)

- Só o Apple II. Numeração recomeçou em v1 com o nome PRODBOOT.
- **Sem `PRODBOOT ?`** e sem parâmetros: o programa é só por menu.
- Navegador próprio. Não deu para aproveitar o Bitsy Bye: o código-fonte não é público, e ele é um lançador de $300 bytes, otimizado e preso ao ProDOS 2.4.
- O ProDOS 2.4.x **não é oficial da Apple**: é da comunidade (John Brooks e colaboradores). O bootblock é da Apple.
- O autor autoriza e assume a inclusão dos arquivos de sistema (uso não comercial).
- Lembretes do que vem depois: `PROXIMA_VERSAO_v3.pdf`. O principal é **testar num Apple II real ou num emulador**.

## 3. Onde está tudo

- **Pasta de trabalho (Windows):** `C:\Users\Alexandre\Documents\Claude\Apple II\ProDOS_InstBoot`.
  - No início da sessão, pedir acesso a ela.
  - No device_bash, ela aparece como `$HOME/mnt/Claude/Apple II/ProDOS_InstBoot` (ou `$HOME/mnt/ProDOS_InstBoot`).
- **GitHub:** https://github.com/TabajaraLabs/ProdosBooter, branch `main`, último commit `f7d5267` (INSTBOOT v4 + PC v4). **O PRODBOOT.SYSTEM v1 ainda NÃO foi publicado.** Só publicar quando o autor pedir.
- **Base de conhecimento:** `E:\Arvore do Conhecimento`.

### Raiz da pasta (versão corrente)
| Arquivo | O que é |
|---|---|
| `prodboot_v1.s` | Fonte 6502 (ca65), arquivo único com os desvios longos já corrigidos |
| `prodboot.cfg` | ld65: carga em $2000, máximo de $4000 bytes |
| `bootblock.bin` | Bootblock embutido (`.incbin`) |
| `PRODBOOT_v1.SYSTEM`, `prodboot_v1.po` | Binário (13.027 bytes) e imagem 140K |
| `prodboot_v1.lst/.map` | Listagem e mapa |
| `testa_prodboot_v1.py`, `prodosvol.py`, `teste_prodboot_v1_saida.txt` | Simulador e resultado: 10 cenários OK |
| `fixbr_v1.py` | Corrige desvios fora de alcance no fonte |
| `LEIA-ME_PRODBOOT_v1.md/.pdf` | Documentação do usuário |
| `README.md/.pdf` | Página do GitHub |
| `PROXIMA_VERSAO_v3.md/.pdf` | Lembretes |
| `HANDOFF_v2.md` | Este arquivo |
| `ProDOS_2_4_3.po`, `IC_Tester_ProDOS_v12.po` | Imagens de entrada, **fora do git** |
| `arquivo/` | INSTBOOT v1–v4 e seus LEIA-ME, testes v4, PROXIMA_VERSAO v1–v2, HANDOFF_v1 |
| `PC/` | PRODBOOT para PC v4 (congelado). O `PC/embed_v4.h` é usado pelo teste (traz os dados reais de PRODOS, BASIC e QUIT) |

## 4. Regras do autor (seguir sempre)

- **Versão no nome** de tudo que for gerado (`_v1`, `_v2`...). Cada alteração ganha um número novo.
- Na **raiz, só a versão corrente**; as anteriores vão para `arquivo/`, **movendo, nunca apagando**.
- **Pedir autorização antes de apagar** qualquer arquivo.
- Todo `.md` tem **PDF ao lado**, menos os HANDOFF.
- **Atualizar todos os arquivos** (LEIA-ME, README) a cada mudança.
- Respostas **longas e didáticas**, em português.

## 5. Recriar as ferramentas

```
git clone --depth 1 https://github.com/cc65/cc65.git && make -C cc65 -j8 bin
curl -sSL -o ac.jar https://github.com/AppleCommander/AppleCommander/releases/download/1.9.0/AppleCommander-ac-1.9.0.jar
pip install py65 --break-system-packages
```
- **Montar:**
  ```
  ca65 prodboot_v1.s -o prodboot_v1.o -l prodboot_v1.lst
  ld65 -C prodboot.cfg prodboot_v1.o -o PRODBOOT_v1.SYSTEM -m prodboot_v1.map
  java -jar ac.jar -pro140 prodboot_v1.po PRODBOOT
  java -jar ac.jar -p prodboot_v1.po PRODBOOT.SYSTEM SYS 0x2000 < PRODBOOT_v1.SYSTEM
  ```
- **Desvios fora de alcance:** o ca65 dá *Range error* quando um `beq`/`bcc` etc. passa de ±127 bytes. O `fixbr_v1.py`, que está na raiz, corrige sozinho: troca cada desvio longo por desvio invertido + `jmp`, com rótulos anônimos `:+`. Ele monta, lê as linhas com erro e repete até não sobrar nenhum. Rode `python3 fixbr_v1.py prodboot_v1.s` depois de editar e antes de montar. O caminho do ca65 está no próprio script.
- **Testes:** `AC_JAR=/caminho/ac.jar python3 testa_prodboot_v1.py`. Precisa de `prodosvol.py`, `bootblock.bin` e `PC/embed_v4.h`. Leva alguns minutos, porque as imagens de 800K são criadas byte a byte na CPU emulada.
- **PDF:** `pandoc -f gfm-tex_math_dollars X.md -s -c estilo.css -o X.html && wkhtmltopdf -s A4 X.html X.pdf`.

## 6. Como o programa funciona por dentro

### Mapa de memória
```
$0800 IOBUF   E/S do arquivo de imagem (alvo)   $1C00 IOBUF2  E/S da origem e das pastas
$0C00 SRCBLK  bootblock em uso                  $0E00 TBLK    bloco 0 do alvo
$1000 ONLBUF  ON_LINE                           $1100 SRCDIR / $1150 ROOTDIR / $1168 DSTDIR / $1180 PATH
$1200 BMBUF   bitmap (1 bloco por vez)          $1400 DIRBUF  diretório    $1600 IDXBUF  índice
$1800 BLKB / $1A00 BLKA  blocos de trabalho
$2000-$52E2  programa (limite $5FFF)
$6000 ENTS    itens do navegador (190 x 20 bytes)
$7000 FBUF    arquivo de sistema em gravação (até $4F páginas = 20.224 bytes)
```

### Estrutura do fonte (na ordem do arquivo)
1. **Principal:** constantes, macros JCS/JCC, START (localiza arquivos, bootblock), MAIN (menu), NEXT.
2. **Navegador:** BROWSE(A=modo), BLOAD (ON_LINE ou leitura da pasta por OPEN/READ de 512 bytes), BADD, BDRAW, ISIMG.
   - Cada item tem 20 bytes: tipo (0 volume, 1 pasta, 2 imagem, 3 especial), nome no byte +1, unidade no +17.
3. **FS próprio (só para arquivos de imagem):**
   - TOPEN detecta o formato (2IMG, 140K PO/DO, múltiplo de 512, NIB) e chama VOLCHK;
   - TREAD/TWRITE via TIO: num volume, READ/WRITE_BLOCK; numa imagem, SET_MARK + READ/WRITE, com dois meio-blocos na ordem DOS (tabela PO2DO);
   - bitmap: BMLOAD/BMFLUSH, ALLOCB, BMFREE, COUNTFREE;
   - DIRFIND (procura nome e anota entrada livre, primeiro .SYSTEM), DELENTRY (seedling/sapling/tree), WRITEFILE (seedling/sapling), MKENTRY, FCOUNT.
4. **Operações:**
   - OPBOOT, OPSYS → SYSINST, OPCAPT, OPINFO (VERSCAN acha "PRODOS [8 ]V");
   - BBOFFER oferece o bootblock quando falta. Numa imagem, isso só acontece **depois** de conferido o espaço.
5. **Criação:** CREATE (nome → tipo → volume → lançador → confirma), enche de zeros, grava bloco 0, diretório 2–5 e bitmap 6. Na opção 5, chama VOLCHK + SYSINST com ASKQ=0.
6. **Rotinas da v4:** GETDIRS, LOADFILE (agora só anota o tamanho, exceto do BOOTBLOCK), SAVEFILE, PRINTI, YESNO, PRERR etc.; VALNAME.
7. **Dados:** variáveis, tabelas, blocos de parâmetros do MLI, mensagens de erro ($F0 grande, $F1 boot, $F2 formato, $F3 NIB, $F4 espaço).

### Decisão importante: volume x imagem
- **Volume montado:** os arquivos vão **pelo MLI** (SAVEFILE: CREATE/WRITE). O programa nunca escreve bitmap ou diretório por bloco num volume montado, porque o ProDOS guarda o bitmap em memória e ficaria desatualizado. Por bloco, só o bloco 0.
- **Arquivo de imagem:** usa o FS próprio, porque o ProDOS não enxerga o que há dentro do arquivo.

### Simulador (`testa_prodboot_v1.py` + `prodosvol.py`)
- `ProVol` é um volume ProDOS real em memória: diretórios, bitmap, seedling/sapling/tree, create/write/destroy, subpastas. Funções `formata`, `po2do`/`do2po`, `mk2mg`.
- O MLI é emulado sobre o ProVol:
  - ON_LINE, READ/WRITE_BLOCK (WRITE só no bloco 0; o teste falha se houver outro), GET/SET_FILE_INFO, CREATE (inclusive pasta), DESTROY, OPEN (arquivo, pasta, volume), READ (dá $4C no fim), WRITE, SET_MARK, GET_EOF, CLOSE, GET_PREFIX, QUIT;
  - os dados de um arquivo aberto ficam num buffer e são gravados no CLOSE.
- **Teclas:**
  - um caractere por tecla, ou `'>texto'` para uma linha de GETLN;
  - setas: ↓ = `'\n'`, ↑ = `'\x0b'`; RETURN = `'\r'`; ESC = `'\x1b'`.
- Depois de cada cenário, o volume é salvo como `.po` e conferido pelo AppleCommander. A conferência cobre nome, total, blocos livres (comparados com o bitmap) e arquivos byte a byte.

## 7. Testes que só o autor pode fazer
- Rodar num Apple II real, ou em AppleWin/MAME com ProDOS de verdade. O programa nunca rodou fora do simulador.
- Em especial:
  - setas no II+ (só ← →);
  - imagem dentro da partição de 32 MB;
  - opção 1 no próprio volume;
  - tempo para criar 800K.

## 8. Próximo passo
- Esperar o retorno dos testes do autor; o que precisar corrigir vira o **PRODBOOT v2**.
- Publicar o v1 no GitHub **só quando ele pedir**. Antes de publicar:
  - conferir o MD5 de cada arquivo contra a pasta local;
  - remover do repositório os arquivos do INSTBOOT v4 que saíram da raiz (no git, com `git mv` para `arquivo/`).
