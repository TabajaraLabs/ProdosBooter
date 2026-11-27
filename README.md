# ProdosBooter

Ferramentas para tornar **bootáveis** discos e imagens de disco **ProDOS** do Apple II. Elas gravam o bootblock (bloco 0, os 2 setores de código de boot) e, se você quiser, incluem os arquivos de sistema.

| Ferramenta | Roda em | Trabalha sobre | Versão |
|---|---|---|---|
| **INSTBOOT.SYSTEM** | Apple II (ProDOS 8) | Discos e volumes on-line (disquete, 3,5", partição de 32 MB) | v3 |
| **PRODBOOT** | PC: MS-DOS e Windows | Arquivos de imagem (`.PO .DSK .HDV .2MG .NIB .DC42`…) | v1 |

*English summary: tools to make ProDOS volumes bootable by writing the boot block (block 0) and optionally adding the system files. INSTBOOT.SYSTEM runs on the Apple II; PRODBOOT runs on DOS/Windows and works on disk image files, with the boot block, PRODOS 2.4.3, BASIC.SYSTEM 1.7 and the Bitsy Bye launcher embedded in a single executable. The user interface is in Portuguese.*

Organização do repositório: em cada diretório, **na raiz fica só a versão atual**; as anteriores ficam em `arquivo/`.

---

## PRODBOOT (PC) — pasta [`PC/`](PC)

Um único executável, que já traz dentro o bootblock, o **PRODOS 2.4.3**, o **BASIC.SYSTEM 1.7** e o **QUIT.SYSTEM** (que abre o Bitsy Bye).

| Executável | Para |
|---|---|
| [`PC/bin_v1/PRODBOOT.EXE`](PC/bin_v1/PRODBOOT.EXE) | MS-DOS 16 bits (DOS real, FreeDOS, DOSBox) |
| [`PC/bin_v1/PRODBOTW.EXE`](PC/bin_v1/PRODBOTW.EXE) | Windows (console Win32; o Windows de 64 bits não roda programas DOS de 16 bits) |

```
PRODBOOT [opcoes] imagem
  /S  responde SIM a todas as perguntas
  /N  so grava o bootblock (nao mexe nos arquivos)
  /B  faz copia de seguranca da imagem (.BAK) antes de alterar
  /I  so mostra informacoes, nao altera nada
  /Y  com /S: inclui o Bitsy Bye (QUIT.SYSTEM, 1 bloco) em vez do
      BASIC.SYSTEM (21 blocos)
```

O que ele faz:
1. **Reconhece o formato** da imagem:
   - `.PO`, `.HDV` e `.IMG`, até 32 MB;
   - `.DSK` e `.DO` (o `.DSK` pode estar em qualquer das duas ordens; o programa testa e decide);
   - `.2MG` (ordem DOS, ProDOS ou nibble);
   - DiskCopy 4.2;
   - `.NIB`.
2. **Grava o bootblock.** Se já houver um bootblock ProDOS diferente, pergunta antes de substituir.
3. **Confere PRODOS e BASIC.SYSTEM.** Para os que faltarem, verifica o espaço (blocos e entradas do diretório raiz) e oferece as opções que cabem:
   - 1) PRODOS + BASIC.SYSTEM: 56 blocos
   - 2) PRODOS + **Bitsy Bye**: 36 blocos
   - 3) só o PRODOS: 35 blocos, quando o disco já tem um `.SYSTEM` próprio

Documentação completa: [`PC/LEIA-ME_PC_v1.pdf`](PC/LEIA-ME_PC_v1.pdf) ([.md](PC/LEIA-ME_PC_v1.md)).

---

## INSTBOOT.SYSTEM (Apple II) — raiz do repositório

Utilitário ProDOS 8 para Apple II+, IIe, IIc e IIgs. Roda a partir de qualquer volume e de qualquer pasta, inclusive de uma partição de 32 MB que ainda não dá boot, e pode tornar bootável a própria partição.

```
==== MENU PRINCIPAL ====
  1) INSTALAR BOOTBLOCK
  2) COPIAR ARQUIVOS DE SISTEMA
     (PRODOS E BASIC.SYSTEM)
  3) CAPTURAR BOOTBLOCK DE UM DRIVE
  ESC) SAIR
```

| Arquivo | Conteúdo |
|---|---|
| `instboot_v3.po` | Imagem de disco 140K com o `INSTBOOT.SYSTEM` |
| `INSTBOOT_v3.SYSTEM` | Binário (tipo SYS, aux $2000); no Apple II o nome deve ser `INSTBOOT.SYSTEM` |
| `instboot_v3.s`, `.lst`, `.map`, `instboot.cfg` | Fonte 6502 (ca65), listagem, mapa, configuração do ld65 |
| `bootblock.bin` | Bootblock embutido (512 bytes) |
| `testa_v3.py`, `teste_v3_saida.txt` | Simulador de teste (CPU 6502 + ProDOS emulado) e resultado |
| `LEIA-ME_v2.pdf` ([.md](LEIA-ME_v2.md)) | Documentação completa |

O bootblock vem do arquivo `BOOTBLOCK` (na pasta do programa) ou da cópia embutida. PRODOS e BASIC.SYSTEM são procurados na pasta do programa e na raiz do volume dele.

---

## Montagem e testes

- **INSTBOOT:** [cc65](https://github.com/cc65/cc65) e [AppleCommander](https://github.com/AppleCommander/AppleCommander).
- **PRODBOOT:** [Open Watcom v2](https://github.com/open-watcom/open-watcom-v2). Para gerar o `embed_v1.h`, use a imagem `ProDOS_2_4_3.po`, de [releases.prodos8.com](https://releases.prodos8.com) (ela não está no repositório).
- **Testes do PRODBOOT:** emulador de DOS [emu2](https://github.com/dmsc/emu2) + AppleCommander. São 17 grupos de casos, todos passando:
  - todos os formatos;
  - imagens reais `.NIB` e `.2MG`, incluindo 32 MB;
  - DiskCopy;
  - falta de espaço e diretório raiz cheio;
  - as opções do Bitsy Bye.

Comandos exatos nos LEIA-ME de cada ferramenta.

**Ainda não testado num Apple II real.** A versão Windows do PRODBOOT ainda não foi executada, só compilada.

## Créditos e origem do que vai embutido

Desenvolvido por [Tabajara Labs](https://tabalabs.com.br).

- **Bootblock:** código da Apple Computer. É o mesmo, byte a byte, desde o ProDOS 8 1.x; o do ProDOS 8 V1.9 e o do 2.4.3 são idênticos.
- **PRODOS 2.4.3, BASIC.SYSTEM 1.7 e QUIT.SYSTEM** (no PRODBOOT): versão do ProDOS 8 mantida pela comunidade (John Brooks e colaboradores, [github.com/ProDOS-8](https://github.com/ProDOS-8)), derivada do ProDOS 8 da Apple. **Não é uma versão oficial da Apple**, que encerrou o suporte ao ProDOS há mais de duas décadas.
- A inclusão desses arquivos é feita pelo autor do projeto, que assume a distribuição. A Apple liberou há décadas o uso não comercial do ProDOS.

## Histórico

- **INSTBOOT v1** — fluxo único; bootblock copiado do disco de origem.
- **INSTBOOT v2** — menu com duas opções (bootblock / arquivos de sistema).
- **INSTBOOT v3** — bootblock embutido ou em arquivo; opção de capturar bootblock; validação do bootblock; roda de qualquer volume/pasta.
- **PRODBOOT v1** (PC) — imagem de disco como parâmetro; vários formatos; PRODOS 2.4.3, BASIC.SYSTEM e Bitsy Bye embutidos.
