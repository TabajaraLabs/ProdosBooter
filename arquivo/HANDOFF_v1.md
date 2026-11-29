# HANDOFF — ProdosBooter (INSTBOOT → PRODBOOT para Apple II)

Versão 1 deste handoff — 29/11/2026. Para retomar o trabalho numa conversa nova.

## 1. O que é o projeto

Utilitário **ProDOS 8 para Apple II** (6502, assembly ca65) que torna bootáveis discos ProDOS e cria imagens de disco. Hoje se chama **INSTBOOT.SYSTEM v4**. Funções do menu:

1. **Instalar bootblock** (bloco 0) num volume on-line.
2. **Copiar arquivos de sistema** (PRODOS + BASIC.SYSTEM) para a raiz de um volume.
3. **Capturar bootblock** de um drive para o arquivo `BOOTBLOCK`.
4. **Criar imagem de disquete vazia** (arquivo `.PO`/`.DSK`/`.2MG`, 140K ou 800K) num volume.
5. **Criar imagem de disquete bootável**: idem, com PRODOS + BASIC.SYSTEM ou + Bitsy Bye (QUIT.SYSTEM).

Também existe o **PRODBOOT v4 para PC** (DOS/Windows, C/Open Watcom), mas ele foi **abandonado** em 29/11/2026. Não mexer nele, a não ser que o autor peça.

## 2. Decisões em vigor (29/11/2026)

- **Só o Apple II** daqui em diante.
- Próxima versão: nome **PRODBOOT** (`PRODBOOT.SYSTEM`) e **numeração recomeçando em v1** (PRODBOOT v1). O INSTBOOT v1–v4 fica em `arquivo/`.
- O plano da próxima versão está em **`PROXIMA_VERSAO_v2.pdf`** (`.md` ao lado):
  - menu com 6 funções (inclui "informações");
  - `PRODBOOT ?` por comando externo do BASIC.SYSTEM;
  - navegador de arquivos e trabalho sobre arquivos de imagem.
  - Etapas sugeridas: (1) renomear + menu, (2) `PRODBOOT ?`, (3) navegador + imagens.
- O ProDOS 2.4.x **não é oficial da Apple**: é da comunidade (John Brooks e colaboradores). O bootblock é da Apple e é o mesmo desde o 1.x. Não chamar o 2.4.3 de "oficial".
- O autor autoriza e assume a distribuição dos arquivos de sistema embutidos (uso não comercial).

## 3. Onde está tudo

- **Pasta de trabalho (Windows):** `C:\Users\Alexandre\Documents\Claude\Apple II\ProDOS_InstBoot`.
  - No início da sessão, pedir acesso a `~/Documents/Claude/Apple II/ProDOS_InstBoot`.
  - No terminal ligado ao PC (device_bash), ela aparece como `$HOME/mnt/Claude/Apple II/ProDOS_InstBoot` (ou `$HOME/mnt/ProDOS_InstBoot`, conforme a pasta conectada).
  - O autor **não consegue adicionar pastas no meio da conversa**: se faltar alguma, ele abre uma conversa nova.
- **GitHub:** https://github.com/TabajaraLabs/ProdosBooter, branch `main`, último commit `f7d5267` (v4 equalizada). A pasta local e o repositório estavam **idênticos** (63 arquivos), exceto as duas imagens de entrada e os lembretes/handoff criados depois.
- **Base de conhecimento do autor:** `E:\Arvore do Conhecimento` (manuais, discos). Imagens ProDOS reais usadas nos testes:
  - `Apple - Todos\discos apple\disk_utils\Bag of Tricks 2.nib`
  - `...\Pro Disk Arranger.nib`
  - `...\communications\AppleTerm 1.0 on 800k image.2mg`
  - `...\cracking\Post-Demuffin Patcher v1.20150504.2mg` (32 MB)
  - O bootblock embutido veio de `Documents\Claude\Apple II\RamWorks_IIII\rwtest\RWTEST_v2.po` (ProDOS 8 V1.9).

### Arquivos na raiz da pasta (versão corrente)
| Arquivo | O que é |
|---|---|
| `instboot_v4.s` | Fonte 6502 (ca65) |
| `instboot.cfg` | Configuração do ld65: carga em $2000, máximo de $2000 bytes |
| `bootblock.bin` | Bootblock embutido (`.incbin`) |
| `INSTBOOT_v4.SYSTEM`, `instboot_v4.po` | Binário e imagem 140K |
| `instboot_v4.lst/.map` | Listagem e mapa |
| `testa_v4.py`, `teste_v4_saida.txt` | Simulador de teste e resultado (15 cenários OK) |
| `LEIA-ME_v4.md/.pdf` | Documentação do usuário |
| `README.md/.pdf` | Página do GitHub |
| `PROXIMA_VERSAO_v2.md/.pdf` | Plano da próxima versão |
| `HANDOFF_v1.md` | Este arquivo |
| `ProDOS_2_4_3.po` | Imagem do ProDOS 2.4.3 (releases.prodos8.com, MD5 `0577bdbb...`). **Fora do git** |
| `IC_Tester_ProDOS_v12.po` | Imagem de teste do autor. **Fora do git** |
| `arquivo/` | INSTBOOT v1–v3, LEIA-ME v1–v3, lembretes v1 |
| `PC/` | PRODBOOT v4 para PC (abandonado). `PC/embed_v4.h` ainda é usado pelo `testa_v4.py` (dados reais do PRODOS/BASIC/QUIT) |

## 4. Regras do autor (seguir sempre)

- **Versão no nome** de tudo que for gerado (`_v1`, `_v2`...). Cada alteração ganha um número novo.
- Na **raiz de cada diretório, só a versão corrente**; as anteriores vão para `arquivo/`, **movendo, nunca apagando**.
- **Pedir autorização antes de apagar** qualquer arquivo nas pastas dele.
- Todo `.md` gerado tem **PDF ao lado**, menos os HANDOFF.
- **Atualizar todos os arquivos do projeto** (LEIA-ME, README) a cada mudança, sem precisar pedir.
- Respostas **longas e didáticas**, em português.

## 5. Recriar as ferramentas (o ambiente do Claude não guarda nada entre sessões)

```
# cc65 (ca65/ld65), compilado do fonte
git clone --depth 1 https://github.com/cc65/cc65.git && make -C cc65 -j8 bin
# AppleCommander (criar/conferir imagens)
curl -sSL -o ac.jar https://github.com/AppleCommander/AppleCommander/releases/download/1.9.0/AppleCommander-ac-1.9.0.jar
# simulador 6502
pip install py65 --break-system-packages
```
- **Montar:**
  ```
  ca65 instboot_v4.s -o instboot_v4.o -l instboot_v4.lst
  ld65 -C instboot.cfg instboot_v4.o -o INSTBOOT_v4.SYSTEM -m instboot_v4.map
  ```
- **Imagem de disco:**
  ```
  java -jar ac.jar -pro140 x.po INSTBOOT
  java -jar ac.jar -p x.po INSTBOOT.SYSTEM SYS 0x2000 < INSTBOOT_v4.SYSTEM
  ```
- **Testes:** `AC_JAR=/caminho/ac.jar python3 testa_v4.py` (precisa de `bootblock.bin` e `PC/embed_v4.h`).
- **PDF:**
  ```
  pandoc -f gfm-tex_math_dollars X.md -s -c estilo.css -o X.html
  wkhtmltopdf -s A4 X.html X.pdf
  ```
  - Use `-f gfm-tex_math_dollars`: sem isso, os `$` dos endereços viram fórmula.
  - Use `gfm` (não markdown puro): senão, listas sem linha em branco antes saem emendadas.
- **Git:**
  - Clonar com `git clone --depth 1 https://github.com/TabajaraLabs/prodosbooter`; o repositório precisa ser anexado com add_repo, acesso push.
  - Antes de publicar, **conferir o MD5 de todos os arquivos** contra a pasta local.

## 6. Como o programa funciona por dentro (v4)

### Mapa de memória
```
$0800-$0BFF  buffer de E/S do ProDOS (um arquivo aberto por vez)
$0C00-$0DFF  bootblock em uso          $0E00-$0FFF  bloco 0 do drive escolhido
$1000-$10FF  buffer do ON_LINE         $1100-$11FF  pastas e pathname
$1200-$13FF  QUIT.SYSTEM               $1400/$1600/$1800/$1A00  blocos de trabalho A, B, índice, zeros
$2000-$3E95  programa (7830 bytes; limite $3FFF)
$4000-$8FFF  PRODOS (até 20 KB)        $9000-$BEFF  BASIC.SYSTEM (até 11,75 KB)
```

### Pontos-chave
- **Origem dos arquivos:** a pasta do programa vem do `GET_PREFIX`; se o prefixo estiver vazio, usa a raiz do volume de `DEVNUM` ($BF30). PRODOS, BASIC.SYSTEM, QUIT.SYSTEM e BOOTBLOCK são procurados na pasta e depois na raiz, e lidos para a memória no início (dá para trocar disco num drive só).
- **Validação de bootblock:** 1º byte `$01` **e** o texto "PRODOS" no bloco. O bloco 0 do AppleCommander começa com `$01`, mas só mostra uma mensagem.
- **Criação de imagem (opções 4/5):**
  - o programa cria o arquivo, enche com zeros (WRITE de 512 em 512) e grava os blocos com `SET_MARK` + `WRITE`;
  - na ordem DOS (`.DSK`), cada bloco vira 2 setores: tabela `PO2DO` = 0,14,13,…,1,15;
  - diretório nos blocos 2–5 (data do relógio $BF90), bitmap no 6, arquivos a partir do 7 (seedling/sapling);
  - tipo do arquivo: `.PO`/`.DSK` = BIN $06; `.2MG` = $E0/$0130.
- **Entrada de texto:** `GETLN1` ($FD6F); a linha fica em $0200 e o tamanho em X.
- **Armadilhas do ca65:**
  - desvios condicionais só alcançam ±127 bytes; use o macro `JCS` ou `bcc +3 / jmp`;
  - em `'3'|$80+1`, use parênteses: `('3'|$80)+1`.
- **Simulador (`testa_v4.py`):**
  - emula o MLI: ON_LINE, READ/WRITE_BLOCK, GET/SET_FILE_INFO, CREATE, DESTROY, OPEN, READ, WRITE, SET_MARK, GET_EOF, CLOSE, GET_PREFIX, QUIT;
  - emula o Monitor (COUT, RDKEY, GETLN1);
  - as teclas são uma lista: um caractere por tecla, ou `'>texto'` para uma linha de GETLN;
  - os volumes são falsos (`Vol(nome, unidade, bloco0, arquivos, wp, free)`);
  - as imagens criadas são extraídas e conferidas pelo AppleCommander (`ac -i`, `-ll`, `-g`).

## 7. Testes que só o autor pode fazer
- Dar boot num Apple II real (ou emulador) com o INSTBOOT v4 e com imagens criadas pelas opções 4 e 5.
- (O programa nunca rodou em hardware real; todos os testes até aqui foram no simulador e conferidos pelo AppleCommander.)

## 8. Próximo passo

Começar a **etapa 1 do PRODBOOT v1** (ver `PROXIMA_VERSAO_v2.pdf`):
- renomear para `PRODBOOT.SYSTEM`; os arquivos passam a `prodboot_v1.s` etc.;
- menu com as 6 funções;
- na cópia de arquivos, as opções Bitsy Bye e "só PRODOS";
- a função "informações".

Antes, mover os arquivos do INSTBOOT v4 da raiz para `arquivo/`.
