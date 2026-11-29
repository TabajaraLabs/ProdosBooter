# PRODBOOT.SYSTEM — torna bootáveis discos e imagens ProDOS no Apple II

Versão atual do programa: **v1** (29/11/2026)

O PRODBOOT é o sucessor do **INSTBOOT.SYSTEM v4**, cujas versões v1 a v4 estão em `arquivo/`. A numeração recomeçou em v1 junto com o nome novo. É um utilitário ProDOS 8 (6502) que roda em Apple II+, IIe, IIc e IIgs. Funciona a partir de **qualquer volume e de qualquer pasta**: disquete 5,25", 800K ou partição de 32 MB (CFFA, Floppy Emu HD, BOOTI etc.), inclusive de uma partição que ainda não dá boot.

Novidades em relação ao INSTBOOT v4:
- **Navegador de volumes e pastas.**
- As opções 1, 2, 3 e 6 trabalham tanto sobre um **volume inteiro** quanto sobre um **arquivo de imagem** (`.PO`, `.DO`, `.DSK`, `.2MG`, `.2IMG`, `.HDV`) guardado em qualquer pasta.
- As imagens novas podem ser criadas **em qualquer pasta**, não só na raiz.

## Menu principal

```
PRODBOOT V1
========================================

  1) INSTALAR BOOTBLOCK

  2) INCLUIR ARQUIVOS DE SISTEMA
     (PRODOS + BASIC.SYSTEM OU BITSY BYE)

  3) CAPTURAR BOOTBLOCK

  4) CRIAR IMAGEM DE DISCO VAZIA

  5) CRIAR IMAGEM DE DISCO BOOTAVEL

  6) INFORMACOES DO VOLUME OU IMAGEM

  ESC) VOLTA AO PRODOS
```

1. **Instalar bootblock**: grava o código de boot (bloco 0, os 2 setores de boot, 512 bytes) no alvo.
2. **Incluir arquivos de sistema**: grava na raiz do alvo uma destas combinações:
   - `PRODOS` + `BASIC.SYSTEM`;
   - `PRODOS` + **Bitsy Bye** (`QUIT.SYSTEM`);
   - só o `PRODOS`.
3. **Capturar bootblock**: lê o bloco 0 do alvo e salva no arquivo `BOOTBLOCK`, na pasta do programa. A partir daí, é esse o bootblock em uso.
4. **Criar imagem de disco vazia**: cria um **arquivo de imagem** de disquete (`.PO`, `.DSK` ou `.2MG`, 140K ou 800K) já formatado em ProDOS, na pasta escolhida.
5. **Criar imagem de disco bootável**: o mesmo, já com o bootblock, o `PRODOS` e o `BASIC.SYSTEM` ou o Bitsy Bye.
6. **Informações**: mostra o seguinte sobre o alvo, sem alterar nada:
   - blocos livres;
   - estado do bootblock;
   - presença e versão dos arquivos de sistema;
   - qual `.SYSTEM` roda no boot.

## O navegador

Nas opções 1, 2, 3 e 6, ele escolhe o **alvo**. Nas opções 4 e 5, escolhe a **pasta** onde a imagem vai ser criada.

```
ESCOLHA O VOLUME OU O ARQUIVO DE IMAGEM
/HD/IMG
----------------------------------------
  T1.PO
> T2.DSK
  T3.2MG
----------------------------------------
SETAS: MOVE  RETURN: ESCOLHE  ESC: VOLTA
```

| Tecla | Faz |
|---|---|
| ↑ ← ou `I` `J` | sobe na lista |
| ↓ → ou `M` `K` | desce na lista (as quatro setas servem, inclusive no Apple II+, que só tem ← e →) |
| RETURN | entra no volume/pasta, ou escolhe o item |
| ESC | volta um nível; na lista de volumes, volta ao menu |
| `R` | relê a lista de volumes (depois de trocar um disquete) |

O que aparece em cada nível:
- **Primeiro nível:** os volumes on-line, com slot e drive.
- **Dentro de um volume ou pasta:** as subpastas (com `/` antes e depois do nome) e, na escolha de alvo, só os arquivos com extensão de imagem.
- **Linha especial `<TODO O VOLUME>`:** fica no topo da raiz de um volume e escolhe o volume inteiro como alvo.
- **Linha especial `<GRAVAR AQUI>`:** nas opções 4 e 5, fica no topo de cada pasta e escolhe a pasta atual.

A lista mostra 16 linhas por vez e rola quando o cursor passa da borda. Cabem até 190 itens por pasta.

## Alvos: volume inteiro ou arquivo de imagem

| Alvo | Como o programa grava |
|---|---|
| **Volume inteiro** | O bootblock vai por `WRITE_BLOCK`, no bloco 0. Os arquivos vão pelo próprio ProDOS (`CREATE`/`WRITE`), como no INSTBOOT v4. Assim o bitmap que o ProDOS guarda na memória continua correto. |
| **Arquivo de imagem** | O programa tem suas próprias rotinas de sistema de arquivos ProDOS: diretório raiz, bitmap e arquivos seedling/sapling. Ele lê e grava o arquivo de imagem bloco a bloco (`SET_MARK`/`READ`/`WRITE`). O ProDOS só vê um arquivo comum sendo alterado. |

Formatos de imagem reconhecidos. O formato é decidido pelo conteúdo, não só pela extensão:

| Formato | Como é reconhecido |
|---|---|
| **2IMG** (`.2MG`, `.2IMG`) | Cabeçalho `2IMG`. Usa o início e o tamanho dos dados do cabeçalho. Aceita ordem ProDOS e ordem DOS. |
| **140K** (`.DSK`, `.DO`, `.PO`) | Arquivo de 143.360 bytes. O programa testa as duas ordens (ProDOS e DOS) e fica com a que tem um diretório ProDOS válido no bloco 2. |
| **Ordem ProDOS** (`.PO`, `.HDV`) | Qualquer outro tamanho múltiplo de 512 bytes (800K, HD etc.), até 16 MB (o limite de um arquivo no ProDOS). |
| **`.NIB`** (232.960 bytes) | Recusado: *IMAGEM .NIB NAO E SUPORTADA*. |
| **Outros** (DiskCopy e tamanhos estranhos) | Recusados: *FORMATO DE IMAGEM NAO SUPORTADO*. |

Em todos os casos, o bloco 2 precisa ter um diretório de volume ProDOS válido. Para trabalhar com `.NIB`, DiskCopy ou imagens de 32 MB, use o PRODBOOT para PC (v4, pasta `PC/`, congelado).

## De onde vem o bootblock

Por ordem de prioridade:

1. **Arquivo `BOOTBLOCK`** na pasta do programa (512 bytes). A opção 3 o grava como BIN.
2. **Cópia embutida** no programa: o bootblock padrão da Apple, tirado de um disco com ProDOS 8 **V1.9**. Procura o arquivo `PRODOS` na raiz e mostra `*** UNABLE TO LOAD PRODOS ***` se não achar.

Os dois são **validados**: o 1º byte tem de ser `$01` e o bloco tem de conter o texto `PRODOS`. O bloco 0 que o AppleCommander grava também começa com `$01`, mas só mostra uma mensagem e não carrega nada. Um `BOOTBLOCK` inválido é ignorado, com aviso.

O bootblock do ProDOS é **genérico**: serve para Disk II e para qualquer dispositivo de bloco (SmartPort, CFFA, 3,5", HD).

## De onde vêm PRODOS, BASIC.SYSTEM e QUIT.SYSTEM

1. Da **pasta do programa** (prefixo atual);
2. se não estiverem lá, da **raiz do volume** do programa.

Na partida o programa **só localiza** os arquivos e anota tamanho e atributos. Cada um é lido na hora de gravar, num buffer de até 20.224 bytes em $7000. Com isso o programa pode ter 13 KB e ainda sobra memória. O ProDOS 2.4.3 (17.128 bytes), o BASIC.SYSTEM 1.7 (10.240) e o QUIT.SYSTEM (56) cabem.

O `QUIT.SYSTEM` (56 bytes, do ProDOS 2.4) é o lançador do **Bitsy Bye**. O programa de verdade fica dentro do próprio `PRODOS` 2.4.

## Como usar

1. Copie o `PRODBOOT.SYSTEM` para qualquer pasta, por exemplo `/HD32/UTIL/`. Deixe o `PRODOS`, o `BASIC.SYSTEM` e o `QUIT.SYSTEM` na mesma pasta ou na raiz desse volume.
2. Rode o programa: pelo Bitsy Bye, ou com `-PRODBOOT.SYSTEM` no BASIC.SYSTEM. Com o BASIC.SYSTEM, ajuste antes o `PREFIX` para a pasta do programa.
3. A tela inicial mostra a pasta do programa, o bootblock em uso e onde cada arquivo de sistema foi achado. Tecle algo para ir ao menu.

### Opção 1 — instalar bootblock
- Alvo sem boot, ou com o bloco 0 de um formatador: pergunta *GRAVAR O BOOTBLOCK*.
- Alvo com bootblock igual ao em uso: avisa e não grava.
- Alvo com outro bootblock ProDOS: pergunta se substitui.
- Depois de gravar, avisa se falta o `PRODOS` na raiz.
- O alvo pode ser o **próprio volume do programa**. É assim que se torna bootável a partição de 32 MB onde o PRODBOOT está.

### Opção 2 — incluir arquivos de sistema
```
INCLUIR:
  1) PRODOS + BASIC.SYSTEM
  2) PRODOS + BITSY BYE (QUIT.SYSTEM)
  3) SO O PRODOS
ESCOLHA (ESC=CANCELA):
```
- Só aparecem as combinações cujos arquivos foram encontrados.
- Se o alvo não tiver bootblock ProDOS, oferece instalar também.
- Se um arquivo já existir, pergunta se substitui (destrava antes de apagar).
- Preserva tipo, aux type, permissões e datas dos originais.
- **Imagem:** antes de gravar qualquer coisa, o programa calcula o espaço necessário. Conta os blocos dos arquivos novos, menos os dos arquivos que serão substituídos, e as entradas livres do diretório raiz. Se não couber, mostra *PRECISA DE n BLOCOS; HA m* e *ESPACO INSUFICIENTE NO ALVO*, e a imagem não é alterada.
- **Volume:** grava pelo ProDOS. Se o disco encher, mostra *DISCO CHEIO* e apaga o arquivo incompleto.
- No fim, avisa se o primeiro `.SYSTEM` da raiz não for o lançador escolhido. O ProDOS executa no boot o **primeiro** `.SYSTEM` da raiz.

### Opção 3 — capturar bootblock
- Lê o bloco 0 do alvo, que pode ser um volume ou uma imagem. Se não for um boot ProDOS válido, recusa com *BLOCO 0 NAO E BOOT PRODOS*.
- Pede confirmação, passa a usar esse bloco e salva como `BOOTBLOCK` na pasta do programa. Se o arquivo já existir, pergunta se substitui.

### Opções 4 e 5 — criar imagem de disco
1. No navegador, entre na pasta desejada e escolha `<GRAVAR AQUI>`.
2. **Nome do arquivo**, sem extensão:
   - até 11 caracteres, começando com letra, só letras, dígitos e ponto;
   - minúsculas viram maiúsculas;
   - ENTER sem nome cancela.
3. **Tipo:**

   | Tecla | Arquivo | Tamanho | Organização |
   |---|---|---|---|
   | 1 | `.PO` | 140K (5,25") | ordem ProDOS |
   | 2 | `.DSK` | 140K (5,25") | ordem DOS |
   | 3 | `.2MG` | 140K (5,25") | 2IMG, ordem ProDOS, cabeçalho de 64 bytes |
   | 4 | `.PO` | 800K (3,5") | ordem ProDOS |
   | 5 | `.2MG` | 800K (3,5") | 2IMG, ordem ProDOS |

4. **Nome do volume** dentro da imagem: ENTER usa o mesmo nome do arquivo.
5. Só na opção 5: **PRODOS + BASIC.SYSTEM** ou **PRODOS + Bitsy Bye**. Se só um dos lançadores estiver disponível, ele é usado sem perguntar.
6. Resumo e **confirmação**. Se o arquivo já existir, pergunta se substitui (destrava antes de apagar).

O que fica dentro da imagem:
- **Bloco 0:** o bootblock em uso. Mesmo a imagem vazia leva o bootblock.
- **Blocos 2–5:** diretório raiz, com nome do volume e data/hora do relógio do ProDOS.
- **Bloco 6:** bitmap.
- **Opção 5:** `PRODOS` e o lançador a partir do bloco 7.

| Imagem | Blocos livres — vazia | Com BASIC.SYSTEM | Com Bitsy Bye |
|---|---|---|---|
| 140K | 273 | 217 | 237 |
| 800K | 1593 | 1537 | 1557 |

Os arquivos ficam com estes tipos no ProDOS:
- `.PO` e `.DSK`: BIN ($06);
- `.2MG`: $E0 com aux $0130, que é o tipo registrado para 2IMG.

O volume de destino precisa ter espaço para o arquivo inteiro:
- 140K: cerca de 283 blocos;
- 800K: cerca de 1.608 blocos.

Se faltar espaço, aparece *DISCO CHEIO* e o arquivo incompleto é apagado. Durante a gravação aparece um ponto a cada 64 blocos.

### Opção 6 — informações
Exemplo:
```
ALVO: VOLUME /HD (S7,D1)
VOLUME: /HD  (4000 BLOCOS)

BLOCOS LIVRES: 3934
BOOTBLOCK    : PRODOS, IGUAL AO EM USO
PRODOS       : PRESENTE (V2.4.3)
BASIC.SYSTEM : PRESENTE
QUIT.SYSTEM  : PRESENTE
1O .SYSTEM   : BASIC.SYSTEM (RODA NO BOOT)
```
A versão do PRODOS é lida do próprio arquivo, procurando o texto `PRODOS 8 V…` ou `PRODOS V…`.

## Limitações e observações

- Só aparecem volumes que o `ON_LINE` reconhece como ProDOS.
- O bootblock lê só os **4 primeiros blocos do diretório raiz** (51 entradas) para achar o `PRODOS`. Numa raiz muito cheia, o arquivo copiado pode cair além disso.
- O PRODBOOT só grava arquivos na **raiz** das imagens. Na raiz de uma imagem, os arquivos gravados por ele são seedling ou sapling, até 128 KB. Para apagar um arquivo substituído, ele também entende o formato tree.
- Caminho completo máximo do ProDOS: 64 caracteres.
- **Ainda não testado num Apple II real nem em emulador com ProDOS de verdade.**

### Mapa de memória
```
$0800-$0BFF  buffer de E/S do ProDOS (arquivo de imagem)
$0C00-$0DFF  bootblock em uso
$0E00-$0FFF  bloco 0 do alvo
$1000-$10FF  buffer do ON_LINE
$1100-$11FF  pasta do programa, raiz, destino, pathname
$1200-$13FF  bitmap (1 bloco de cada vez)
$1400-$15FF  bloco de diretorio
$1600-$17FF  bloco de indice
$1800-$1BFF  blocos de trabalho A e B
$1C00-$1FFF  buffer de E/S do ProDOS (origem e pastas)
$2000-$52E2  programa (13.027 bytes; limite $5FFF)
$6000-$6EFF  itens do navegador (190 x 20 bytes)
$7000-$BEFF  arquivo de sistema sendo gravado (ate 20.224 bytes)
```

### Montagem
```
ca65 prodboot_v1.s -o prodboot_v1.o -l prodboot_v1.lst
ld65 -C prodboot.cfg prodboot_v1.o -o PRODBOOT_v1.SYSTEM -m prodboot_v1.map
java -jar AppleCommander-ac.jar -pro140 prodboot_v1.po PRODBOOT
java -jar AppleCommander-ac.jar -p prodboot_v1.po PRODBOOT.SYSTEM SYS 0x2000 < PRODBOOT_v1.SYSTEM
```
O `bootblock.bin` precisa estar na pasta do fonte, porque é incluído com `.incbin`. No Apple II, o arquivo deve se chamar `PRODBOOT.SYSTEM`.

### Testes
Comando: `python3 testa_prodboot_v1.py`. Ele precisa de:
- `pip install py65`;
- o AppleCommander;
- o `prodosvol.py` e o `bootblock.bin` na mesma pasta;
- o `PC/embed_v4.h`, de onde vêm o PRODOS 2.4.3, o BASIC.SYSTEM 1.7 e o QUIT.SYSTEM reais.

O teste roda o binário real numa CPU 6502 emulada. Desta vez, os volumes do simulador são **imagens ProDOS de verdade** (`prodosvol.py`), com diretórios, bitmap e arquivos seedling/sapling/tree. Assim, as chamadas de arquivo do MLI e as de bloco enxergam o mesmo disco. Depois de cada cenário, o **AppleCommander** confere o volume e as imagens. Saída em `teste_prodboot_v1_saida.txt`, com os 10 cenários OK:

- **A** — opções 4 e 5 em **todos os tipos** (.PO/.DSK/.2MG 140K, .PO/.2MG 800K): vazia, com BASIC.SYSTEM e com Bitsy Bye, numa subpasta. O AppleCommander confere:
  - nome e tamanho do volume;
  - blocos livres;
  - arquivos byte a byte;
  - bloco 0;
  - cabeçalho 2IMG.
- **B** — opções 1, 2 e 6 em imagens `.PO`, `.DSK` (ordem DOS) e `.2MG`. Inclui BASIC.SYSTEM e depois o Bitsy Bye, com substituição do PRODOS (apaga e regrava dentro da imagem).
- **C** — alvo volume inteiro: bootblock por bloco, PRODOS pelo MLI, informações.
- **D** — captura: bloco do AppleCommander recusado; captura válida salva como `BOOTBLOCK` e usada em seguida; recusa de substituir.
- **E** — erros: `.NIB`, tamanho estranho, imagem sem espaço (nada é alterado) e volume protegido.
- **F** — criar 800K num disco de 140K: *DISCO CHEIO* e o espaço volta.
- **G** — navegação: tecla inválida, `R`, ESC subindo níveis até sair.
- **H** — criar por cima de imagem existente e travada: recusar mantém, aceitar substitui.
- **I** — pasta com 25 imagens: rolagem da lista.
- **J** — imagem 2IMG em ordem DOS.

## Histórico
- **INSTBOOT v1–v4** (em `arquivo/`) — bootblock, arquivos de sistema, captura e criação de imagens de disquete; só volumes on-line.
- **PRODBOOT v1** (29/11/2026) — nome novo e numeração recomeçando:
  - navegador;
  - opções 1, 2, 3 e 6 sobre volume inteiro ou arquivo de imagem (`.PO`/`.DO`/`.DSK`/`.2MG`/`.HDV`);
  - opção 6 (informações);
  - opção 2 com escolha de BASIC.SYSTEM, Bitsy Bye ou só PRODOS;
  - imagens novas em qualquer pasta;
  - arquivos de sistema lidos na hora;
  - programa com 13 KB.

  (O PRODBOOT para PC v1–v4 é outro programa, abandonado e congelado na pasta `PC/`.)
