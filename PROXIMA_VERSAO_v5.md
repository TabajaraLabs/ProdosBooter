# ProdosBooter — lembretes para a próxima versão (v5 deste documento)

Atualizado em 29/11/2026, depois de pronto o **PRODBOOT.SYSTEM v3** (três idiomas), testado no Apple IIe real.

## Decisões em vigor

- **Só o Apple II.** O PRODBOOT para DOS/Windows ficou congelado na v4, na pasta `PC/`.
- **Nome:** `PRODBOOT.SYSTEM`, numeração própria (v1, v2…). O INSTBOOT v1–v4 está em `arquivo/`.
- **Só menu.** Não há `PRODBOOT ?` nem parâmetros.
- **Navegador próprio.** Não vem do Bitsy Bye.
- **Sem exigir memória de expansão:** o programa roda em qualquer Apple II com 64K. Uma ideia de exigir RamWorks ou Saturn foi pedida e depois cancelada.
- **Sem imagem de 32 MB:** um arquivo ProDOS tem no máximo 16 MB.

## Decidido em 29/11/2026 (noite)
- **Abandonado:** embutir PRODOS e BASIC.SYSTEM comprimidos no programa. Os arquivos de sistema continuam vindo da pasta do programa ou da raiz do volume dele.
- **Feito na v3:** português, inglês e espanhol dentro do programa, com a escolha na última linha do menu.

## Ideias, não decididas

- **Criação esparsa** (só aumentar o tamanho do arquivo, sem gravar os zeros). A imagem de 140K sairia em menos de 1 s em vez de cerca de 10 s.
  - Contra: o espaço não fica reservado.
  - Contra: alguns programas de cópia antigos tratam mal arquivos esparsos.
- Imagem `.PO`/`.HDV` de até 16 MB, que só faz sentido com a criação esparsa (com zeros, levaria uns 16 minutos).
- Mostrar tipo e tamanho dos arquivos no navegador.
- Lembrar o idioma escolhido entre uma execução e outra (hoje sempre começa em português).
- Voltar ao BASIC.SYSTEM ao sair de programas (QUIT). Hoje o ProDOS 2.4 vai para o Bitsy Bye. Exigiria trocar o código de saída do ProDOS.
