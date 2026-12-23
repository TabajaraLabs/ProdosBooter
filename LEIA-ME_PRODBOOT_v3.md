# PRODBOOT.SYSTEM — torna bootáveis discos e imagens ProDOS no Apple II

*[English](LEIA-ME_PRODBOOT_v3_en.md)*

Versão atual do programa: **v3** (29/11/2026)

O PRODBOOT é o sucessor do **INSTBOOT.SYSTEM v4**, cujas versões v1 a v4 estão em `arquivo/`. A numeração recomeçou em v1 junto com o nome novo. É um utilitário ProDOS 8 (6502) que roda em Apple II+, IIe, IIc e IIgs. Funciona a partir de **qualquer volume e de qualquer pasta**: disquete 5,25", 800K ou partição de 32 MB (CFFA, Floppy Emu HD, BOOTI etc.), inclusive de uma partição que ainda não dá boot.

Novidades da **v3** (testada no Apple IIe real, pela serial):
- **Três idiomas no mesmo programa: português, inglês e espanhol.** A última linha do menu principal mostra `(P)ORTUGUES  (E)NGLISH  E(S)PANOL`, e as teclas **P**, **E** e **S** trocam o idioma na hora: menus, perguntas, mensagens e erros. O programa sempre começa em português. Os textos seguem a regra de 40 colunas; uma ferramenta (`tela40_v1.py`) confere isso nos três idiomas.
- **Arquivos de sistema copiados aos poucos.** PRODOS, BASIC.SYSTEM e QUIT.SYSTEM passam da origem ao destino 512 bytes por vez, sem carregar o arquivo inteiro na memória. Isso liberou os 20 KB que os idiomas ocupam.
- **Nunca copia um arquivo sobre ele mesmo.** Se a origem e o destino forem o mesmo arquivo, avisa *E O PROPRIO ARQUIVO DE ORIGEM* e pula.
- **Perguntas (S/N) mais curtas**, para não quebrar a linha.
- O programa passou de 15 KB para 22,7 KB ($2000-$78BC).

Novidades da v2 (testada no Apple IIe real, pela serial):
- **Criação de imagem muito mais rápida.** Uma imagem de 140K leva cerca de **10 s** num volume de 32 MB, medido no IIe. O que mudou:
  - os zeros vão em pedaços de 16 KB (9 gravações em vez de 280);
  - o conteúdo passa por um **cache de trilha** (4 KB), em vez de idas e voltas bloco a bloco;
  - as chamadas ao ProDOS caíram de cerca de 550 para cerca de 55.
- **Correção:** na v1, o tipo de imagem escolhido era trocado no Apple real e a imagem sempre saía como **.2MG de 800K**. Causa: a rotina de nova linha da ROM devolve $8D no acumulador.
- **Espaço conferido antes de criar.** Antes de criar uma imagem, o programa confere:
  - o espaço no volume (dados, índices e folga);
  - se a raiz do volume tem entrada livre.
- **Bootblock conferido depois de gravar.** O programa lê o bloco 0 de volta. Dispositivos que não guardam o bloco 0 (como o `/RAM`) agora dão erro, em vez de um falso "gravado".
- **Escolher qual `.SYSTEM` inicializa** o disco:
  - na opção 6, uma lista dos `.SYSTEM` da raiz;
  - na opção 2, a oferta de colocar o lançador instalado em primeiro.
- **Visual:**
  - menu mais compacto, com o crédito da Tabajara Labs;
  - "inicializa"/"inicializável" no lugar de "boota"/"bootável";
  - bootblock mostrado como `PRODOS (PADRAO)`;
  - slot/drive alinhados na lista de volumes;
  - o navegador não pisca mais;
  - nenhuma linha passa de 40 colunas.
- **Modo de teste pela serial**, para depuração: só liga se o loader serial v2 estiver na memória.

Novidades da v1 em relação ao INSTBOOT v4:
- **Navegador de volumes e pastas.**
- As opções 1, 2, 3 e 6 trabalham tanto sobre um **volume inteiro** quanto sobre um **arquivo de imagem** (`.PO`, `.DO`, `.DSK`, `.2MG`, `.2IMG`, `.HDV`) guardado em qualquer pasta.
- As imagens novas podem ser criadas **em qualquer pasta**, não só na raiz.

## Menu principal

```
PRODBOOT V3        (C)2026 TABAJARA LABS
========================================

  1) INSTALAR BOOTBLOCK
  2) INCLUIR ARQUIVOS DE SISTEMA
    (PRODOS + BASIC.SYSTEM OU BITSY BYE)
  3) CAPTURAR BOOTBLOCK
  4) CRIAR IMAGEM DE DISCO VAZIA
  5) CRIAR IMAGEM DE DISCO INICIALIZAVEL
  6) INFORMACOES DO VOLUME OU IMAGEM

  ESC) VOLTA AO PRODOS

BOOTBLOCK EM USO: PADRAO (INTERNO)

OPCAO:



(P)ORTUGUES  (E)NGLISH  E(S)PANOL
```

Em inglês (tecla E):
```
PRODBOOT V3        (C)2026 TABAJARA LABS
========================================

  1) INSTALL BOOTBLOCK
  2) ADD SYSTEM FILES
    (PRODOS + BASIC.SYSTEM OR BITSY BYE)
  3) CAPTURE BOOTBLOCK
  4) CREATE EMPTY DISK IMAGE
  5) CREATE BOOTABLE DISK IMAGE
  6) VOLUME OR IMAGE INFORMATION

  ESC) BACK TO PRODOS
```

Em espanhol (tecla S):
```
  1) INSTALAR BOOTBLOCK
  2) INCLUIR ARCHIVOS DE SISTEMA
    (PRODOS + BASIC.SYSTEM O BITSY BYE)
  3) CAPTURAR BOOTBLOCK
  4) CREAR IMAGEN DE DISCO VACIA
  5) CREAR IMAGEN DE DISCO ARRANCABLE
  6) INFORMACION DEL VOLUMEN O IMAGEN

  ESC) VOLVER A PRODOS
```
O II+ não tem minúsculas nem acentos, por isso tudo sai em maiúsculas sem acento (ESPANOL, INFORMACION).

1. **Instalar bootblock**: grava o código de boot (bloco 0, os 2 setores de boot, 512 bytes) no alvo.
2. **Incluir arquivos de sistema**: grava na raiz do alvo uma destas combinações:
   - `PRODOS` + `BASIC.SYSTEM`;
   - `PRODOS` + **Bitsy Bye** (`QUIT.SYSTEM`);
   - só o `PRODOS`.
3. **Capturar bootblock**: lê o bloco 0 do alvo e salva no arquivo `BOOTBLOCK`, na pasta do programa. A partir daí, é esse o bootblock em uso.
4. **Criar imagem de disco vazia**: cria um **arquivo de imagem** de disquete (`.PO`, `.DSK` ou `.2MG`, 140K ou 800K) já formatado em ProDOS, na pasta escolhida.
5. **Criar imagem de disco inicializável**: o mesmo, já com o bootblock, o `PRODOS` e o `BASIC.SYSTEM` ou o Bitsy Bye.
6. **Informações**: mostra o seguinte sobre o alvo, sem alterar nada:
   - blocos livres;
   - estado do bootblock;
   - presença e versão dos arquivos de sistema;
   - qual `.SYSTEM` inicializa o disco, com a opção de trocá-lo.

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
- **Primeiro nível:** os volumes on-line, com slot e drive alinhados numa coluna.
- **Dentro de um volume ou pasta:** as subpastas (com `/` antes e depois do nome) e, na escolha de alvo, só os arquivos com extensão de imagem.
- **Linha especial `<TODO O VOLUME>`:** fica no topo da raiz de um volume e escolhe o volume inteiro como alvo.
- **Linha especial `<GRAVAR AQUI>`:** nas opções 4 e 5, fica no topo de cada pasta e escolhe a pasta atual.

A lista mostra 16 linhas por vez e rola quando o cursor passa da borda. Cabem até 190 itens por pasta. A tela é reescrita por cima, sem apagar, por isso não pisca.

```
ESCOLHA O VOLUME OU O ARQUIVO DE IMAGEM
VOLUMES ON-LINE
----------------------------------------
> SAN32             S7,D1
  TOTAL.REPLAY      S7,D2
  PRODBOOT          S5,D1
----------------------------------------
SETAS: MOVE  RETURN: ESCOLHE  ESC: VOLTA
```

## Alvos: volume inteiro ou arquivo de imagem

| Alvo | Como o programa grava |
|---|---|
| **Volume inteiro** | O bootblock vai por `WRITE_BLOCK`, no bloco 0. Os arquivos vão pelo próprio ProDOS (`CREATE`/`WRITE`), como no INSTBOOT v4. Assim o bitmap que o ProDOS guarda na memória continua correto. |
| **Arquivo de imagem** | O programa tem suas próprias rotinas de sistema de arquivos ProDOS: diretório raiz, bitmap e arquivos seedling/sapling. Ele lê e grava o arquivo de imagem **uma trilha (8 blocos, 4 KB) por vez**, num cache em $6000. Um bloco pedido cai na trilha que está no cache, e a trilha só volta ao arquivo quando outra é necessária, ao fim de cada arquivo gravado e ao fechar. Na ordem DOS, cada bloco vira dois setores da mesma trilha, montados na memória. O ProDOS só vê um arquivo comum sendo alterado. |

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

Na partida o programa **só localiza** os arquivos e anota tamanho e atributos. Na hora de gravar, ele abre o arquivo e o copia **512 bytes por vez**: não há limite prático de tamanho e quase não usa memória.

O `QUIT.SYSTEM` (56 bytes, do ProDOS 2.4) é o lançador do **Bitsy Bye**. O programa de verdade fica dentro do próprio `PRODOS` 2.4.

## O disco do programa (`prodboot_v3.po`)

Imagem de disquete 140K (ordem ProDOS), **inicializável**. Tem o bootblock padrão e, nesta ordem no diretório:

| Arquivo | Tamanho | O que é |
|---|---|---|
| `PRODOS` | 17.128 bytes, 35 blocos | ProDOS 2.4.3 (versão da comunidade, não oficial da Apple) |
| `PRODBOOT.SYSTEM` | 22.717 bytes | O programa. É o 1º `.SYSTEM`, então **abre sozinho no boot** |
| `BASIC.SYSTEM` | 10.240 bytes | BASIC.SYSTEM 1.7 |
| `QUIT.SYSTEM` | 56 bytes | Abre o Bitsy Bye |

Dando boot por ele, o PRODBOOT já acha os três arquivos de sistema na raiz. O ESC no menu sai para o Bitsy Bye. Quem preferir que o disco inicialize no BASIC pode usar a própria opção 6: *TROCAR O QUE INICIALIZA*.

## Como usar

1. Copie o `PRODBOOT.SYSTEM` para qualquer pasta, por exemplo `/HD32/UTIL/`. Deixe o `PRODOS`, o `BASIC.SYSTEM` e o `QUIT.SYSTEM` na mesma pasta ou na raiz desse volume.
2. Rode o programa: pelo Bitsy Bye, ou com `-PRODBOOT.SYSTEM` no BASIC.SYSTEM. Com o BASIC.SYSTEM, ajuste antes o `PREFIX` para a pasta do programa.
3. A tela inicial mostra a pasta do programa, o bootblock em uso e onde cada arquivo de sistema foi achado. Tecle algo para ir ao menu.

### Opção 1 — instalar bootblock
- Depois de gravar, lê o bloco 0 de volta e compara. Se o dispositivo não o guardou, mostra *BLOCO 0 NAO FICA GRAVADO* (ver Limitações).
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
- No fim, se o `.SYSTEM` que inicializa o disco não for o lançador escolhido, avisa *INICIALIZA COM O …* e pergunta *FAZER O … INICIALIZAR*. Respondendo S, as duas entradas trocam de lugar no diretório. O ProDOS executa no boot o **primeiro** arquivo `SYS` cujo nome termina em `.SYSTEM`.

### Disco antigo que pede "ENHANCED APPLE IIE"

Os ProDOS 2.0.x exigem um IIe Enhanced ou mais novo. Num **IIe não Enhanced** (6502 original), o disco para com `REQUIRES ENHANCED APPLE IIE OR LATER`. Para trocar o ProDOS dele pelo 2.4.3, que serve para os dois:

1. Inicialize o micro pelo disco do programa (`prodboot_v3.po`), e **não** pelo disco antigo.
2. Deixe o disco antigo como segundo volume.
3. No menu: **2**, escolha o disco antigo, `<TODO O VOLUME>`, **1** (PRODOS + BASIC.SYSTEM) e responda **S** para substituir os dois arquivos.
4. Inicialize pelo disco antigo. Os outros arquivos dele continuam lá.

O programa que está no disco também precisa funcionar no 6502: trocar o ProDOS não resolve um programa que exige 65C02.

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
7. **Conferência de espaço, antes de apagar ou criar qualquer coisa:**
   - O volume precisa ter lugar para o arquivo inteiro: dados, mais 1 bloco do cabeçalho 2IMG, mais os blocos de índice, mais 1 bloco de folga para a pasta. Os blocos do arquivo substituído contam como livres. Se não couber, mostra:
     ```
     ESPACO INSUFICIENTE NO VOLUME:
     PRECISA DE n BLOCOS, TEM m.
     ```
   - Se a pasta for a **raiz** do volume, ela precisa ter entrada livre. A raiz tem tamanho fixo, normalmente 51 entradas; uma subpasta cresce sozinha. Se a raiz estiver cheia, mostra *A RAIZ DO VOLUME ESTA CHEIA … ESCOLHA UMA PASTA*.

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

Se mesmo assim faltar espaço, aparece *DISCO CHEIO* e o arquivo incompleto é apagado. Durante a gravação aparece um ponto a cada 64 blocos.

**Tempo**, medido no Apple IIe numa imagem `.PO` de 140K, num volume de 32 MB:

| Fase | Tempo |
|---|---|
| Zeros | 8,8 s |
| Bootblock, diretório, bitmap | 0,6 s |
| Fechar | 0,3 s |
| **Total** | **9,7 s** |

Imagem 140K **inicializável** (PRODOS + BASIC.SYSTEM), v3: zeros 8,8 s, conteúdo 6,5 s (inclui ler os 56 blocos dos arquivos de sistema), total **15,4 s**.

Quase todo o tempo é o dispositivo gravando os 280 blocos de zeros (cerca de 30 ms por bloco). A parte do programa leva menos de 1 s.

### Opção 6 — informações
Exemplo, no IIe:
```
ALVO: VOLUME /SAN32 (S7,D1)
VOLUME: /SAN32  (62720 BLOCOS)

BLOCOS LIVRES: 49535
BOOTBLOCK    : PRODOS (PADRAO)
PRODOS       : PRESENTE (V2.4.2)
BASIC.SYSTEM : PRESENTE
QUIT.SYSTEM  : PRESENTE
INICIALIZA   : QUIT.SYSTEM

TROCAR O QUE INICIALIZA (S/N)? S
  A) QUIT.SYSTEM
  B) ATPG.SYSTEM
  C) BASIC.SYSTEM
QUAL (ESC=NENHUM)? C
  PRONTO: INICIALIZA O BASIC.SYSTEM.
```
- **BOOTBLOCK:**
  - `PRODOS (PADRAO)` quando o bloco 0 é o bootblock padrão da Apple. O código de boot do ProDOS é o mesmo desde o 1.x.
  - `PRODOS (VARIANTE)` se for outro bloco de boot ProDOS válido.
  - `NAO E BOOT PRODOS` ou `NAO TEM` nos demais casos.
- **INICIALIZA:** mostra qual `.SYSTEM` o ProDOS executa no boot. Se houver mais de um na raiz, o programa oferece trocar. A troca muda de lugar as duas entradas no diretório: o escolhido passa a ser o primeiro, e o antigo fica onde o escolhido estava.
  - Isso vale para o **boot**. Ao sair de um programa (QUIT), o ProDOS 2.4 vai para o Bitsy Bye.
A versão do PRODOS é lida do próprio arquivo, procurando o texto `PRODOS 8 V…` ou `PRODOS V…`.

## Limitações e observações

- Só aparecem volumes que o `ON_LINE` reconhece como ProDOS.
- O bootblock lê só os **4 primeiros blocos do diretório raiz** (51 entradas) para achar o `PRODOS`. Numa raiz muito cheia, o arquivo copiado pode cair além disso.
- O PRODBOOT só grava arquivos na **raiz** das imagens. Na raiz de uma imagem, os arquivos gravados por ele são seedling ou sapling, até 128 KB. Para apagar um arquivo substituído, ele também entende o formato tree.
- Caminho completo máximo do ProDOS: 64 caracteres.
- **`/RAM` do ProDOS:** não guarda os blocos 0 e 1. Além disso, não dá para inicializar pelo `/RAM`. A opção 1 mostra *BLOCO 0 NAO FICA GRAVADO*.
- **Imagens grandes:** um arquivo ProDOS tem no máximo 16 MB, então não existe imagem de 32 MB dentro de um volume ProDOS.
- **Testado no Apple IIe Enhanced real** (pela Super Serial e o loader serial), com volumes na BOOTI e na CFFA.
- **Testado num Apple IIe não Enhanced real** (6502 original) em 23/12/2026: abertura do programa e opção 2 num volume inteiro. O programa só usa instruções do 6502. Ainda não testado num II+.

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
$2000-$78BC  programa (22.717 bytes, com os textos nos 3 idiomas;
             limite $8FFF)
$9000-$9FFF  itens do navegador (190 x 20 bytes) / cache de 1 trilha
             do arquivo de imagem (os dois nunca ao mesmo tempo)
$A000-$AFFF  4 KB de zeros (criacao de imagem)
$B000-$B13F  nomes dos .SYSTEM (escolha de quem inicializa)
(a copia dos arquivos de sistema usa so o bloco de trabalho B, $1800)
```

### Montagem
```
ca65 prodboot_v3.s -o prodboot_v3.o -l prodboot_v3.lst
ld65 -C prodboot.cfg prodboot_v3.o -o PRODBOOT_v3.SYSTEM -m prodboot_v3.map
java -jar AppleCommander-ac.jar -pro140 prodboot_v3.po PRODBOOT
java -jar AppleCommander-ac.jar -p prodboot_v3.po PRODOS SYS 0x0000 < PRODOS
java -jar AppleCommander-ac.jar -p prodboot_v3.po PRODBOOT.SYSTEM SYS 0x2000 < PRODBOOT_v3.SYSTEM
java -jar AppleCommander-ac.jar -p prodboot_v3.po BASIC.SYSTEM SYS 0x2000 < BASIC.SYSTEM
java -jar AppleCommander-ac.jar -p prodboot_v3.po QUIT.SYSTEM SYS 0x2000 < QUIT.SYSTEM
```
Depois disso, copie o `bootblock.bin` para o bloco 0 da imagem, nos primeiros 512 bytes do arquivo. O AppleCommander grava ali um bloco que só mostra uma mensagem. PRODOS, BASIC.SYSTEM e QUIT.SYSTEM vêm do disco do ProDOS 2.4.3 (`ProDOS_2_4_3.po`, de releases.prodos8.com).
O `bootblock.bin` precisa estar na pasta do fonte, porque é incluído com `.incbin`. No Apple II, o arquivo deve se chamar `PRODBOOT.SYSTEM`.

### Testes
Comando: `python3 testa_prodboot_v3.py`. Ele precisa de:
- `pip install py65`;
- o AppleCommander;
- o `prodosvol.py` e o `bootblock.bin` na mesma pasta;
- o `PC/embed_v4.h`, de onde vêm o PRODOS 2.4.3, o BASIC.SYSTEM 1.7 e o QUIT.SYSTEM reais.

O teste roda o binário real numa CPU 6502 emulada. Os volumes do simulador são **imagens ProDOS de verdade** (`prodosvol.py`), e as rotinas da ROM imitam as do Apple: por exemplo, o CROUT devolve $8D no acumulador, o que pegou o bug do tipo de imagem. Depois de cada cenário, o **AppleCommander** confere o volume e as imagens. Saída em `teste_prodboot_v3_saida.txt`, com os 15 cenários OK:

- **A** — opções 4 e 5 em todos os tipos (.PO/.DSK/.2MG 140K, .PO/.2MG 800K): vazia, com BASIC.SYSTEM e com Bitsy Bye, numa subpasta. Cada imagem é conferida pelo AppleCommander: nome, tamanho, blocos livres, arquivos byte a byte, bloco 0 e cabeçalho 2IMG.
- **B** — opções 1, 2 e 6 em imagens `.PO`, `.DSK` (ordem DOS) e `.2MG`, com substituição do PRODOS.
- **C** — alvo volume inteiro.
- **D** — captura do bootblock.
- **E** — erros: `.NIB`, tamanho estranho, imagem sem espaço e volume protegido.
- **F** — criar 800K num disco de 140K: *ESPACO INSUFICIENTE* antes de criar.
- **G** — navegação.
- **H** — substituir imagem existente e travada.
- **I** — rolagem com 25 imagens.
- **J** — 2IMG em ordem DOS.
- **K** — escolher quem inicializa na opção 6 e na opção 2. O AppleCommander confere a ordem final do diretório.
- **L** — raiz do volume cheia (51 arquivos).
- **M** — dispositivo que não guarda o bloco 0 (como o `/RAM`).
- **N** — instalar no próprio volume do programa (a origem é o destino: pula) e copiar de uma subpasta para a raiz.
- **O** — inglês e espanhol: menu, navegador e informações.

`tela40_v1.py` roda um passeio pelo programa nos três idiomas com uma tela 40x24 emulada e lista as linhas que encheram as 40 colunas. Todas devem ser intencionais (traços, título e a linha "(PRODOS + …)").

### Teste no Apple IIe real, pela serial
Usa o mesmo esquema do AppleTree: Super Serial no slot 1, loader v2 em $0300 e a ponte serial v7.
1. No PC, abra `Documents\Claude\pontes\ponte_serial_prodboot_v1.bat`.
2. No IIe, rode o SM: `IN#1`, `PR#1`, `BLOAD ATLOADER`, `CALL -151`.
3. Os comandos vão em arquivos `envio\*.txt`. O `#atpg` usa `tools\atpg_host.py`, que chama `tools\pb_host_v1.py`. Exemplo:
   ```
   #raw
   #atpg upload PRODBOOT_v3.SYSTEM
   #atpg run
   #pause 5
   #atpg keys {RET}{WAIT}4{WAIT}{SNAP}
   ```

Com o loader na memória, o PRODBOOT liga o **modo de teste**:
- as teclas chegam também pela serial (`{UP} {DOWN} {RET} {ESC}`, letras);
- `{SNAP}` captura a tela de 40 colunas;
- `{TIME}` mede as fases da criação de imagem pelas marcas que o programa manda (A início, Z zeros, C conteúdo, F fim);
- `^\` e Ctrl-Reset voltam ao loader.

Sem o loader na memória, nada disso existe.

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
- **PRODBOOT v2** (29/11/2026, testado no Apple IIe real):
  - criação de imagem rápida (zeros em 16 KB, cache de trilha);
  - correção do tipo de imagem (a v1 criava sempre .2MG 800K no Apple real);
  - espaço e raiz cheia conferidos antes de criar;
  - bootblock lido de volta depois de gravar;
  - escolha de qual `.SYSTEM` inicializa;
  - menu e textos revistos (INICIALIZA, PRODOS (PADRAO), crédito), slot/drive alinhados, navegador sem piscar;
  - modo de teste pela serial.
- **PRODBOOT v3** (29/11/2026, testado no Apple IIe real):
  - português, inglês e espanhol no mesmo programa, com a escolha na última linha do menu (teclas P, E, S);
  - arquivos de sistema copiados 512 bytes por vez, sem buffer de 20 KB;
  - nunca copia um arquivo sobre ele mesmo;
  - perguntas (S/N) mais curtas;
  - a ideia de embutir PRODOS e BASIC.SYSTEM comprimidos foi abandonada.
