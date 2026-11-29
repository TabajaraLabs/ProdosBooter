# ProdosBooter — lembretes para a próxima versão (v3 deste documento)

Atualizado em 29/11/2026, depois de pronto o **PRODBOOT.SYSTEM v1**.

## Decisões em vigor

- **Só o Apple II.** O PRODBOOT para DOS/Windows ficou congelado na v4, na pasta `PC/`, sem novas versões.
- **Nome:** `PRODBOOT.SYSTEM`. A numeração recomeçou em **v1**. O INSTBOOT v1–v4 está em `arquivo/`.
- **Sem `PRODBOOT ?`** e sem passagem de parâmetros: o programa é só por menu. A ideia do comando externo do BASIC.SYSTEM foi descartada ("vai dar trabalho à toa").
- **Navegador próprio.** Ele não foi extraído do Bitsy Bye: o código-fonte do Bitsy Bye não é público, e ele é um lançador de $300 bytes, muito otimizado e preso ao ProDOS 2.4.

## O que a v1 já entregou (do plano anterior)

- Menu com as 6 funções, incluindo **Informações**.
- Opção 2 com **BASIC.SYSTEM**, **Bitsy Bye** ou **só PRODOS**.
- **Navegador** de volumes e pastas.
- Trabalho sobre **arquivos de imagem** (`.PO`, `.DO`, `.DSK`, `.2MG`, `.2IMG`, `.HDV`), além de volumes inteiros.
- Imagens novas criadas em **qualquer pasta**.
- **Memória:** os arquivos de sistema são lidos na hora de gravar, num buffer único em $7000, e não precisou de overlays.

## Pendente

1. **Testar num Apple II real**, ou num emulador com ProDOS de verdade (AppleWin, MAME). Conferir principalmente:
   - o navegador com as setas do IIe e do II+;
   - a gravação dentro de uma imagem guardada na partição de 32 MB (CFFA/BOOTI);
   - a opção 1 no próprio volume do programa;
   - a velocidade de criação da imagem de 800K.
2. Corrigir o que aparecer nesses testes (PRODBOOT v2).

## Ideias, não decididas

- Mostrar tipo e tamanho dos arquivos no navegador.
- Opção para gravar os arquivos de sistema também numa subpasta da imagem. Hoje é só na raiz, que é onde o bootblock procura o `PRODOS`.
