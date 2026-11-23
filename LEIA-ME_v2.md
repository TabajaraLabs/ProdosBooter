# INSTBOOT.SYSTEM — torna bootável um disco ProDOS

Versão atual do programa: **v3** (20/11/2026)

Utilitário ProDOS 8 (6502; roda em Apple II+, IIe, IIc, IIgs). Funciona a partir de **qualquer volume e de qualquer pasta**: disquete 5,25", 800K, partição de 32 MB (CFFA, Floppy Emu HD, BOOTI etc.), inclusive de uma partição que ainda não dá boot.

Menu principal:

1. **Instalar bootblock** — grava o código de boot (bloco 0 = os 2 setores de boot, 512 bytes) no disco escolhido.
2. **Copiar arquivos de sistema** — copia `PRODOS` e `BASIC.SYSTEM` para a raiz do disco escolhido.
3. **Capturar bootblock de um drive** — lê o bloco 0 de um drive e salva no arquivo `BOOTBLOCK`, na pasta do programa. Ele passa a ser o bootblock em uso.

Em todas as opções o programa lista os drives (volumes ProDOS on-line, com slot/drive) e pede o destino.

## Arquivos

| Arquivo | O que é |
|---|---|
| `instboot_v3.po` | Imagem de disco 140K (ordem ProDOS) com o `INSTBOOT.SYSTEM` |
| `INSTBOOT_v3.SYSTEM` | Binário puro (tipo SYS $FF, aux $2000); no Apple II o nome deve ser `INSTBOOT.SYSTEM` |
| `instboot_v3.s` | Fonte (ca65) |
| `instboot_v3.lst` / `.map` | Listagem e mapa do montador |
| `instboot.cfg` | Configuração do ld65 (carga em $2000, máximo de $1800 bytes) |
| `bootblock.bin` | Bootblock embutido no programa (512 bytes) |
| `testa_v3.py` | Simulador de teste: CPU 6502 (py65) + MLI e Monitor emulados |
| `teste_v3_saida.txt` | Saída da última execução (9 cenários, todos OK) |
| `arquivo/` | Versões anteriores (v1, v2) |

## De onde vem o bootblock

Por ordem de prioridade:

1. **Arquivo `BOOTBLOCK`** na pasta do programa (512 bytes, qualquer tipo; a opção 3 grava como BIN, aux $0C00). Serve para usar o bootblock de outra versão do ProDOS sem remontar o programa.
2. **Cópia embutida** no programa: o bloco 0 do seu `RWTEST_v2.po` (disco com ProDOS 8 **V1.9**, 16-JUL-90). É o bootblock padrão da Apple: procura o arquivo `PRODOS` na raiz e mostra `*** UNABLE TO LOAD PRODOS ***` se não achar.

Os dois são **validados**: o 1º byte tem de ser `$01` e o bloco tem de conter o texto `PRODOS`. A checagem existe porque formatadores como o AppleCommander gravam um bloco 0 que também começa com `$01`, mas só mostra uma mensagem ("APPLECOMMANDER CREATED THIS DISK...") e não carrega nada. Um arquivo `BOOTBLOCK` inválido é ignorado e o programa avisa.

O bootblock do ProDOS é **genérico**: no boot ele olha a ROM do slot e funciona tanto com Disk II quanto com qualquer dispositivo de bloco (SmartPort, CFFA, 3,5", HD). Por isso o mesmo bloco serve para disquete e para uma partição de 32 MB.

## De onde vêm PRODOS e BASIC.SYSTEM

1. Da **pasta do programa** (prefixo atual do ProDOS);
2. se não estiverem lá, da **raiz do volume** do programa.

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

### Com um drive só
Tudo fica na memória desde o início, então dá para trocar o disco no mesmo drive e teclar `R`.

## Limitações e observações

- Só aparecem volumes que o `ON_LINE` reconhece como ProDOS. Discos DOS 3.3 ou sem formatação precisam ser formatados antes.
- O bootblock lê só os **4 primeiros blocos do diretório raiz** (blocos 2–5, cerca de 51 entradas) para achar o `PRODOS`. Numa partição de 32 MB com raiz muito cheia, o `PRODOS` copiado pode cair numa entrada além disso e o boot falha. Nesse caso, apague algum arquivo antigo da raiz antes de copiar, para liberar uma entrada no começo.
- Ao dar boot, o ProDOS executa o **primeiro** `*.SYSTEM` da raiz. Se já houver outro `.SYSTEM` antes do `BASIC.SYSTEM` copiado, é o outro que vai rodar.
- Limites de tamanho na memória: `PRODOS` até 20 KB e `BASIC.SYSTEM` até 14 KB (ProDOS 2.4.x e BASIC.SYSTEM 1.7 cabem).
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
$2000-$325B  programa (4700 bytes, com o bootblock em $305C; limite $37FF)
$3800-$87FF  PRODOS        (até 20 KB)
$8800-$BEFF  BASIC.SYSTEM  (até 14 KB)
```

### Montagem
```
ca65 instboot_v3.s -o instboot_v3.o -l instboot_v3.lst
ld65 -C instboot.cfg instboot_v3.o -o INSTBOOT_v3.SYSTEM -m instboot_v3.map
java -jar AppleCommander-ac.jar -pro140 instboot_v3.po INSTBOOT
java -jar AppleCommander-ac.jar -p instboot_v3.po INSTBOOT.SYSTEM SYS 0x2000 < INSTBOOT_v3.SYSTEM
```
(`bootblock.bin` precisa estar na pasta do fonte; é incluído com `.incbin`.)

### Testes
`python3 testa_v3.py` (precisa de `pip install py65` e do `bootblock.bin` na mesma pasta). Roda o binário real numa CPU 6502 emulada, com o MLI (incluindo GET_PREFIX e subpastas) emulado em Python. Cenários:

- **A** — programa em `/HD32/UTIL/` num volume de 32 MB sem boot, arquivos só na raiz: instala no disquete e no próprio HD32, copia arquivos e detecta "mesmo arquivo".
- **B** — arquivo `BOOTBLOCK` válido tem prioridade; `PRODOS` da pasta preferido ao da raiz.
- **C** — arquivo `BOOTBLOCK` inválido (bloco do AppleCommander) é ignorado.
- **D** — destino com bloco do AppleCommander, com boot igual e com boot diferente.
- **E** — captura: drive inválido recusado; captura válida salva e passa a ser usada; não substitui se o usuário recusar.
- **F** — sem prefixo (usa a raiz do volume de `DEVNUM`).
- **G** — disco protegido e disco cheio.
- **H** — um drive só, com troca de disco.
- **I** — navegação, teclas inválidas e opção 2 sem arquivos.

**Ainda não testado num Apple II real nem em emulador com ProDOS de verdade.**

## Histórico
- **v1** — fluxo único; bootblock copiado do disco de origem.
- **v2** — menu com duas opções (bootblock / arquivos de sistema).
- **v3** — bootblock embutido (ProDOS 8 V1.9) ou arquivo `BOOTBLOCK` na pasta do programa; nova opção 3 (capturar bootblock); validação do bootblock (`$01` + "PRODOS"); arquivos de sistema procurados na pasta do programa e na raiz; roda de qualquer volume/pasta (ex.: partição de 32 MB) e pode tornar bootável o próprio volume.
