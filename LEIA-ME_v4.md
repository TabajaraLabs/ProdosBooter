# INSTBOOT.SYSTEM — torna bootável um disco ProDOS

Versão atual do programa: **v4** (29/11/2026)

Utilitário ProDOS 8 (6502; roda em Apple II+, IIe, IIc, IIgs). Funciona a partir de **qualquer volume e de qualquer pasta**: disquete 5,25", 800K, partição de 32 MB (CFFA, Floppy Emu HD, BOOTI etc.), inclusive de uma partição que ainda não dá boot.

Menu principal:

1. **Instalar bootblock** — grava o código de boot (bloco 0 = os 2 setores de boot, 512 bytes) no disco escolhido.
2. **Copiar arquivos de sistema** — copia `PRODOS` e `BASIC.SYSTEM` para a raiz do disco escolhido.
3. **Capturar bootblock de um drive** — lê o bloco 0 de um drive e salva no arquivo `BOOTBLOCK`, na pasta do programa. Ele passa a ser o bootblock em uso.
4. **Criar imagem de disco vazia** — cria, no drive escolhido, um **arquivo de imagem** de disquete (`.PO`, `.DSK` ou `.2MG`, de 140K ou 800K) já formatado em ProDOS.
5. **Criar imagem de disco bootável** — o mesmo, já com o bootblock, o `PRODOS` e o `BASIC.SYSTEM` ou o **Bitsy Bye** (`QUIT.SYSTEM`).

Em todas as opções o programa lista os drives (volumes ProDOS on-line, com slot/drive) e pede o destino.

## Arquivos

| Arquivo | O que é |
|---|---|
| `instboot_v4.po` | Imagem de disco 140K (ordem ProDOS) com o `INSTBOOT.SYSTEM` |
| `INSTBOOT_v4.SYSTEM` | Binário puro (tipo SYS $FF, aux $2000); no Apple II o nome deve ser `INSTBOOT.SYSTEM` |
| `instboot_v4.s` | Fonte (ca65) |
| `instboot_v4.lst` / `.map` | Listagem e mapa do montador |
| `instboot.cfg` | Configuração do ld65 (carga em $2000, máximo de $2000 bytes = 8 KB) |
| `bootblock.bin` | Bootblock embutido no programa (512 bytes) |
| `testa_v4.py` | Simulador de teste: CPU 6502 (py65) + MLI e Monitor emulados; as imagens criadas são conferidas pelo AppleCommander |
| `teste_v4_saida.txt` | Saída da última execução (15 cenários, todos OK) |
| `arquivo/` | Versões anteriores (v1, v2, v3) |

## De onde vem o bootblock

Por ordem de prioridade:

1. **Arquivo `BOOTBLOCK`** na pasta do programa (512 bytes, qualquer tipo; a opção 3 grava como BIN, aux $0C00). Serve para usar o bootblock de outra versão do ProDOS sem remontar o programa.
2. **Cópia embutida** no programa: o bloco 0 do seu `RWTEST_v2.po` (disco com ProDOS 8 **V1.9**, 16-JUL-90). É o bootblock padrão da Apple: procura o arquivo `PRODOS` na raiz e mostra `*** UNABLE TO LOAD PRODOS ***` se não achar.

Os dois são **validados**: o 1º byte tem de ser `$01` e o bloco tem de conter o texto `PRODOS`. A checagem existe porque formatadores como o AppleCommander gravam um bloco 0 que também começa com `$01`, mas só mostra uma mensagem ("APPLECOMMANDER CREATED THIS DISK...") e não carrega nada. Um arquivo `BOOTBLOCK` inválido é ignorado e o programa avisa.

O bootblock do ProDOS é **genérico**: no boot ele olha a ROM do slot e funciona tanto com Disk II quanto com qualquer dispositivo de bloco (SmartPort, CFFA, 3,5", HD). Por isso o mesmo bloco serve para disquete e para uma partição de 32 MB.

## De onde vêm PRODOS, BASIC.SYSTEM e QUIT.SYSTEM

1. Da **pasta do programa** (prefixo atual do ProDOS);
2. se não estiverem lá, da **raiz do volume** do programa.

O `QUIT.SYSTEM` (56 bytes, do ProDOS 2.4) é o lançador do **Bitsy Bye**: só é usado pela opção 5. Se ele não estiver nem na pasta nem na raiz, a opção 5 oferece só o BASIC.SYSTEM.

Exemplo: com o programa em `/HD32/UTIL/INSTBOOT.SYSTEM`, ele procura `/HD32/UTIL/PRODOS` e depois `/HD32/PRODOS`. Na tela inicial aparece o caminho de onde cada arquivo foi lido. Sem prefixo definido, usa a raiz do volume de onde o programa foi carregado (`DEVNUM`, $BF30).

Os arquivos são sempre gravados na **raiz** do destino, onde o bootblock procura o `PRODOS`.

## Como usar

1. Copie `INSTBOOT.SYSTEM` para qualquer lugar, por exemplo `/HD32/UTIL/`. Se quiser a opção 2, deixe `PRODOS` e `BASIC.SYSTEM` na mesma pasta ou na raiz desse volume.
2. Rode o `INSTBOOT.SYSTEM` (Bitsy Bye, `-INSTBOOT.SYSTEM` no BASIC.SYSTEM etc.). Com BASIC.SYSTEM, use antes `PREFIX` para a pasta do programa, ou rode-o de dentro dela.
3. Na tela inicial ele mostra a pasta do programa, o bootblock em uso e onde achou PRODOS e BASIC.SYSTEM (tudo isso fica na memória).
4. Escolha a opção e o drive (teclas `1`–`9`, `A`–`G`). `R` relê a lista; `ESC` volta ao menu; no menu, `ESC` sai.

### Opção 1 — instalar bootblock
- Qualquer volume pode ser o destino, **inclusive o do próprio programa**. É assim que se torna bootável a partição de 32 MB onde o INSTBOOT está.
- Destino sem boot, ou com bloco 0 de formatador: pergunta *GRAVAR O BOOTBLOCK*.
- Destino com bootblock igual ao em uso: avisa e não grava.
- Destino com outro bootblock ProDOS: pergunta se substitui.
- Depois de gravar, avisa se falta o arquivo `PRODOS` na raiz.

### Opção 2 — copiar arquivos de sistema
- Copia `PRODOS` e `BASIC.SYSTEM` (os que foram encontrados) para a raiz do destino.
- Se já existir, pergunta se substitui (destrava antes de apagar).
- Preserva tipo, aux type, permissões (ex.: `PRODOS` travado) e datas.
- Se o arquivo veio da raiz do próprio destino, não copia (é o mesmo arquivo). Se veio de uma subpasta (ex.: `/HD32/UTIL/PRODOS`), copia para a raiz normalmente.
- Disco cheio ou erro de gravação: apaga o arquivo incompleto.
- Avisa se o destino ainda não tiver bootblock.

### Opção 3 — capturar bootblock
- Lê o bloco 0 do drive escolhido. Se não for boot ProDOS, recusa.
- Pede confirmação, passa a usar esse bloco e salva como `BOOTBLOCK` na pasta do programa. Na próxima execução ele é carregado automaticamente.

### Opções 4 e 5 — criar imagem de disco (arquivo)
Cria um **arquivo** de imagem de disquete num volume ProDOS, por exemplo na partição de 32 MB, para usar depois num emulador, num Floppy Emu, numa placa CFFA etc.

1. **Tipo da imagem:**

   | Tecla | Arquivo | Tamanho | Organização |
   |---|---|---|---|
   | 1 | `.PO` | 140K (5,25") | ordem ProDOS (bloco a bloco) |
   | 2 | `.DSK` | 140K (5,25") | ordem DOS (setores 0 e 14 da trilha 0 = bloco 0, etc.) |
   | 3 | `.2MG` | 140K (5,25") | 2IMG, ordem ProDOS, cabeçalho de 64 bytes |
   | 4 | `.PO` | 800K (3,5") | ordem ProDOS |
   | 5 | `.2MG` | 800K (3,5") | 2IMG, ordem ProDOS |

2. **Drive** onde o arquivo vai ser gravado (na raiz desse volume). Pode ser o volume do próprio programa.
3. **Nome do arquivo**, sem extensão: o programa acrescenta `.PO`, `.DSK` ou `.2MG`. São até 11 ou 12 caracteres (15 menos a extensão), começando com letra, só letras, dígitos e ponto. Minúsculas viram maiúsculas. ENTER sem nome cancela.
4. **Nome do volume** dentro da imagem: ENTER usa o mesmo nome do arquivo.
5. Só na opção 5: **PRODOS + BASIC.SYSTEM** ou **PRODOS + Bitsy Bye**. Se só um dos lançadores estiver disponível, o programa usa esse sem perguntar.
6. Mostra o resumo e pede **confirmação**. Se o arquivo já existir, pergunta se substitui (destrava antes de apagar).

O que fica dentro da imagem:
- **Bloco 0:** o bootblock em uso. Mesmo a imagem vazia leva o bootblock, como faz o formatador do ProDOS; sem o `PRODOS` ela não dá boot (mostra *UNABLE TO LOAD PRODOS*).
- **Blocos 2–5:** diretório raiz (51 entradas), com o nome do volume e a data/hora do relógio do ProDOS.
- **Bloco 6:** bitmap dos blocos livres.
- **Opção 5:** `PRODOS` e o lançador a partir do bloco 7, com os mesmos atributos e datas dos arquivos de origem.

| Imagem | Blocos livres — vazia | Com BASIC.SYSTEM | Com Bitsy Bye |
|---|---|---|---|
| 140K | 273 | 217 | 237 |
| 800K | 1593 | 1537 | 1557 |

(com o ProDOS 2.4.3: `PRODOS` ocupa 35 blocos, `BASIC.SYSTEM` 21 e `QUIT.SYSTEM` 1)

Tipo do arquivo gravado no ProDOS: `.PO` e `.DSK` como BIN ($06); `.2MG` como $E0 com aux $0130, que é o tipo registrado para imagens 2IMG.

O volume de destino precisa ter espaço para o arquivo inteiro. Como o arquivo passa de 256 blocos, o ProDOS o guarda como árvore, com blocos de índice: são cerca de 283 blocos para 140K e 1.608 para 800K, mais 1 no `.2MG` por causa do cabeçalho. Se faltar espaço, o programa mostra *DISCO CHEIO* e apaga o arquivo incompleto. Durante a gravação aparece um ponto a cada 64 blocos.

Exemplo (opção 5):
```
TIPO (ESC=VOLTAR): 5
CRIAR A IMAGEM EM QUAL DRIVE?
  1) S7,D1 /HD32 (PROGRAMA)
  2) S6,D1 /DADOS
DRIVE (ESC=VOLTAR, R=RELER): 2
NOME DO ARQUIVO, SEM EXTENSAO
(ENTER = CANCELA): img52
NOME DO VOLUME [IMG52]:
ARQUIVOS DE SISTEMA DA IMAGEM:
  1) PRODOS + BASIC.SYSTEM
  2) PRODOS + BITSY BYE (QUIT.SYSTEM)
ESCOLHA: 2
CRIAR /DADOS/IMG52.2MG
  1600 BLOCOS, VOLUME /IMG52
  BOOTAVEL: PRODOS + BITSY BYE
CONFIRMA (S/N)? SIM
GRAVANDO.........................
IMAGEM CRIADA: /DADOS/IMG52.2MG
(BOOTAVEL)
```

Imagens de 32 MB (HD) e os formatos `.NIB` e DiskCopy são criados pela versão PC (PRODBOOT), que não tem o limite de memória e de velocidade do Apple II.

### Com um drive só
Tudo fica na memória desde o início, então dá para trocar o disco no mesmo drive e teclar `R`.

## Limitações e observações

- Só aparecem volumes que o `ON_LINE` reconhece como ProDOS. Discos DOS 3.3 ou sem formatação precisam ser formatados antes.
- O bootblock lê só os **4 primeiros blocos do diretório raiz** (blocos 2–5, cerca de 51 entradas) para achar o `PRODOS`. Numa partição de 32 MB com raiz muito cheia, o `PRODOS` copiado pode cair numa entrada além disso e o boot falha. Nesse caso, apague algum arquivo antigo da raiz antes de copiar, para liberar uma entrada no começo.
- Ao dar boot, o ProDOS executa o **primeiro** `*.SYSTEM` da raiz. Se já houver outro `.SYSTEM` antes do `BASIC.SYSTEM` copiado, é o outro que vai rodar.
- Limites de tamanho na memória: `PRODOS` até 20 KB, `BASIC.SYSTEM` até 11,75 KB e `QUIT.SYSTEM` até 512 bytes. O ProDOS 2.4.3, o BASIC.SYSTEM 1.7 e o QUIT.SYSTEM cabem.
- Caminho completo máximo do ProDOS: 64 caracteres.

### Mapa de memória
```
$0800-$0BFF  buffer de E/S do ProDOS
$0C00-$0DFF  bootblock em uso
$0E00-$0FFF  bloco 0 do drive escolhido
$1000-$10FF  buffer do ON_LINE
$1100-$114F  pasta do programa (GET_PREFIX)
$1150-$117F  raiz do volume do programa / raiz do destino
$1180-$11FF  pathname
$1200-$13FF  QUIT.SYSTEM   (até 512 bytes)
$1400-$15FF  bloco de trabalho A (diretório/bitmap da imagem nova)
$1600-$17FF  bloco de trabalho B (dados)
$1800-$19FF  bloco índice
$1A00-$1BFF  bloco de zeros
$2000-$3E95  programa (7830 bytes, com o bootblock em $3C96; limite $3FFF)
$4000-$8FFF  PRODOS        (até 20 KB)
$9000-$BEFF  BASIC.SYSTEM  (até 11,75 KB)
```

### Montagem
```
ca65 instboot_v4.s -o instboot_v4.o -l instboot_v4.lst
ld65 -C instboot.cfg instboot_v4.o -o INSTBOOT_v4.SYSTEM -m instboot_v4.map
java -jar AppleCommander-ac.jar -pro140 instboot_v4.po INSTBOOT
java -jar AppleCommander-ac.jar -p instboot_v4.po INSTBOOT.SYSTEM SYS 0x2000 < INSTBOOT_v4.SYSTEM
```
(`bootblock.bin` precisa estar na pasta do fonte; é incluído com `.incbin`.)

### Testes
`python3 testa_v4.py` (precisa de `pip install py65`, do `bootblock.bin` na mesma pasta, do AppleCommander e do `PC/embed_v4.h` da versão PC, de onde vêm o PRODOS 2.4.3, o BASIC.SYSTEM e o QUIT.SYSTEM reais usados nos testes). Roda o binário real numa CPU 6502 emulada, com o MLI emulado em Python: GET_PREFIX, subpastas, SET_MARK, espaço livre e relógio. A entrada de linha (GETLN) também é emulada. Cenários:

- **A** — programa em `/HD32/UTIL/` num volume de 32 MB sem boot, arquivos só na raiz: instala no disquete e no próprio HD32, copia arquivos e detecta "mesmo arquivo".
- **B** — arquivo `BOOTBLOCK` válido tem prioridade; `PRODOS` da pasta preferido ao da raiz.
- **C** — arquivo `BOOTBLOCK` inválido (bloco do AppleCommander) é ignorado.
- **D** — destino com bloco do AppleCommander, com boot igual e com boot diferente.
- **E** — captura: drive inválido recusado; captura válida salva e passa a ser usada; não substitui se o usuário recusar.
- **F** — sem prefixo (usa a raiz do volume de `DEVNUM`).
- **G** — disco protegido e disco cheio.
- **H** — um drive só, com troca de disco.
- **I** — navegação, teclas inválidas e opção 2 sem arquivos.
- **J** — **opções 4 e 5 em todos os tipos** (`.PO`/`.DSK`/`.2MG` 140K, `.PO`/`.2MG` 800K): vazia, com BASIC.SYSTEM e com Bitsy Bye. Cada imagem criada é extraída e aberta no **AppleCommander**, que confere:
  - nome do volume e total de blocos;
  - blocos livres;
  - lista exata de arquivos e conteúdo byte a byte;
  - bloco 0;
  - cabeçalho 2IMG.
- **K** — nomes inválidos (começando com dígito, longos demais), minúsculas e nome do volume digitado.
- **L** — arquivo existente: recusar mantém, aceitar substitui (inclusive travado).
- **M** — disco cheio: erro e o arquivo incompleto é apagado (o espaço volta).
- **N** — opção 5 sem PRODOS, sem lançador, e só com QUIT.SYSTEM (vai direto ao Bitsy Bye).
- **O** — imagem criada no volume do próprio programa; disco protegido; cancelar.

Verificação cruzada: o PRODBOOT (versão PC) lê as imagens `.DSK`, `.2MG` e `.PO` criadas pelo INSTBOOT e encontra o bootblock, o PRODOS 2.4.3 e o BASIC.SYSTEM ou o Bitsy Bye.

**Ainda não testado num Apple II real nem em emulador com ProDOS de verdade.**

## Histórico
- **v1** — fluxo único; bootblock copiado do disco de origem.
- **v2** — menu com duas opções (bootblock / arquivos de sistema).
- **v3** — bootblock embutido (ProDOS 8 V1.9) ou arquivo `BOOTBLOCK` na pasta do programa; nova opção 3 (capturar bootblock); validação do bootblock (`$01` + "PRODOS"); arquivos de sistema procurados na pasta do programa e na raiz; roda de qualquer volume/pasta (ex.: partição de 32 MB) e pode tornar bootável o próprio volume.
- **v4** — a partir desta versão, o INSTBOOT e o PRODBOOT (PC) usam a **mesma numeração**. Opções 4 e 5: criar arquivo de imagem de disquete (`.PO`, `.DSK`, `.2MG`; 140K ou 800K), vazio ou bootável (PRODOS + BASIC.SYSTEM ou + Bitsy Bye); carrega também o `QUIT.SYSTEM`; programa passa a 8 KB (PRODOS em $4000, BASIC.SYSTEM em $9000).
