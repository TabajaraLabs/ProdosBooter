# ProdosBooter — lembretes para a próxima versão (v2 deste documento)

Atualizado em 29/11/2026.

## Decisões tomadas

- **Só o Apple II.** O utilitário para DOS/Windows (PRODBOOT do PC) foi **abandonado**. Ele fica como está, na v4, na pasta `PC/` e no GitHub, sem novas versões.
- **Nome unificado:** o programa do Apple passa a se chamar **PRODBOOT** (`PRODBOOT.SYSTEM`, hoje `INSTBOOT.SYSTEM`).
- **Numeração recomeça:** a próxima versão é o **PRODBOOT v1**. O histórico anterior (INSTBOOT v1–v4) continua em `arquivo/`.

Ponto de partida: **INSTBOOT.SYSTEM v4**, publicado no GitHub (TabajaraLabs/ProdosBooter, commit `f7d5267`).

---

## 1. Programa guiado por menu, com parâmetros

- Rodando sem parâmetros, o programa abre o **menu** com todas as funções (como hoje).
- **Mantém a passagem de parâmetros** para uso direto.
- **Ajuda:** `PRODBOOT ?`.

Funções do menu:
1. Instalar bootblock;
2. Incluir arquivos de sistema: PRODOS + BASIC.SYSTEM, ou + Bitsy Bye, ou só PRODOS (a v4 do Apple não tem as opções Bitsy Bye e "só PRODOS" na cópia; o PC tinha);
3. Capturar bootblock;
4. Criar imagem vazia;
5. Criar imagem bootável;
6. Informações do volume ou da imagem.

### Como fazer `PRODBOOT ?` no Apple II (a decidir)
O ProDOS 8 não tem um mecanismo padrão de argumentos para programas `.SYSTEM`: o `-PRODBOOT.SYSTEM` do BASIC.SYSTEM não passa nada.

- **Parâmetro de partida:** o programa começa com `JMP` em $2000 e os bytes `$EE $EE` em $2003/$2004; o lançador grava um caminho no buffer em $2006. Alguns seletores usam isso, mas não todos.
- **Comando externo do BASIC.SYSTEM:** um módulo carregado com `BRUN` se pendura no gancho de comandos externos (EXTRNCMD, $BE06). Assim, `PRODBOOT ?` vira um comando digitado direto no prompt do BASIC. Exige memória reservada abaixo do BASIC.SYSTEM (`GETBUFR`).
- **Combinação (sugerida):** o `.SYSTEM` com o menu completo, mais um pequeno comando externo `PRODBOOT` que mostra a ajuda, executa as funções por parâmetro e chama o `.SYSTEM` quando for usado sem parâmetros.

## 2. Navegador de arquivos e trabalho sobre arquivos de imagem

- **Navegador** para escolher um **arquivo** a modificar: volumes → pastas → arquivos, com setas e ENTER, mostrando tipo e tamanho.
- Com ele, o programa passa a trabalhar também sobre **arquivos de imagem** (`.PO`, `.DSK`, `.2MG`) guardados num volume ProDOS, e não só sobre drives. Exemplos:
  - instalar o bootblock dentro de uma imagem guardada na partição de 32 MB;
  - incluir o PRODOS e o BASIC.SYSTEM numa imagem;
  - mostrar as informações de uma imagem.
- **Memória:** o programa já ocupa 8 KB ($2000–$3FFF), com o PRODOS em $4000 e o BASIC.SYSTEM em $9000. O navegador e o acesso a imagens provavelmente exigem reorganizar a memória ou carregar partes sob demanda (overlays).

---

## Estimativa de esforço

Estimativa **relativa**, comparando com a rodada que criou a v4 (criação de imagens nas duas versões, testes, documentação e GitHub), que foi média-grande. A porcentagem real do uso semanal só aparece nas configurações de uso do claude.ai.

| Parte | Tamanho, comparado à rodada da v4 |
|---|---|
| Renomear para PRODBOOT v1 + menu reorganizado + "informações" | pequena–média (≈ 0,3–0,5×) |
| `PRODBOOT ?` (comando externo do BASIC.SYSTEM + parâmetros) | média (≈ 0,5–0,8×) |
| Navegador + trabalho sobre arquivos de imagem | grande (≈ 1–1,5×) |
| **Total** | **≈ 2 a 3 rodadas** |

Sugestão de etapas, cada uma testada e publicada:
1. Renomear para PRODBOOT v1, menu com as 6 funções e as opções Bitsy Bye e "só PRODOS" também na cópia;
2. `PRODBOOT ?` e parâmetros;
3. Navegador e imagens.
