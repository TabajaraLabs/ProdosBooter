# ProdosBooter — lembretes para a próxima versão

Registrado em 29/11/2026, depois da publicação da v4 (commit `f7d5267`).

Ferramentas atuais:
- **INSTBOOT.SYSTEM v4** — Apple II;
- **PRODBOOT v4** — PC (DOS e Windows).

---

## 1. Nomes e numeração

- **Unificar os nomes:** as duas ferramentas passam a se chamar **PRODBOOT**. No Apple II, o programa vira `PRODBOOT.SYSTEM` no lugar de `INSTBOOT.SYSTEM`.
- **Número da versão — ponto a confirmar com o autor.** O pedido diz "passar a ser versão V1" e também "fazer uma v5". As duas leituras possíveis:
  - **(a)** com o nome novo, a numeração recomeça: **PRODBOOT v1**;
  - **(b)** a numeração continua: a próxima é a **v5**.

## 2. Programa guiado por menu (as duas plataformas)

Hoje o PRODBOOT do PC funciona por opções na linha de comando, e o INSTBOOT do Apple tem menu. A próxima versão deve:

- ser **totalmente guiada por menu**: ao rodar sem parâmetros, abre um menu com todas as funções;
- **manter as opções por linha de comando** para uso direto e em `.BAT`;
- ter **ajuda** por parâmetro:
  - no PC: `PRODBOOT /?` ou `PRODBOOT /HELP`;
  - no Apple II: `PRODBOOT ?`.

Funções do menu, iguais nas duas plataformas sempre que possível:
1. Instalar bootblock;
2. Incluir arquivos de sistema (PRODOS + BASIC.SYSTEM, ou + Bitsy Bye, ou só PRODOS);
3. Capturar bootblock (Apple);
4. Criar imagem vazia;
5. Criar imagem bootável;
6. Informações da imagem ou do volume (o `/I` de hoje).

### Observação técnica — parâmetros no Apple II
O ProDOS 8 não tem um mecanismo padrão de argumentos de linha de comando para programas `.SYSTEM`. Caminhos possíveis, a decidir:

- **Parâmetro de partida dos programas .SYSTEM:** o programa começa com `JMP` em $2000 e os bytes `$EE $EE` em $2003/$2004; o lançador grava um caminho no buffer em $2006. Alguns seletores usam isso para passar um arquivo de partida. Dá para interpretar o conteúdo como parâmetro, mas nem todo lançador suporta, e o `-PRODBOOT.SYSTEM` do BASIC.SYSTEM não passa nada.
- **Comando externo do BASIC.SYSTEM:** um módulo carregado com `BRUN` se pendura no gancho de comandos externos (EXTRNCMD, $BE06). Assim, `PRODBOOT ?` vira um comando digitado direto no prompt do BASIC, que é exatamente o uso pedido. É o caminho mais natural para `PRODBOOT ?`, mas exige memória reservada abaixo do BASIC.SYSTEM (`GETBUFR`).
- **Combinação:** o `.SYSTEM` com menu completo, mais um pequeno comando externo `PRODBOOT` que mostra a ajuda e chama o `.SYSTEM`.

## 3. Navegador de arquivos (browser)

- **Apple II:** um navegador para escolher um **arquivo** a modificar. Isso passa a permitir que o programa do Apple trabalhe também sobre **arquivos de imagem** (`.PO`, `.DSK`, `.2MG`) guardados num volume ProDOS, e não só sobre volumes e drives. Exemplos: instalar o bootblock ou incluir o PRODOS dentro de uma imagem guardada na partição de 32 MB.
  - Navegação por volumes → pastas → arquivos, com setas e ENTER, mostrando tipo e tamanho.
  - Atenção à memória: o programa já ocupa 8 KB. O navegador e o acesso a imagens provavelmente exigem reorganizar a memória ou carregar partes sob demanda (overlay).
- **PC:** navegador em modo texto, se for viável, para escolher a imagem sem digitar o nome.
  - É viável: o Open Watcom tem `conio` e acesso direto à tela no DOS, e a API de console no Windows.
  - O DOS só vê nomes 8.3; o Windows mostra nomes longos.

## 4. PC: abrir a imagem no CiderPress depois de criar

Pergunta do autor: *há como ter uma opção para chamar o "AppleCider" após criar a imagem?*

**Resposta: sim, na versão Windows (PRODBOTW). Na versão DOS, não.**

- Supondo que "AppleCider" seja o **CiderPress**: o original é um programa de Windows; o **CiderPress II** é a versão nova, com interface gráfica e uma ferramenta de linha de comando (`cp2`), que roda onde roda o .NET 8.
- **Windows:** depois de criar (ou alterar) a imagem, o programa pode perguntar *"Abrir no CiderPress?"* e:
  - **abrir pela associação do Windows** (`ShellExecute`, verbo "open"): funciona se as extensões `.po`, `.dsk`, `.2mg` etc. estiverem associadas ao CiderPress, o que o CiderPress original permite configurar; ou
  - **chamar o executável diretamente**, com o caminho definido numa opção (`/CP:caminho`), numa variável de ambiente ou num arquivo `PRODBOOT.CFG`, passando a imagem como argumento.
    - A confirmar: se a versão do CiderPress instalada aceita o nome da imagem como argumento. Se não aceitar, fica o caminho da associação.
- **DOS 16 bits:** um programa DOS não consegue abrir programas gráficos do Windows (no DOS puro não há Windows; no DOSBox também não). Nessa versão, a opção não aparece.
- **Extra possível:** com a ferramenta `cp2` do CiderPress II, o PRODBOOT poderia listar o conteúdo da imagem criada como conferência, sem abrir janela.

---

## 5. Estimativa de esforço (e de uso do plano)

O Claude não tem acesso ao medidor de uso semanal nem ao limite do plano. A porcentagem real só aparece nas configurações de uso do claude.ai. A estimativa abaixo é **relativa**: compara o tamanho de cada parte com trabalhos já feitos neste projeto.

Referência: a rodada de hoje foi **média-grande**. Incluiu a criação de imagens nas duas versões, os testes, a documentação e a publicação.

| Parte | Tamanho, comparado à rodada de hoje | Por quê |
|---|---|---|
| Nomes/numeração + `/?` e `/HELP` no PC | pequena (≈ 0,2×) | Renomear, texto de ajuda |
| Menu completo no PC (mantendo a linha de comando) | média (≈ 0,5×) | Reorganizar o `main` e as perguntas; refazer os testes |
| Abrir no CiderPress (Windows) | pequena (≈ 0,2×) | `ShellExecute` ou caminho configurável. **Não dá para testar aqui**: não há Windows/Wine no ambiente do Claude, só no seu PC |
| Navegador de arquivos no PC | média (≈ 0,5–0,8×) | Tela em modo texto, DOS e Windows diferentes |
| `PRODBOOT ?` no Apple (comando externo do BASIC.SYSTEM) | média (≈ 0,5–0,8×) | Gancho EXTRNCMD, memória reservada, simulador novo |
| Apple trabalhando sobre **arquivos de imagem** + navegador | **grande (≈ 1–1,5×)** | Navegador de volumes/pastas em 6502, mais o acesso a imagens dentro de arquivo; o programa já usa 8 KB, então provavelmente precisa de overlays |
| **Total** | **≈ 3 a 4 rodadas como a de hoje** | |

Dicas para gastar menos:
- **Fazer em etapas**, uma por conversa ou dia: (1) nomes, ajuda, menu e CiderPress no PC; (2) navegador no PC; (3) `PRODBOOT ?` e menu no Apple; (4) navegador e imagens no Apple. Cada etapa sai testada e publicada.
- O que mais consome é ler arquivos grandes e saídas longas de teste. Os testes já rodam em segundo plano e eu leio só o resumo; dá para manter assim.
- Decidir antes os pontos em aberto (numeração v1 ou v5; caminho do `PRODBOOT ?` no Apple; CiderPress original ou II), para evitar refazer trabalho.

---

## Pendências que continuam valendo
- Rodar o `PRODBOTW.EXE` (Windows) de verdade; até agora só foi compilado.
- Dar boot num Apple II real (ou emulador) com imagens criadas pelas opções novas (vazia + PRODBOOT, bootável com BASIC.SYSTEM e com Bitsy Bye).
- Imagem do IC Tester: faltam 5 blocos para caber o PRODOS 2.4.3.
- Formato `.WOZ` (leitura e escrita), deixado para depois.
