# ProdosBooter — INSTBOOT.SYSTEM

Utilitário **ProDOS 8** para Apple II que torna bootável um disco ProDOS que não dá boot.
Ele grava o bootblock (bloco 0, os 2 setores de código de boot) e, se você quiser, copia `PRODOS` e `BASIC.SYSTEM` para o disco.

Roda em Apple II+, IIe, IIc e IIgs, a partir de **qualquer volume e de qualquer pasta**: disquete 5,25", 3,5" ou partição de 32 MB (CFFA, Floppy Emu, BOOTI etc.). Consegue tornar bootável até a partição onde ele próprio está.

*English summary: a ProDOS 8 utility that makes a ProDOS volume bootable by writing the boot block (block 0) and optionally copying `PRODOS` and `BASIC.SYSTEM`. Runs from any volume or folder, including non-bootable 32 MB partitions. The user interface is in Portuguese.*

Versão atual: **v3**

## Menu

```
==== MENU PRINCIPAL ====
  1) INSTALAR BOOTBLOCK
  2) COPIAR ARQUIVOS DE SISTEMA
     (PRODOS E BASIC.SYSTEM)
  3) CAPTURAR BOOTBLOCK DE UM DRIVE
  ESC) SAIR
```

Em todas as opções o programa lista os drives (volumes ProDOS on-line, com slot e drive) e pede o destino.

1. **Instalar bootblock**: grava o bootblock no disco escolhido. Avisa se o disco já tem um bootblock igual ou diferente, e se falta o `PRODOS` na raiz.
2. **Copiar arquivos de sistema**: copia `PRODOS` e `BASIC.SYSTEM` para a raiz do destino. Mantém tipo, permissões e datas, e pergunta antes de substituir.
3. **Capturar bootblock**: lê o bloco 0 de um drive e salva como arquivo `BOOTBLOCK` na pasta do programa. A partir daí, esse é o bootblock usado.

## De onde vêm o bootblock e os arquivos

- **Bootblock:** o arquivo `BOOTBLOCK` (512 bytes) na pasta do programa, se existir. Se não existir, a cópia embutida no programa, que é o bootblock do ProDOS 8 V1.9.
- O bootblock só é aceito se o 1º byte for `$01` e o bloco contiver o texto `PRODOS`. Isso separa o boot verdadeiro do bloco 0 que alguns formatadores gravam (como o AppleCommander), que só mostra uma mensagem.
- **PRODOS / BASIC.SYSTEM:** procurados primeiro na pasta do programa e depois na raiz do volume dele. São gravados sempre na raiz do destino.

## Arquivos do repositório

| Arquivo | Conteúdo |
|---|---|
| `instboot_v3.po` | Imagem de disco 140K (ordem ProDOS) com o `INSTBOOT.SYSTEM` |
| `INSTBOOT_v3.SYSTEM` | Binário puro, tipo SYS ($FF), aux $2000. No Apple II o nome deve ser `INSTBOOT.SYSTEM` |
| `instboot_v3.s` | Fonte em assembly 6502 (ca65) |
| `instboot_v3.lst`, `instboot_v3.map` | Listagem e mapa do montador |
| `instboot.cfg` | Configuração do ld65 |
| `bootblock.bin` | Bootblock embutido (512 bytes) |
| `testa_v3.py` | Simulador de teste: CPU 6502 (py65) com MLI e Monitor emulados |
| `teste_v3_saida.txt` | Saída da última execução dos testes |
| `LEIA-ME_v2.md` | **Documentação completa**: uso, limitações, mapa de memória, testes |
| `arquivo/` | Versões anteriores (v1 e v2) |

## Montagem

Precisa do [cc65](https://github.com/cc65/cc65) e, para gerar a imagem, do [AppleCommander](https://github.com/AppleCommander/AppleCommander).

```
ca65 instboot_v3.s -o instboot_v3.o -l instboot_v3.lst
ld65 -C instboot.cfg instboot_v3.o -o INSTBOOT_v3.SYSTEM -m instboot_v3.map
java -jar AppleCommander-ac.jar -pro140 instboot_v3.po INSTBOOT
java -jar AppleCommander-ac.jar -p instboot_v3.po INSTBOOT.SYSTEM SYS 0x2000 < INSTBOOT_v3.SYSTEM
```

## Testes

```
pip install py65
python3 testa_v3.py
```

O simulador roda o binário real numa CPU 6502 emulada. As chamadas do ProDOS (MLI) são emuladas em Python sobre volumes de teste, com subpastas, prefixo e partição de 32 MB. São 9 cenários, todos passando.
O programa **ainda não foi testado num Apple II real** nem num emulador com ProDOS de verdade.

## Limitações

- Só aparecem volumes que o ProDOS reconhece. Discos DOS 3.3 ou sem formatação precisam ser formatados antes.
- O bootblock procura o `PRODOS` só nos 4 primeiros blocos do diretório raiz (cerca de 51 entradas). Numa partição com a raiz muito cheia, o boot pode falhar.
- O ProDOS executa o **primeiro** arquivo `*.SYSTEM` da raiz no boot.

Detalhes em [`LEIA-ME_v2.md`](LEIA-ME_v2.md).

## Créditos

Desenvolvido por [Tabajara Labs](https://tabalabs.com.br).
O bootblock embutido (`bootblock.bin`) é código da Apple Computer, extraído de um disco com ProDOS 8 V1.9. O ProDOS é © Apple Computer, Inc., 1983-90.
