# PRODBOOT v4 — versão PC do INSTBOOT.SYSTEM

*[English](LEIA-ME_PC_v4_en.md)*

Programa para **PC** (MS-DOS e Windows) que torna bootável uma **imagem de disco ProDOS** do Apple II:

1. grava o **bootblock** (bloco 0, os 2 setores de código de boot);
2. confere se a raiz tem **PRODOS** e **BASIC.SYSTEM**;
3. para os que faltarem, verifica se há **espaço** (blocos livres e entradas no diretório raiz) e pergunta se deve incluí-los. No lugar do BASIC.SYSTEM, pode incluir o **Bitsy Bye**, que ocupa muito menos.

Desde a v2: **cria imagens de disco novas**, já formatadas em ProDOS, **vazias** (`/C`) ou **bootáveis** (`/CB`):
- de disquete: 140K (5,25") e 800K (3,5");
- de **disco rígido (HD) de 32 MB**.

Tudo o que o programa grava está **dentro do executável**: bootblock, PRODOS 2.4.3, BASIC.SYSTEM 1.7 e QUIT.SYSTEM. Basta distribuir um único arquivo `.EXE`.

Tabajara Labs — 29/11/2026

---

## Executáveis

| Arquivo | Para | Tamanho |
|---|---|---|
| `bin_v4/PRODBOOT.EXE` | MS-DOS (16 bits): DOS real, FreeDOS, DOSBox | 75.240 bytes |
| `bin_v4/PRODBOTW.EXE` | Windows (console Win32): Windows de 32 e 64 bits | 90.112 bytes |

O Windows de 64 bits **não roda** programas DOS de 16 bits. Por isso há as duas versões, compiladas do mesmo fonte. Os nomes seguem o padrão 8.3 do DOS (sem o `_v4`), e a versão fica no nome da pasta.

A partir da **v4**, o PRODBOOT e o INSTBOOT (Apple II) usam a **mesma numeração de versão**.

## Uso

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

Exemplos:

```
PRODBOOT JOGOS.PO              pergunta tudo
PRODBOOT /B HD32.HDV           faz HD32.BAK antes de mexer
PRODBOOT /S DISCO.DSK          sem perguntas: bootblock + PRODOS + BASIC.SYSTEM
PRODBOOT /S /Y DISCO.DSK       sem perguntas: bootblock + PRODOS + Bitsy Bye
PRODBOOT /I DISCO.2MG          so mostra o estado da imagem
PRODBOOT /C NOVO.DSK           cria disquete 140K vazio (pergunta o nome do volume)
PRODBOOT /CB /T:32M HD.HDV     cria HD de 32 MB bootavel (pergunta o lancador)
PRODBOOT /CB /S /Y /T:800 /V:UTIL UTIL.2MG
                               cria 800K bootavel com Bitsy Bye, sem perguntas
```

No Windows, troque `PRODBOOT` por `PRODBOTW`. O programa retorna 0 quando dá certo e 1 em caso de erro, o que permite usá-lo em arquivos `.BAT`.

## Exemplo de execução

```
Imagem : BITSY.PO
Formato: 140K ordem ProDOS
Volume : /TESTE  (280 blocos, 272 livres)

Bootblock: o bloco 0 nao e boot ProDOS (ex.: so mensagem do formatador).
Bootblock: GRAVADO (2 setores / bloco 0).

PRODOS       : NAO ENCONTRADO
BASIC.SYSTEM : NAO ENCONTRADO

Espaco livre: 272 blocos e 50 entrada(s) no diretorio raiz.

Opcoes:
  1) PRODOS + BASIC.SYSTEM          56 blocos  (cabe)
  2) PRODOS + BITSY BYE             36 blocos  (cabe)
     (o Bitsy Bye e o seletor de programas do ProDOS 2.4;
      inclui o QUIT.SYSTEM, de 1 bloco, que o chama no boot)

Escolha (1, 2 ou N): 2
PRODOS       : INCLUIDO (17128 bytes)
QUIT.SYSTEM  : INCLUIDO (56 bytes) - Bitsy Bye no boot

Pronto: imagem alterada.
```

## Formatos de imagem

O formato é reconhecido sozinho, pelo cabeçalho e pelo tamanho. Em seguida, o programa confere se há um diretório ProDOS válido no bloco 2.

| Formato | Extensões | Observações |
|---|---|---|
| Ordem ProDOS | `.PO` `.HDV` `.IMG` | Qualquer tamanho: 140K, 800K, 32 MB (65.535 blocos) |
| Ordem DOS | `.DSK` `.DO` | 140K. O `.DSK` pode estar em qualquer ordem: o programa testa as duas e usa a que tem diretório ProDOS |
| 2IMG | `.2MG` `.2IMG` | Ordem DOS, ProDOS ou nibble, conforme o cabeçalho. Recusa imagens com a trava de gravação do cabeçalho |
| DiskCopy 4.2 | `.DC` `.DC42` `.IMAGE` | 400K/800K/1,44M. Recalcula o checksum depois de gravar |
| Nibble | `.NIB` | 35 trilhas × 6656 nibbles (GCR 6-and-2). Decodifica os setores e regrava só o campo de dados dos setores alterados; o resto da trilha fica intacto |

Não suportados:
- `.WOZ` (fluxo de bits, normalmente de discos protegidos) — pode entrar numa versão futura;
- `.D13` (13 setores, DOS 3.2, nunca é ProDOS);
- arquivos compactados ShrinkIt (`.SHK`, `.SDK`, `.BXY`), que são arquivos, não imagens de disco.

## Criar imagens novas (`/C` e `/CB`)

O **formato vem da extensão** do nome do arquivo, e o tamanho depende do formato:

| Extensão | Formato | Tamanhos |
|---|---|---|
| `.PO` `.IMG` | ordem ProDOS | 140K, 800K, 32 MB |
| `.HDV` | ordem ProDOS (usado em HD) | 140K, 800K, 32 MB |
| `.2MG` `.2IMG` | 2IMG, ordem ProDOS | 140K, 800K, 32 MB |
| `.DSK` `.DO` | ordem DOS | 140K |
| `.NIB` | nibble 6-and-2: 35 trilhas com campos de endereço e de dados completos, volume 254 | 140K |
| `.DC` `.DC42` `.IMAGE` | DiskCopy 4.2, com o checksum calculado | 800K |

Sequência:
1. Se o arquivo **já existe**, pergunta se substitui. Essa pergunta vem antes de todas as outras.
2. **Tamanho:** se o formato aceita mais de um e não foi dado `/T:`, pergunta (1 = 140K, 2 = 800K, 3 = 32 MB).
3. **Nome do volume:** sem `/V:`, pergunta, sugerindo o nome do arquivo (ENTER aceita). As regras do ProDOS valem: 1 a 15 caracteres, começando com letra, só letras, dígitos e ponto.
4. Com `/CB`: **PRODOS + BASIC.SYSTEM** (1) ou **PRODOS + Bitsy Bye** (2). Com `/S`, usa o BASIC.SYSTEM, ou o Bitsy Bye se houver `/Y`.
5. **Grava a imagem**:
   - bloco 0: bootblock;
   - blocos 2–5: diretório raiz (51 entradas), com o nome do volume e a data/hora atuais do PC;
   - bitmap a partir do bloco 6: 1 bloco até 4.096 blocos; 16 blocos no HD de 32 MB;
   - com `/CB`: `PRODOS` e o lançador.

Mesmo a imagem vazia leva o bootblock, como faz o formatador do ProDOS; sem o `PRODOS` ela não dá boot. Uma imagem vazia pode virar bootável depois, rodando o PRODBOOT nela normalmente.

| Imagem | Blocos | Livres — vazia | Com BASIC.SYSTEM | Com Bitsy Bye |
|---|---|---|---|---|
| 140K | 280 | 273 | 217 | 237 |
| 800K | 1.600 | 1.593 | 1.537 | 1.557 |
| 32 MB | 65.535 | 65.513 | 65.457 | 65.477 |

O HD de 32 MB tem 65.535 blocos (33.553.920 bytes), o máximo de um volume ProDOS.

Exemplo:
```
C:\> PRODBOOT /CB /T:32M HD.HDV
Nome do volume [HD]: MEUHD

Arquivos de sistema da imagem bootavel:
  1) PRODOS + BASIC.SYSTEM
  2) PRODOS + BITSY BYE (QUIT.SYSTEM; seletor de programas)

Escolha (1, 2 ou N): 1

Criando HD.HDV: ordem ProDOS (blocos), 65535 blocos, volume /MEUHD...
PRODOS       : INCLUIDO (17128 bytes)
BASIC.SYSTEM : INCLUIDO (10240 bytes)
Bootblock    : gravado (bloco 0)
Livres       : 65457 de 65535 blocos

Pronto: imagem BOOTAVEL criada.
```

Em `.BAT`, use `/S` e dê `/T:` e `/V:` para não haver perguntas. Se uma pergunta ficar sem resposta (entrada encerrada), o programa cancela com erro, em vez de ficar parado.

## O que o programa faz, passo a passo

### 1. Bootblock
- Grava no bloco 0 o bootblock embutido. Nas imagens de 5,25", são os setores 0 e 14 (ordem DOS) da trilha 0.
- Se a imagem já tiver exatamente esse bootblock, avisa e não grava.
- Se tiver outro bootblock ProDOS (1º byte `$01` e o texto `PRODOS` no bloco), **pergunta** antes de substituir.
- O bloco 0 gravado por formatadores como o AppleCommander também começa com `$01`, mas só mostra uma mensagem e não carrega o PRODOS. O programa o reconhece e substitui.
- O bloco 1 (loader do SOS, do Apple III) não é mexido.

### 2. Arquivos de sistema
Para cada arquivo que falta, o programa calcula os blocos necessários (dados + bloco de índice) e confere as entradas livres no **diretório raiz**, que no ProDOS tem tamanho fixo (51 entradas em 4 blocos). Depois mostra as opções que couberem:

| Opção | Inclui | Blocos | Quando usar |
|---|---|---|---|
| 1 | PRODOS + BASIC.SYSTEM | 56 | Disco para usar com o BASIC |
| 2 | PRODOS + Bitsy Bye (QUIT.SYSTEM) | 36 | Economiza 20 blocos; no boot aparece o seletor de programas |
| 3 | Só o PRODOS | 35 | Só aparece quando o disco já tem um `.SYSTEM` próprio (ex.: um programa que roda sozinho no boot) |

- Se o PRODOS já existir, as contas consideram só o que falta (BASIC.SYSTEM = 21 blocos, Bitsy Bye = 1 bloco).
- Se o PRODOS do disco for anterior ao 2.4 (o programa lê a versão dentro do arquivo), avisa que ele **não tem o Bitsy Bye**. Nesse caso o QUIT.SYSTEM cai no seletor antigo, que pede prefixo e nome do programa.
- Se nada couber: *NAO HA ESPACO SUFICIENTE*, com o motivo (blocos ou diretório cheio).
- Os arquivos incluídos mantêm tipo, aux type, permissões e datas originais da imagem do ProDOS 2.4.3.

### 3. Avisos no fim
- Sem `PRODOS` na raiz, o disco não dá boot.
- O ProDOS executa no boot o **primeiro** `*.SYSTEM` da raiz. Se houver outro antes do BASIC.SYSTEM ou do QUIT.SYSTEM, o programa avisa qual vai rodar.
- Se não houver nenhum `.SYSTEM`, o programa também avisa.

## Sobre o Bitsy Bye
O Bitsy Bye é o seletor de programas que vem **dentro do PRODOS 2.4**: ele roda quando um programa sai com QUIT. O `QUIT.SYSTEM` (56 bytes, 1 bloco, de John Brooks) só faz essa chamada ao QUIT. Ao ser o `.SYSTEM` executado no boot, ele leva direto ao Bitsy Bye, que lista os volumes e arquivos para você escolher o que rodar. Funciona em qualquer Apple II com 64K, inclusive no II+.

## O que vai embutido

| Item | Origem | Tamanho |
|---|---|---|
| Bootblock | Apple Computer; é o mesmo desde o ProDOS 8 1.x (o da imagem 2.4.3 é byte a byte igual ao do 1.9) | 512 bytes |
| PRODOS 2.4.3 | ProDOS 8 mantido pela comunidade (John Brooks e colaboradores, github.com/ProDOS-8), derivado do ProDOS 8 da Apple; **não é uma versão oficial da Apple** | 17.128 bytes |
| BASIC.SYSTEM 1.7 | Idem (distribuído com o ProDOS 2.4.3) | 10.240 bytes |
| QUIT.SYSTEM | John Brooks (distribuído com o ProDOS 2.4.3) | 56 bytes |

A fonte é a imagem `ProDOS_2_4_3.po`, de releases.prodos8.com (MD5 `0577bdbb9c082787d00d50c830a75d67`). A inclusão desses arquivos no executável foi autorizada pelo autor do projeto, que assume a distribuição; a Apple liberou há décadas o uso não comercial do ProDOS.

O ProDOS 2.4.3 roda em todos os Apple II com 64K, do II+ ao IIgs. O 2.0.x exigia 65C02.

## Arquivos do projeto

| Arquivo | Conteúdo |
|---|---|
| `prodboot_v4.c` | Fonte em C89 (Open Watcom) |
| `embed_v4.h` | Arquivos embutidos (gerado) |
| `gera_embed_v4.py` | Gera o `embed_v4.h` a partir de uma imagem ProDOS `.po` |
| `testa_pc_v4.py` | Testes automáticos |
| `teste_pc_v4_saida.txt` | Saída da última execução dos testes |
| `bin_v4/` | Executáveis DOS e Windows |
| `LEIA-ME_PC_v4.md` / `.pdf` | Este documento |
| `arquivo/` | Versões anteriores (v1, v2) |

## Como compilar

Com o [Open Watcom v2](https://github.com/open-watcom/open-watcom-v2):

```
python3 gera_embed_v4.py ProDOS_2_4_3.po embed_v4.h
wcl    -bt=dos -ml -ox -fe=PRODBOOT.EXE prodboot_v4.c      (DOS 16 bits)
wcl386 -bt=nt -l=nt -ox -fe=PRODBOTW.EXE prodboot_v4.c     (Windows)
```

Para trocar a versão do ProDOS embutida, basta rodar o `gera_embed_v4.py` com outra imagem (por exemplo, uma versão futura) e recompilar.

O programa no DOS usa o modelo *large* (dados > 64K). Ele lê e grava bloco a bloco, sem carregar a imagem inteira, por isso funciona com imagens de 32 MB mesmo no DOS.

## Testes

`testa_pc_v4.py` roda o `PRODBOOT.EXE` no emulador de DOS **emu2**. Cada imagem é conferida com o **AppleCommander**, uma ferramenta independente: antes e depois da execução, todos os arquivos são extraídos e comparados. Os arquivos incluídos têm de ser idênticos aos embutidos, e o bloco 0, igual ao bootblock.

**21 grupos de teste, todos passando:**

| # | Caso | Imagem |
|---|---|---|
| 1–2 | Ordem ProDOS 140K e 800K; 2ª execução não altera nada | AppleCommander |
| 3–4 | Ordem DOS `.DO` e `.DSK` (o mapeamento de setores foi validado com o AppleCommander) | Convertida |
| 5 | 2IMG real de 800K (AppleTerm, com PRODOS 1.1.1) | Sua biblioteca |
| 6 | 2IMG real de **32 MB** (Post-Demuffin Patcher), com bootblock diferente | Sua biblioteca |
| 7 | `.HDV` de 32 MB (o mesmo volume sem cabeçalho) | Sua biblioteca |
| 8 | 2IMG ordem DOS e ProDOS gerados; 2IMG travado; 2IMG DOS 3.3 (recusa) | Gerada / biblioteca |
| 9–10 | **NIB reais** (Bag of Tricks 2, Pro Disk Arranger): inclui o BASIC.SYSTEM e o AppleCommander lê tudo depois | Sua biblioteca |
| 11 | DiskCopy 4.2 de 800K, com checksum conferido | Gerada |
| 12 | Disco sem espaço: grava o bootblock, não inclui os arquivos | AppleCommander |
| 13 | Diretório raiz cheio (51 arquivos) | AppleCommander |
| 14 | Já tem PRODOS; bootblock diferente recusado; aviso do 1º `.SYSTEM` | AppleCommander |
| 15 | Bitsy Bye: opção 2, `/S /Y`, opção 3 (só PRODOS), opção que não cabe, resposta inválida | AppleCommander |
| 16 | PRODOS antigo (1.1.1) no disco: aviso de que não tem Bitsy Bye | NIB real |
| 17 | Recusar; `/I`; `/N`; `/B`; arquivo só leitura; imagem inválida; arquivo inexistente; tela de uso | Várias |
| 18 | **Criação** em 14 combinações de formato e tamanho (`.PO`/`.2MG`/`.2IMG` de 140K, 800K e 32 MB; `.HDV` 32 MB; `.IMG` 800K; `.DSK`/`.DO`/`.NIB` 140K; `.DC`/`.DC42`/`.IMAGE` 800K), cada uma **vazia, com BASIC.SYSTEM e com Bitsy Bye**, verificadas pelo AppleCommander. Em cada uma, o próprio PRODBOOT reconhece a imagem criada. | Criadas |
| 19 | Criação interativa: tamanho inválido e depois válido, nome de volume inválido e depois válido, escolha do lançador | Criada |
| 20 | Arquivo existente (recusar mantém, aceitar substitui); extensão inválida; tamanho que não serve no formato; `/V:` inválido; entrada encerrada | Várias |
| 21 | Fluxo completo: `.NIB` criado vazio e depois tornado bootável com Bitsy Bye | Criada |

Nas imagens criadas, o AppleCommander confere:
- nome do volume e total de blocos;
- blocos livres esperados;
- lista exata de arquivos e conteúdo byte a byte;
- bloco 0 igual ao bootblock;
- checksum no DiskCopy.

No `.NIB`, isso valida também os campos de endereço e de dados gerados.

Na v2, os testes pegaram:
- um laço infinito quando uma pergunta ficava sem resposta (entrada encerrada, como num `.BAT`). Agora o programa cancela com erro;
- a ordem das perguntas: o aviso de "arquivo já existe" agora vem antes de todas as outras.

Na v1, os testes pegaram dois erros antes da entrega:
- um erro clássico de 16 bits no DOS: um byte deslocado 8 bits ficava negativo num `int` de 16 bits e se estendia no sinal ao virar 32 bits. Isso estragava o checksum do DiskCopy e a leitura do 2IMG acima de 32.768 blocos;
- o reconhecimento da versão `PRODOS 1.1.1`, escrita sem o "8 V".

Limitações dos testes:
- A versão **Windows** compila do mesmo fonte, mas **não foi executada** aqui: não há Wine no meu ambiente.
- A verificação cruzada com o INSTBOOT (Apple) foi feita: o PRODBOOT lê as imagens criadas pelo INSTBOOT v4.
- Nenhuma imagem resultante foi ainda **bootada** num Apple II real ou num emulador de Apple II. A conferência é estrutural, pelo AppleCommander.

## Imagem do IC Tester (`IC_Tester_ProDOS_v12.po`)

Com a sua imagem de teste, o programa gravou o bootblock, mas **não há espaço** para o PRODOS: a imagem tem 30 blocos livres e o PRODOS 2.4.3 precisa de 35. Como ela já tem o `ICTESTER.SYSTEM`, bastaria o PRODOS (opção 3). Para isso, é preciso liberar pelo menos 5 blocos.

## Histórico
- **v1** (27/11/2026) — imagem de disco como parâmetro; vários formatos; bootblock + PRODOS 2.4.3 + BASIC.SYSTEM + Bitsy Bye embutidos.
- **v2** (29/11/2026) — criação de imagens novas (`/C` vazia, `/CB` bootável), de 140K, 800K e 32 MB, em todos os formatos; opções `/T:` e `/V:`; cancela em vez de travar quando a entrada acaba.
- **v4** (29/11/2026) — equalização das versões: PRODBOOT e INSTBOOT passam a usar o mesmo número (não houve v3 do PRODBOOT). O funcionamento é o mesmo da v2; mudam o número de versão mostrado na tela e os nomes dos arquivos (`prodboot_v4.c`, `embed_v4.h`, `gera_embed_v4.py`, `bin_v4/`...).
