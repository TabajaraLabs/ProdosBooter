# ProdosBooter

Ferramentas para tornar **bootáveis** discos e imagens de disco **ProDOS** do Apple II e para **criar imagens de disco novas**, vazias ou já bootáveis. Elas gravam o bootblock (bloco 0, os 2 setores de código de boot) e, se você quiser, incluem os arquivos de sistema.

| Ferramenta | Roda em | Trabalha sobre | Versão |
|---|---|---|---|
| **PRODBOOT.SYSTEM** | Apple II (ProDOS 8) | Volumes on-line **e arquivos de imagem** (`.PO .DO .DSK .2MG .HDV`) em qualquer pasta; cria imagens de disquete | **v3** (atual) |
| INSTBOOT.SYSTEM | Apple II (ProDOS 8) | Volumes on-line; cria imagens de disquete | v4 (substituído pelo PRODBOOT.SYSTEM; em `arquivo/`) |
| PRODBOOT (PC) | MS-DOS e Windows | Arquivos de imagem, inclusive `.NIB`, DiskCopy e 32 MB | v4 (congelado, sem novas versões; em `PC/`) |

*English summary: PRODBOOT.SYSTEM v3 speaks **Portuguese, English and Spanish** (press P, E or S on the main menu). Tools to make ProDOS volumes bootable by writing the boot block (block 0) and optionally adding the system files, and to create new ProDOS disk images (empty or bootable). PRODBOOT.SYSTEM (current, Apple II) has a small volume/folder browser and works on whole volumes or on disk image files stored on them; it creates 140K/800K floppy images in any folder. The older INSTBOOT.SYSTEM is archived. The PC version (frozen at v4) runs on DOS/Windows, works on disk image files and creates 140K, 800K and 32 MB images, with the boot block, PRODOS 2.4.3, BASIC.SYSTEM 1.7 and the Bitsy Bye launcher embedded in a single executable. The user interface is in Portuguese.*

Organização do repositório: em cada diretório, **na raiz fica só a versão atual**; as anteriores ficam em `arquivo/`. Desde 29/11/2026 o desenvolvimento é **só para o Apple II**: o programa passou a se chamar **PRODBOOT.SYSTEM** e a numeração recomeçou em **v1**. A versão PC ficou congelada na v4.

---

## PRODBOOT.SYSTEM (Apple II) — raiz do repositório

Utilitário ProDOS 8 para Apple II+, IIe, IIc e IIgs. Roda a partir de qualquer volume e de qualquer pasta, inclusive de uma partição de 32 MB que ainda não dá boot.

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

- **Três idiomas:** português, inglês e espanhol, escolhidos na última linha do menu (teclas P, E, S).

- Um **navegador** (setas, RETURN, ESC) escolhe o alvo. O alvo pode ser um **volume inteiro** (`<TODO O VOLUME>`) ou um **arquivo de imagem** guardado em qualquer pasta (`.PO`, `.DO`, `.DSK`, `.2MG`, `.2IMG`, `.HDV`, nas ordens ProDOS e DOS).
- Nas imagens, o programa usa suas próprias rotinas de sistema de arquivos ProDOS (diretório, bitmap, seedling/sapling) e confere o espaço antes de gravar.
- As opções 4 e 5 criam, em qualquer pasta, um **arquivo de imagem de disquete** (`.PO`, `.DSK` ou `.2MG`, 140K ou 800K) já formatado. Na opção 5, a imagem já vem com o bootblock, o PRODOS e o BASIC.SYSTEM ou o Bitsy Bye.
  - Antes de criar, o programa confere o espaço no volume e se a raiz tem entrada livre.
  - Uma imagem de 140K leva cerca de 10 s no Apple IIe (medido).
- A opção 6 mostra o estado do alvo e deixa **escolher qual `.SYSTEM` inicializa** o disco.

| Arquivo | Conteúdo |
|---|---|
| `prodboot_v3.po` | Disco 140K **inicializável**: PRODOS 2.4.3 e `PRODBOOT.SYSTEM`, que abre sozinho no boot, mais BASIC.SYSTEM e QUIT.SYSTEM (Bitsy Bye) |
| `PRODBOOT_v3.SYSTEM` | Binário (tipo SYS, aux $2000); no Apple II o nome deve ser `PRODBOOT.SYSTEM` |
| `prodboot_v3.s`, `.lst`, `.map`, `prodboot.cfg` | Fonte 6502 (ca65), listagem, mapa, configuração do ld65 |
| `bootblock.bin` | Bootblock embutido (512 bytes) |
| `testa_prodboot_v3.py`, `prodosvol.py`, `teste_prodboot_v3_saida.txt` | Simulador de teste e resultado (15 cenários). O simulador tem uma CPU 6502 e o ProDOS emulado sobre volumes ProDOS reais; tudo o que o programa grava é conferido pelo AppleCommander |
| `fixbr_v1.py` | Corrige os desvios fora de alcance do 6502 no fonte |
| `tela40_v1.py` | Confere, nos 3 idiomas, que nenhum texto passa das 40 colunas |
| `tools/pb_host_v1.py`, `tools/atpg_host.py` | Testes no Apple IIe real pela Super Serial (ponte serial v7 + loader do AppleTree) |
| `LEIA-ME_PRODBOOT_v3.pdf` ([.md](LEIA-ME_PRODBOOT_v3.md)) | Documentação completa |

O bootblock vem do arquivo `BOOTBLOCK` (na pasta do programa) ou da cópia embutida. PRODOS, BASIC.SYSTEM e QUIT.SYSTEM são procurados na pasta do programa e na raiz do volume dele.

O antecessor, **INSTBOOT.SYSTEM v1–v4**, está em [`arquivo/`](arquivo).

---

### Disco antigo que pede "ENHANCED APPLE IIE"

Os ProDOS 2.0.x exigem um IIe Enhanced ou mais novo. Num **IIe não Enhanced** (6502 original), o disco para com `REQUIRES ENHANCED APPLE IIE OR LATER`. Para trocar o ProDOS dele pelo 2.4.3, que serve para os dois:

1. Inicialize o micro pelo disco do programa (`prodboot_v3.po`), e **não** pelo disco antigo.
2. Deixe o disco antigo como segundo volume.
3. No menu: **2**, escolha o disco antigo, `<TODO O VOLUME>`, **1** (PRODOS + BASIC.SYSTEM) e responda **S** para substituir os dois arquivos.
4. Inicialize pelo disco antigo. Os outros arquivos dele continuam lá.

O programa que está no disco também precisa funcionar no 6502: trocar o ProDOS não resolve um programa que exige 65C02.

## PRODBOOT (PC) — pasta [`PC/`](PC) — congelado na v4

Não recebe mais versões novas; continua útil para `.NIB`, DiskCopy e imagens de 32 MB, que o Apple II não trata. Um único executável, que já traz dentro o bootblock, o **PRODOS 2.4.3**, o **BASIC.SYSTEM 1.7** e o **QUIT.SYSTEM** (que abre o Bitsy Bye).

| Executável | Para |
|---|---|
| [`PC/bin_v4/PRODBOOT.EXE`](PC/bin_v4/PRODBOOT.EXE) | MS-DOS 16 bits (DOS real, FreeDOS, DOSBox) |
| [`PC/bin_v4/PRODBOTW.EXE`](PC/bin_v4/PRODBOTW.EXE) | Windows (console Win32; o Windows de 64 bits não roda programas DOS de 16 bits) |

```
PRODBOOT [opcoes] imagem
PRODBOOT /C  [/T:tam] [/V:nome] imagem   cria imagem vazia
PRODBOOT /CB [/T:tam] [/V:nome] imagem   cria imagem bootavel
  /S  responde SIM a todas as perguntas
  /N  so grava o bootblock (nao mexe nos arquivos)
  /B  faz copia de seguranca da imagem (.BAK) antes de alterar
  /I  so mostra informacoes, nao altera nada
  /Y  com /S: inclui o Bitsy Bye (QUIT.SYSTEM, 1 bloco) em vez do
      BASIC.SYSTEM (21 blocos)
  /T:140 /T:800 /T:32M  tamanho da imagem nova (senao pergunta)
  /V:nome  nome do volume da imagem nova (senao pergunta)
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
4. **Cria imagens novas** (`/C` vazia, `/CB` bootável), já formatadas em ProDOS:
   - 140K, 800K ou **HD de 32 MB**;
   - em qualquer formato que ele lê; o formato vem da extensão do nome.

Documentação completa: [`PC/LEIA-ME_PC_v4.pdf`](PC/LEIA-ME_PC_v4.pdf) ([.md](PC/LEIA-ME_PC_v4.md)).

---

## Montagem e testes

- **PRODBOOT.SYSTEM (Apple II):** [cc65](https://github.com/cc65/cc65) e [AppleCommander](https://github.com/AppleCommander/AppleCommander).
- **PRODBOOT:** [Open Watcom v2](https://github.com/open-watcom/open-watcom-v2). Para gerar o `embed_v4.h`, use a imagem `ProDOS_2_4_3.po`, de [releases.prodos8.com](https://releases.prodos8.com) (ela não está no repositório).
- **Testes do PRODBOOT:** emulador de DOS [emu2](https://github.com/dmsc/emu2) + AppleCommander. São 21 grupos de casos, todos passando:
  - todos os formatos;
  - imagens reais `.NIB` e `.2MG`, incluindo 32 MB;
  - DiskCopy;
  - falta de espaço e diretório raiz cheio;
  - as opções do Bitsy Bye;
  - criação de imagens em 14 combinações de formato e tamanho, cada uma vazia, com BASIC.SYSTEM e com Bitsy Bye.
- **Testes do PRODBOOT.SYSTEM:** simulador 6502 (py65) com o MLI emulado sobre volumes ProDOS reais. São 15 cenários:
  - criação em todos os tipos;
  - opções 1/2/3/6 em volume inteiro e em imagens `.PO`, `.DSK` e `.2MG` (ordem ProDOS e DOS);
  - erros, falta de espaço e raiz cheia;
  - escolha de quem inicializa;
  - dispositivo que não guarda o bloco 0;
  - navegação e rolagem;
  - origem igual ao destino;
  - inglês e espanhol.

  O AppleCommander confere cada volume e cada imagem. Além disso, a v2 foi **testada no Apple IIe Enhanced real**, carregada e comandada pela Super Serial.

Comandos exatos nos LEIA-ME de cada ferramenta.

**O PRODBOOT.SYSTEM v3 roda no Apple IIe real, Enhanced e não Enhanced; falta testar num II+.** No Enhanced, foi testado nos três idiomas. No **não Enhanced** (6502 original, 23/12/2026), a opção 2 trocou o ProDOS 2.0.3 de um disco pelo 2.4.3; o disco, que antes parava no meio do boot, passou a inicializar e a gravar e ler sem erro. A versão Windows do PRODBOOT ainda não foi executada, só compilada.

## Créditos e origem do que vai embutido

Desenvolvido por [Tabajara Labs](https://tabalabs.com.br).

- **Bootblock:** código da Apple Computer. É o mesmo, byte a byte, desde o ProDOS 8 1.x; o do ProDOS 8 V1.9 e o do 2.4.3 são idênticos.
- **PRODOS 2.4.3, BASIC.SYSTEM 1.7 e QUIT.SYSTEM** (embutidos no PRODBOOT para PC): versão do ProDOS 8 mantida pela comunidade (John Brooks e colaboradores, [github.com/ProDOS-8](https://github.com/ProDOS-8)), derivada do ProDOS 8 da Apple. **Não é uma versão oficial da Apple**, que encerrou o suporte ao ProDOS há mais de duas décadas.
- A inclusão desses arquivos é feita pelo autor do projeto, que assume a distribuição. A Apple liberou há décadas o uso não comercial do ProDOS.

## Histórico

- **INSTBOOT v1** — fluxo único; bootblock copiado do disco de origem.
- **INSTBOOT v2** — menu com duas opções (bootblock / arquivos de sistema).
- **INSTBOOT v3** — bootblock embutido ou em arquivo; opção de capturar bootblock; validação do bootblock; roda de qualquer volume/pasta.
- **PRODBOOT v1** (PC) — imagem de disco como parâmetro; vários formatos; PRODOS 2.4.3, BASIC.SYSTEM e Bitsy Bye embutidos.
- **INSTBOOT v4** — opções 4 e 5: criar imagem de disquete (`.PO`/`.DSK`/`.2MG`, 140K/800K), vazia ou bootável.
- **PRODBOOT v2** (PC) — criar imagens vazias ou bootáveis de 140K, 800K e 32 MB (HD), em todos os formatos.
- **v4 (equalização)** — o PRODBOOT passa de v2 para v4, igualando a numeração ao INSTBOOT. Daqui em diante, as duas ferramentas avançam juntas.
- **PRODBOOT.SYSTEM v1** (Apple II, 29/11/2026) — nome novo e numeração recomeçando; desenvolvimento só para o Apple II. Traz:
  - navegador de volumes e pastas;
  - opções 1, 2, 3 e 6 sobre volume inteiro ou arquivo de imagem;
  - nova opção 6 (informações);
  - opção 2 com BASIC.SYSTEM, Bitsy Bye ou só PRODOS;
  - imagens novas em qualquer pasta.

  O INSTBOOT v1–v4 vai para `arquivo/`, e o PRODBOOT para PC fica congelado na v4.
- **PRODBOOT.SYSTEM v2** (Apple II, 29/11/2026, testado no IIe real):
  - criação de imagem rápida, com zeros em 16 KB e cache de trilha (140K em cerca de 10 s);
  - correção do tipo de imagem (a v1 criava sempre .2MG 800K no Apple real);
  - espaço e raiz cheia conferidos antes de criar;
  - bootblock conferido depois de gravar;
  - escolha de qual `.SYSTEM` inicializa;
  - textos e visual revistos, navegador sem piscar;
  - disco do programa inicializável, com PRODOS, BASIC.SYSTEM e Bitsy Bye.
- **PRODBOOT.SYSTEM v3** (Apple II, 29/11/2026, testado no IIe real, Enhanced e não Enhanced): português, inglês e espanhol no mesmo programa (teclas P, E, S no menu); arquivos de sistema copiados 512 bytes por vez; nunca copia um arquivo sobre ele mesmo; perguntas mais curtas.

## Licença

Conteúdo original sob **CC BY‑NC 4.0**: uso livre, inclusive em outros projetos, **desde que citada a origem (Tabajara Labs)** e **sem fins comerciais**. Detalhes em [`LICENCA.md`](LICENCA.md); texto legal em `LICENSE`. Material de terceiros mantém as licenças originais.
