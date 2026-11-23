# INSTBOOT.SYSTEM — torna bootável um disco ProDOS

Versão atual do programa: **v2** (20/11/2026)

Utilitário ProDOS 8 (6502, roda em Apple II+, IIe, IIc, IIgs) com duas opções:

1. **Instalar bootblock** — grava no bloco 0 do disco de destino o código de boot (os 2 setores / 512 bytes) do disco de onde o INSTBOOT foi carregado.
2. **Copiar arquivos de sistema** — copia `PRODOS` e `BASIC.SYSTEM` do disco de origem para o destino.

Nas duas opções o programa lista os drives (volumes ProDOS on-line, com slot/drive) e pede o destino.

## Arquivos

| Arquivo | O que é |
|---|---|
| `instboot_v2.po` | Imagem de disco 140K (ordem ProDOS) com o `INSTBOOT.SYSTEM` |
| `INSTBOOT_v2.SYSTEM` | Binário puro (tipo SYS $FF, aux $2000), para copiar direto para outro volume |
| `instboot_v2.s` | Fonte (ca65) |
| `instboot_v2.lst` / `.map` | Listagem e mapa do montador |
| `instboot.cfg` | Configuração do ld65 (carga em $2000, máximo de $1000 bytes) |
| `testa_v2.py` | Simulador de teste: CPU 6502 (py65) + MLI e Monitor emulados |
| `teste_v2_saida.txt` | Saída da última execução dos testes (9 cenários, todos OK) |
| `arquivo/` | Versão v1 (sem o menu principal) |

## Como usar

1. Copie `INSTBOOT.SYSTEM` para um disco **que já dê boot** com o ProDOS que você quer usar (com `PRODOS` e `BASIC.SYSTEM` na raiz, se quiser copiar esses arquivos também).
   Você também pode montar `instboot_v2.po` como segundo drive e rodar o programa a partir dele, mas aí a origem passa a ser o disco do INSTBOOT, que não dá boot. Por isso o programa precisa ser carregado de um disco bootável.
2. Dê boot nesse disco e rode o `INSTBOOT.SYSTEM` (pelo Bitsy Bye, `-INSTBOOT.SYSTEM` no BASIC.SYSTEM etc.).
3. Ao iniciar, ele mostra a origem e lê para a memória:
   - o bloco 0 (confere se o 1º byte é `$01`, assinatura do boot ProDOS);
   - `PRODOS` (até 20 KB) e `BASIC.SYSTEM` (até 14 KB), se existirem.
4. No menu principal, escolha **1** ou **2**, depois o drive (teclas `1`–`9`, `A`–`G`).
   - `R` relê a lista (depois de trocar um disco);
   - `ESC` volta ao menu principal; no menu principal, `ESC` sai.

### Opção 1 — bootblock
- Destino sem boot: pergunta *GRAVAR O BOOTBLOCK (S/N)?*
- Destino com boot igual ao da origem: avisa e não grava.
- Destino com boot diferente: pergunta se quer substituir.

### Opção 2 — arquivos de sistema
- Copia `PRODOS` e `BASIC.SYSTEM` (só os que existem na origem).
- Se o arquivo já existir no destino, pergunta se substitui (destrava antes de apagar).
- Preserva tipo, aux type, permissões (ex.: `PRODOS` travado) e datas.
- Se faltar espaço ou der erro de gravação, apaga o arquivo incompleto.
- Se o destino ainda não tiver bootblock, avisa para usar a opção 1.

### Com um drive só
Como tudo é lido para a memória no início, dá para trocar o disco no mesmo drive: troque, tecle `R` e o novo volume aparece no lugar do disco de origem. O programa só recusa o destino se ele for o próprio disco de origem (mesma unidade **e** mesmo nome de volume).

## Detalhes técnicos

- O código de boot **não fica embutido** no programa: ele é copiado do disco de origem, que por definição dá boot. Assim funciona com qualquer versão do ProDOS (1.x, 2.0.3, 2.4.x) e não redistribui código da Apple.
- O bootblock padrão do ProDOS é genérico: funciona tanto em Disk II (5,25") quanto em dispositivos de bloco (SmartPort, CFFA, Floppy Emu em modo HD, 3,5"), porque testa a ROM do slot em tempo de boot. Por isso dá para copiar de um tipo de dispositivo para outro.
- Só o bloco 0 é gravado. O bloco 1 (loader do SOS, do Apple III) não é mexido.
- A unidade de origem vem de `DEVNUM` ($BF30), que, quando um SYS é iniciado, contém a unidade de onde ele foi carregado.
- Só aparecem volumes que o `ON_LINE` reconhece como ProDOS. Um disco que não é ProDOS (DOS 3.3, sem formatação) não pode virar bootável com este programa: formate-o antes.
- O PRODOS, ao dar boot, executa o **primeiro** arquivo `*.SYSTEM` do diretório raiz. Como o `BASIC.SYSTEM` copiado entra no fim do diretório, se o disco já tiver outro `.SYSTEM` antes dele, o outro é que vai rodar.

### Mapa de memória
```
$0800-$0BFF  buffer de E/S do ProDOS
$0C00-$0DFF  bloco 0 da origem
$0E00-$0FFF  bloco 0 do destino
$1000-$10FF  buffer do ON_LINE
$1100-$113F  pathname
$2000-$2CB8  programa (3257 bytes; limite $2FFF)
$3000-$7FFF  PRODOS        (até 20 KB)
$8000-$B7FF  BASIC.SYSTEM  (até 14 KB)
```

### Montagem
```
ca65 instboot_v2.s -o instboot_v2.o -l instboot_v2.lst
ld65 -C instboot.cfg instboot_v2.o -o INSTBOOT.SYSTEM -m instboot_v2.map
java -jar AppleCommander-ac.jar -pro140 instboot_v2.po INSTBOOT
java -jar AppleCommander-ac.jar -p instboot_v2.po INSTBOOT.SYSTEM SYS 0x2000 < INSTBOOT.SYSTEM
```

### Testes
`python3 testa_v2.py INSTBOOT_v2.SYSTEM` (precisa de `pip install py65`). Executa o binário real numa CPU 6502 emulada, com as chamadas MLI implementadas em Python sobre volumes falsos. Cenários: caso normal; repetição (boot igual + substituir arquivos travados); navegação/teclas inválidas/ESC/R; disco protegido; boot diferente recusado + disco cheio; um drive só com troca de disco; cópia num disco sem bootblock (aviso); origem sem arquivos de sistema; origem com bloco 0 inválido.
**Não foi testado** num Apple II real nem em emulador com ProDOS de verdade: as rotinas de tela e o MLI foram simulados.

## Histórico
- **v1** — fluxo único: escolhe o drive, grava o boot, pergunta arquivo por arquivo.
- **v2** — menu principal com duas opções (instalar bootblock / copiar arquivos de sistema); nas duas, lista os drives e pede o destino. Aviso quando se copiam arquivos para um disco sem bootblock.
