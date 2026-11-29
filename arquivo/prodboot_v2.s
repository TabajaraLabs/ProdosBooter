; =====================================================================
;  PRODBOOT.SYSTEM  v1   (sucessor do INSTBOOT.SYSTEM v4)
;  Utilitario ProDOS 8 para Apple II: bootblock, arquivos de sistema e
;  imagens de disco.  Tabajara Labs.
;
;  Menu principal:
;    1) INSTALAR BOOTBLOCK          - grava o bloco 0 (2 setores de boot)
;    2) INCLUIR ARQUIVOS DE SISTEMA - PRODOS + BASIC.SYSTEM, ou
;                                     PRODOS + BITSY BYE (QUIT.SYSTEM),
;                                     ou so o PRODOS
;    3) CAPTURAR BOOTBLOCK          - salva o bloco 0 do alvo no arquivo
;                                     BOOTBLOCK, na pasta do programa
;    4) CRIAR IMAGEM VAZIA          - .PO/.DSK/.2MG, 140K ou 800K
;    5) CRIAR IMAGEM BOOTAVEL       - idem, com bootblock + arquivos
;    6) INFORMACOES                 - formato, blocos livres, bootblock,
;                                     arquivos de sistema
;    ESC) volta ao ProDOS
;
;  O alvo das opcoes 1, 2, 3 e 6 e escolhido num navegador: um VOLUME
;  inteiro (drive/particao) ou um ARQUIVO DE IMAGEM (.PO .DO .DSK .2MG
;  .2IMG .HDV) guardado em qualquer pasta. Nas opcoes 4 e 5 o navegador
;  escolhe a PASTA onde a imagem sera criada.
;
;  O programa le e grava o alvo bloco a bloco (READ_BLOCK/WRITE_BLOCK no
;  volume; SET_MARK/READ/WRITE no arquivo de imagem) e tem rotinas
;  proprias de sistema de arquivos ProDOS (bitmap, diretorio raiz,
;  arquivos seedling/sapling/tree), as mesmas para volume e imagem.
;
;  Bootblock em uso: arquivo BOOTBLOCK na pasta do programa, ou a copia
;  embutida (bootblock.bin, ProDOS 8). PRODOS, BASIC.SYSTEM e QUIT.SYSTEM
;  sao procurados na pasta do programa e na raiz do volume dele e lidos
;  do disco na hora de instalar.
;
;  Montagem (cc65):
;    ca65 prodboot_v1.s -o prodboot_v1.o -l prodboot_v1.lst
;    ld65 -C prodboot.cfg prodboot_v1.o -o PRODBOOT.SYSTEM -m prodboot_v1.map
;  Tipo de arquivo ProDOS: SYS ($FF), aux $2000.
;
;  Mapa de memoria:
;    $0800-$0BFF  buffer de E/S 1 (arquivo de imagem alvo)
;    $0C00-$0DFF  bootblock em uso
;    $0E00-$0FFF  bloco de trabalho (bloco 0 do alvo, versao do PRODOS)
;    $1000-$10FF  buffer do ON_LINE
;    $1100-$11FF  pastas do programa e pathname
;    $1200-$13FF  bloco do bitmap (cache)
;    $1400-$15FF  bloco de diretorio
;    $1600-$17FF  bloco indice
;    $1800-$19FF  bloco de dados
;    $1A00-$1BFF  bloco mestre / cabecalho / zeros
;    $1C00-$1FFF  buffer de E/S 2 (arquivos de origem, leitura de pastas)
;    $2000-$5FFF  este programa (ate 16 KB)
;    $6000-$6EFF  lista do navegador (ate 190 itens)
;    $7000-$BEFF  arquivo de origem (PRODOS/BASIC.SYSTEM/QUIT.SYSTEM)
; =====================================================================

        .setcpu "6502"

; desvio longo se carry=1 / carry=0
.macro JCS dest
        bcc :+
        jmp dest
:
.endmacro
.macro JCC dest
        bcs :+
        jmp dest
:
.endmacro

; ---- ProDOS ----------------------------------------------------------
MLI      = $BF00
DEVNUM   = $BF30
PDATE    = $BF90          ; data/hora atuais (4 bytes)

; ---- Monitor ---------------------------------------------------------
COUT     = $FDED
RDKEY    = $FD0C
HOME     = $FC58
CROUT    = $FD8E
PRBYTE   = $FDDA
BELL     = $FF3A
SETVID   = $FE93
SETKBD   = $FE89
INIT     = $FB2F
SETNORM  = $FE84
GETLN1   = $FD6F
VTAB     = $FC22
CLREOL   = $FC9C
CLREOP   = $FC42
CV       = $25
KBD      = $C000
KBDSTRB  = $C010
SSCDATA  = $C098          ; Super Serial no slot 1 (modo de teste)
SSCSTAT  = $C099
KSWL     = $38
CH       = $24
BASL     = $28
CPTR     = $19            ; cache: ponteiros
BPTR2    = $1B
CACHE    = $6000          ; cache de 1 trilha (8 blocos) do arquivo de imagem
ZPAGES   = $40            ; zeros: 16 KB por WRITE
MAXSYS   = 20
SDCOL    = 20             ; navegador: coluna do slot/drive (nome ate 15 + "> ")             ; .SYSTEM listados na escolha do boot          ; le linha sem prompt: X = tamanho, texto em $200
INBUF    = $0200

; ---- pagina zero ------------------------------------------------------
PTR      = $06
PTR2     = $08
NUM      = $EB
TMP      = $ED
SPTR     = $EE
EPTR     = $FA            ; item do navegador
BPTR     = $FC            ; byte do bitmap

; ---- buffers ---------------------------------------------------------
IOBUF    = $0800
SRCBLK   = $0C00
TBLK     = $0E00
ONLBUF   = $1000
SRCDIR   = $1100
ROOTDIR  = $1150
DSTDIR   = $1168
PATH     = $1180
BMBUF    = $1200
DIRBUF   = $1400
IDXBUF   = $1600
BLKB     = $1800
BLKA     = $1A00
IOBUF2   = $1C00
ENTS     = $6000
FBUF     = $7000
FBUFP    = $70            ; pagina do buffer de arquivo
FMAXP    = $4F            ; tamanho maximo em paginas (20.224 bytes)
ENTSZ    = 20             ; bytes por item do navegador
MAXENT   = 190

CR       = $0D
KESC     = $9B
KRET     = $8D
KLEFT    = $88
KRIGHT   = $95
KUP      = $8B
KDOWN    = $8A

IX_PRODOS = 0
IX_BASIC  = 1
IX_BOOT   = 2
IX_QUIT   = 3

ERR_BIG  = $F0
ERR_BOOT = $F1
ERR_FMT  = $F2
ERR_NIB  = $F3
ERR_ESP  = $F4
ERR_NB0  = $F5

        .segment "CODE"

; =====================================================================
START:  cld
        ldx #$FF
        txs
        jsr SETNORM
        jsr INIT
        jsr SETVID
        jsr SETKBD
        sta $C00C
        sta $C00E
        sta $C000
        jsr TMINIT              ; modo de teste (loader serial v2 residente)
        jsr HOME

        lda DEVNUM
        and #$F0
        sta BOOTUNIT

        jsr PRINTI
        .byte "PRODBOOT V2 - BOOTBLOCK, ARQUIVOS DE",CR
        .byte "SISTEMA E IMAGENS DE DISCO PRODOS",CR
        .byte "----------------------------------------",0

        jsr GETDIRS
        jsr PRINTI
        .byte "PASTA DO PROGRAMA: ",0
        lda #<SRCDIR
        sta PTR
        lda #>SRCDIR
        sta PTR+1
        jsr PRLSTR
        jsr CROUT

        ; ---- bootblock: arquivo BOOTBLOCK ou o embutido ----------------
        jsr INTBOOT
        ldx #IX_BOOT
        jsr LOADFILE
        lda F_HAVE+IX_BOOT
        beq @bint
        lda F_LENH+IX_BOOT
        cmp #2
        bne @bbad
        lda F_LENL+IX_BOOT
        bne @bbad
        lda #>SRCBLK
        jsr VALIDBB
        bcc @bbad
        lda #1
        sta BBSRC
        bne @bok
@bbad:  jsr PRINTI
        .byte "  ARQUIVO BOOTBLOCK INVALIDO, IGNORADO.",CR,0
        lda #0
        sta F_HAVE+IX_BOOT
        jsr INTBOOT
@bint:  lda #0
        sta BBSRC
@bok:   jsr PRBBSRC

        ; ---- arquivos de sistema (so localiza; le na hora de usar) ------
        ldx #IX_PRODOS
        jsr LOADFILE
        ldx #IX_BASIC
        jsr LOADFILE
        ldx #IX_QUIT
        jsr LOADFILE
        jsr PRINTI
        .byte CR,"TECLE ALGO.",0
        jsr GETKEY

; =====================================================================
;  Menu principal
; =====================================================================
MAIN:   jsr TCLOSE
        jsr HOME
        jsr PRINTI
        .byte "PRODBOOT V2        (C)2026 TABAJARA LABS"
        .byte "========================================",CR
        .byte "  1) INSTALAR BOOTBLOCK",CR
        .byte "  2) INCLUIR ARQUIVOS DE SISTEMA",CR
        .byte "    (PRODOS + BASIC.SYSTEM OU BITSY BYE)"
        .byte "  3) CAPTURAR BOOTBLOCK",CR
        .byte "  4) CRIAR IMAGEM DE DISCO VAZIA",CR
        .byte "  5) CRIAR IMAGEM DE DISCO INICIALIZAVEL"
        .byte "  6) INFORMACOES DO VOLUME OU IMAGEM",CR,CR
        .byte "  ESC) VOLTA AO PRODOS",CR,CR,0
        jsr PRBBSRC
        jsr PRINTI
        .byte CR,"OPCAO: ",0
@mk:    jsr GETKEY
        cmp #KESC
        bne @m1
        jmp QUITPGM
@m1:    cmp #'1'|$80
        bcc @mbad
        cmp #('6'|$80)+1
        bcs @mbad
        jsr COUT
        and #$07
        sta MODE
        cmp #4
        beq @mc
        cmp #5
        beq @mc
        ; 1, 2, 3, 6: escolhe o alvo (volume ou imagem)
        lda #0
        jsr BROWSE
        bcc @m2
        jmp MAIN
@m2:    jsr HOME
        jsr TOPEN
        bcc @m3
        jsr PRERR
        jmp NEXT
@m3:    lda MODE
        cmp #1
        bne @m4
        jmp OPBOOT
@m4:    cmp #2
        bne @m5
        jmp OPSYS
@m5:    cmp #3
        bne @m6
        jmp OPCAPT
@m6:    jmp OPINFO
@mc:    ; 4, 5: escolhe a pasta
        lda #1
        jsr BROWSE
        bcc @mc1
        jmp MAIN
@mc1:   jsr HOME
        jmp CREATE
@mbad:  jsr BELL
        jmp @mk

; volta ao menu depois de uma operacao
NEXT:   jsr TCLOSE
        bcc @n0
        jsr PRERR
@n0:    lda #'F'
        jsr TMARK
        jsr PRINTI
        .byte CR,"TECLE ALGO PARA VOLTAR AO MENU.",0
        jsr GETKEY
        jmp MAIN
; =====================================================================
;  NAVEGADOR
;  BROWSE: A = 0 escolhe ALVO (volume inteiro ou arquivo de imagem)
;          A = 1 escolhe PASTA (onde criar a imagem)
;  Saida: C=0 escolhido; C=1 cancelado (ESC na lista de volumes).
;    alvo volume : TKIND=0, TUNIT, TPATH="/VOL"
;    alvo imagem : TKIND=1, TPATH="/VOL/.../ARQ.PO"
;    pasta       : TPATH="/VOL/..." (sem barra no fim)
;  Teclas: setas (ou I/J/K/M) movem, RETURN escolhe/entra, ESC volta,
;  R rele a lista de volumes.
; =====================================================================
BROWSE: sta BMODE
        lda #1
        sta BCLR
        lda #0
        sta BLEVEL
        sta BPATH
@reload:
        jsr BLOAD
        lda #0
        sta CUR
        sta TOPI
@draw:  jsr BDRAW
@key:   jsr GETKEY
        cmp #KUP
        beq @up
        cmp #KLEFT
        beq @up
        cmp #'I'|$80
        beq @up
        cmp #KDOWN
        beq @dn
        cmp #KRIGHT
        beq @dn
        cmp #'M'|$80
        beq @dn
        cmp #'J'|$80
        beq @up
        cmp #'K'|$80
        beq @dn
        cmp #KRET
        beq @ret
        cmp #KESC
        beq @esc
        cmp #'R'|$80
        bne @key
        lda BLEVEL
        bne @key
        jmp @reload
@up:    lda CUR
        beq @key
        dec CUR
        lda CUR
        cmp TOPI
        bcs @draw
        sta TOPI
        jmp @draw
@dn:    ldx CUR
        inx
        cpx NENT
        bcs @key
        stx CUR
        txa
        sec
        sbc TOPI
        cmp #WLIN
        bcc @draw
        inc TOPI
        jmp @draw
@esc:   lda BLEVEL
        bne @esc1
        sec                     ; cancelado
        rts
@esc1:  dec BLEVEL
        bne @esc2
        jmp @reload             ; volta a lista de volumes
@esc2:  jsr BSTRIP              ; tira o ultimo componente
        jmp @reload
@ret:   lda NENT
        bne :+
        jmp @key
:
        lda CUR
        jsr EADDR
        ldy #0
        lda (EPTR),y            ; tipo do item
        beq @rvol
        cmp #1
        beq @rdir
        cmp #2
        beq @rimg
        ; 3 = <VOLUME INTEIRO> / <GRAVAR AQUI>
        jsr BCOPYPATH
        lda BMODE
        bne @rok
        lda #0
        sta TKIND
        lda BUNIT
        sta TUNIT
@rok:   clc
        rts
@rimg:  jsr BAPPEND             ; TPATH = BPATH + "/" + nome
        jsr BCOPYPATH
        jsr BSTRIP
        lda #1
        sta TKIND
        clc
        rts
@rvol:  ldy #17
        lda (EPTR),y
        sta BUNIT
        lda #0
        sta BPATH
@rdir:  jsr BAPPEND
        inc BLEVEL
        jmp @reload

WLIN    = 16                    ; linhas visiveis da lista

; EADDR: A = indice -> EPTR = ENTS + A*20
EADDR:  sta TMP
        lda #<ENTS
        sta EPTR
        lda #>ENTS
        sta EPTR+1
        ldx TMP
        beq @x
@l:     lda EPTR
        clc
        adc #ENTSZ
        sta EPTR
        bcc @n
        inc EPTR+1
@n:     dex
        bne @l
@x:     rts

; BAPPEND: BPATH = BPATH + "/" + nome do item em EPTR
BAPPEND:
        ldx BPATH
        inx
        lda #'/'
        sta BPATH,x
        ldy #1
        lda (EPTR),y            ; tamanho do nome
        sta TMP
        iny                     ; nome comeca no byte 2
@l:     inx
        lda (EPTR),y
        sta BPATH,x
        iny
        dec TMP
        bne @l
        stx BPATH
        rts

; BSTRIP: tira de BPATH o ultimo componente ("/VOL/DIR" -> "/VOL")
BSTRIP: ldx BPATH
@l:     lda BPATH,x
        cmp #'/'
        beq @f
        dex
        bne @l
@f:     dex
        bpl @g
        ldx #0
@g:     stx BPATH
        rts

; BCOPYPATH: TPATH = BPATH
BCOPYPATH:
        ldx BPATH
@l:     lda BPATH,x
        sta TPATH,x
        dex
        bpl @l
        rts

; BADD: acrescenta um item (A = tipo; nome em (PTR2), tamanho nos 4 bits
; baixos do byte 0 e caracteres a partir do byte 1; X = unidade)
BADD:   stx UTMP
        pha
        lda NENT
        cmp #MAXENT
        bcc @a
        pla
        rts
@a:     jsr EADDR               ; A = NENT
        pla
        ldy #0
        sta (EPTR),y            ; tipo
        lda (PTR2),y
        and #$0F
        sta NUM
        ldy #1
        sta (EPTR),y            ; tamanho
@n:     lda (PTR2),y            ; caractere y (1..) -> item y+1
        iny
        sta (EPTR),y
        dec NUM
        bne @n
        ldy #17
        lda UTMP
        sta (EPTR),y
        inc NENT
        rts

; ---------------------------------------------------------------------
;  BLOAD: monta a lista do nivel atual
; ---------------------------------------------------------------------
BLOAD:  lda #0
        sta NENT
        lda BLEVEL
        bne @dir
        ; ---- volumes on-line ----
        lda #0
        sta ONL_UNIT
        jsr MLI
        .byte $C5
        .word ONL_P
        ldx #0
@v:     lda ONLBUF,x
        beq @vx
        and #$0F
        beq @vn
        stx XSAVE
        txa
        clc
        adc #<ONLBUF
        sta PTR2
        lda #>ONLBUF
        adc #0
        sta PTR2+1
        lda ONLBUF,x
        and #$F0
        tax
        lda #0
        jsr BADD
        ldx XSAVE
@vn:    txa
        clc
        adc #16
        tax
        bne @v
@vx:    rts
        ; ---- pasta ----
@dir:   lda #<SPECV             ; primeira linha especial
        sta PTR2
        lda #>SPECV
        sta PTR2+1
        lda BMODE
        beq @d0
        lda #<SPECF
        sta PTR2
        lda #>SPECF
        sta PTR2+1
        bne @d1
@d0:    lda BLEVEL
        cmp #1
        bne @d2                 ; alvo: so na raiz do volume
@d1:    lda #3
        jsr BADD
@d2:    jsr BPATH2PATH
        jsr MLI                 ; OPEN da pasta (buffer 2)
        .byte $C8
        .word OPEN2_P
        bcc @d3
        rts
@d3:    lda OPEN2_REF
        sta BREF
        sta RW_REF
        lda #1
        sta DFIRST
@rb:    lda #<DIRBUF
        sta RW_BUF
        lda #>DIRBUF
        sta RW_BUF+1
        lda #0
        sta RW_REQ
        lda #2
        sta RW_REQ+1
        lda BREF
        sta RW_REF
        jsr MLI                 ; le um bloco do diretorio
        .byte $CA
        .word RW_P
        bcs @dend
        lda #0
        sta DI
        lda DFIRST
        beq @re
        inc DI                  ; 1o bloco: a entrada 0 e o cabecalho
@re:    ldx DI
        lda EOFL,x
        clc
        adc #<DIRBUF
        sta PTR2
        lda EOFH,x
        adc #>DIRBUF
        sta PTR2+1
        ldy #0
        lda (PTR2),y
        and #$F0
        beq @rn                 ; entrada vazia
        cmp #$D0
        bne @rf
        lda #1                  ; pasta
        bne @radd
@rf:    lda BMODE
        bne @rn                 ; escolhendo pasta: nao lista arquivos
        jsr ISIMG
        bcc @rn
        lda #2                  ; arquivo de imagem
@radd:  ldx #0
        jsr BADD
@rn:    inc DI
        lda DI
        cmp #13
        bne @re
        lda #0
        sta DFIRST
        beq @rb
@dend:  lda BREF
        sta CL_REF
        jsr MLI
        .byte $CC
        .word CL_P
        rts

; BPATH2PATH: PATH = BPATH
BPATH2PATH:
        ldx BPATH
@l:     lda BPATH,x
        sta PATH,x
        dex
        bpl @l
        rts

; ISIMG: o nome da entrada em (PTR2) termina com extensao de imagem?
; C=1 se sim
ISIMG:  ldy #0
        lda (PTR2),y
        and #$0F
        sta TMP                 ; tamanho do nome
        ldx #0                  ; percorre a tabela de extensoes
@ext:   lda IEXT,x
        beq @no
        sta NUM                 ; tamanho da extensao
        cmp TMP
        bcs @skip               ; extensao maior que o nome
        lda TMP
        sec
        sbc NUM
        tay                     ; posicao do ponto - 1
        stx XSAVE
@c:     iny
        inx
        lda (PTR2),y
        cmp IEXT,x
        bne @nx
        cpy TMP
        bne @c
        sec
        rts
@nx:    ldx XSAVE
@skip:  txa
        sec
        adc NUM
        tax
        jmp @ext
@no:    clc
        rts

; ---------------------------------------------------------------------
;  BDRAW: desenha a tela do navegador
; ---------------------------------------------------------------------
BDRAW:  lda BCLR               ; 1a vez: limpa a tela; depois so reescreve
        beq @nc                 ; por cima (sem piscar)
        jsr HOME
        lda #0
        sta BCLR
        beq @go
@nc:    lda #0
        sta CH
        sta CV
        jsr VTAB
@go:
        lda BMODE
        bne @t1
        jsr PRINTI
        .byte "ESCOLHA O VOLUME OU O ARQUIVO DE IMAGEM",0
        jsr CLRCR
        jmp @t2
@t1:    jsr PRINTI
        .byte "ESCOLHA A PASTA ONDE CRIAR A IMAGEM",0
        jsr CLRCR
@t2:    lda BLEVEL
        bne @t3
        jsr PRINTI
        .byte "VOLUMES ON-LINE",0
        jmp @t4
@t3:    lda #<BPATH
        sta PTR
        lda #>BPATH
        sta PTR+1
        jsr PRLSTR
@t4:    jsr CLRCR
        jsr PRINTI
        .byte "----------------------------------------",0
        lda NENT
        bne @l0
        jsr PRINTI
        .byte "  (NADA AQUI)",0
        jsr CLRCR
        jmp @foot
@l0:    lda TOPI
        sta LIDX
        lda #0
        sta LCNT
@l:     lda LIDX
        cmp NENT
        bcs @lf
        lda LIDX
        cmp CUR
        bne @l1
        jsr PRINTI
        .byte "> ",0
        jmp @l2
@l1:    jsr PRINTI
        .byte "  ",0
@l2:    lda LIDX
        jsr EADDR
        ldy #0
        lda (EPTR),y
        sta TMP2
        cmp #1
        bne @l3
        jsr PRSLASH             ; pasta: "NOME/"
@l3:    lda EPTR                ; nome
        clc
        adc #1
        sta PTR
        lda EPTR+1
        adc #0
        sta PTR+1
        jsr PRLSTR
        lda TMP2
        cmp #1
        bne @l4
        jsr PRSLASH
@l4:    lda TMP2
        bne @l5
        lda #SDCOL              ; volume: slot/drive numa coluna fixa
        sta CH
        ldy #17
        lda (EPTR),y
        jsr PRUNIT
@l5:    jsr CLRCR
        inc LIDX
        inc LCNT
        lda LCNT
        cmp #WLIN
        bne @l
@lf:    lda LIDX
        cmp NENT
        bcs @foot
        jsr PRINTI
        .byte "  ...",0
        jsr CLRCR
@foot:  jsr PRINTI
        .byte "----------------------------------------"
        .byte "SETAS: MOVE  RETURN: ESCOLHE  ESC: VOLTA",0
        jmp CLREOP              ; limpa o resto da tela

; CLRCR: limpa ate o fim da linha e pula para a proxima
CLRCR:  jsr CLREOL
        jmp CROUT

PRSLASH:
        lda #'/'|$80
        jmp COUT

SPECV:  .byte 15, "<TODO O VOLUME>"
SPECF:  .byte 13, "<GRAVAR AQUI>"
IEXT:   .byte 3, ".PO", 3, ".DO", 4, ".DSK", 4, ".2MG", 5, ".2IMG", 4, ".HDV", 0
; =====================================================================
;  ALVO: volume (TKIND=0) ou arquivo de imagem (TKIND=1)
; =====================================================================

; TOPEN: prepara o alvo escolhido no navegador. C=1 erro (A = codigo)
TOPEN:  jsr CINVAL
        lda #0
        sta TREF
        lda TKIND
        bne @img
        lda #0                  ; volume: tamanho vem do cabecalho
        sta TFMT
        sta TOFFL
        sta TOFFH
        lda #$FF
        sta TBLKS
        sta TBLKS+1
        jmp VOLCHK
@img:   ldx TPATH               ; abre o arquivo de imagem (buffer 1)
@cp:    lda TPATH,x
        sta PATH,x
        dex
        bpl @cp
        jsr MLI
        .byte $C8
        .word OPEN_P
        bcc @o1
        rts
@o1:    lda OPEN_REF
        sta TREF
        sta RW_REF
        sta MK_REF
        sta EOF_REF
        jsr MLI                 ; GET_EOF
        .byte $D1
        .word EOF_P
        bcc @o2
        rts
@o2:    lda #0                  ; le os 64 primeiros bytes
        sta MK_POS
        sta MK_POS+1
        sta MK_POS+2
        jsr SETMARK
        lda #<BLKA
        sta RW_BUF
        lda #>BLKA
        sta RW_BUF+1
        lda #64
        sta RW_REQ
        lda #0
        sta RW_REQ+1
        sta BLKA                ; (se o arquivo for menor que 64 bytes)
        jsr TRWCALL1
        lda BLKA                ; "2IMG"?
        cmp #'2'
        bne @raw
        lda BLKA+1
        cmp #'I'
        bne @raw
        lda BLKA+2
        cmp #'M'
        bne @raw
        lda BLKA+3
        cmp #'G'
        bne @raw
        lda BLKA+24             ; inicio dos dados
        sta TOFFL
        lda BLKA+25
        sta TOFFH
        lda BLKA+12             ; formato: 0 = ordem DOS, 1 = ordem ProDOS
        beq @2do
        cmp #1
        beq :+
        jmp @bad
:
        lda #0
        sta TFMT
        lda BLKA+20
        sta TBLKS
        lda BLKA+21
        sta TBLKS+1
        jmp VOLCHK
@2do:   lda #1
        sta TFMT
        lda #<280
        sta TBLKS
        lda #>280
        sta TBLKS+1
        jmp VOLCHK
@raw:   lda #0
        sta TOFFL
        sta TOFFH
        lda EOF+2               ; 232960 bytes = .NIB (nao suportado)
        cmp #$03
        bne @r1
        lda EOF+1
        cmp #$8E
        bne @r1
        lda EOF
        bne @r1
        lda #ERR_NIB
        sec
        rts
@r1:    lda EOF                 ; 143360 = 140K: ordem ProDOS ou DOS?
        bne @bad
        lda EOF+2
        cmp #$02
        bne @r2
        lda EOF+1
        cmp #$30
        bne @r2
        lda #<280
        sta TBLKS
        lda #>280
        sta TBLKS+1
        lda #0
        sta TFMT
        jsr VOLCHK
        bcs @r1b
        rts
@r1b:   jsr CINVAL
        lda #1
        sta TFMT
        jmp VOLCHK
@r2:    lda EOF+1               ; multiplo de 512: ordem ProDOS
        lsr
        bcs @bad
        sta TBLKS
        lda EOF+2
        lsr
        bcc @r3
        pha
        lda TBLKS
        ora #$80
        sta TBLKS
        pla
@r3:    sta TBLKS+1
        lda #0
        sta TFMT
        jmp VOLCHK
@bad:   lda #ERR_FMT
        sec
        rts

; TCLOSE: fecha o arquivo de imagem (se houver)
TCLOSE: lda TREF
        beq @x
        jsr CFLUSH              ; o que estiver no cache vai para o arquivo
        php
        pha
        lda TREF
        sta CL_REF
        jsr MLI
        .byte $CC
        .word CL_P
        lda #0
        sta TREF
        jsr CINVAL
        pla
        plp
        rts
@x:     clc
        rts

; ---------------------------------------------------------------------
;  TREAD / TWRITE: bloco BLK <-> buffer BUF.  C=1 erro.
; ---------------------------------------------------------------------
TREAD:  lda #$80
        ldx #$CA
        bne TIO
TWRITE: lda #$81
        ldx #$CB
TIO:    ldy TKIND
        bne @img
        sta @cmd
        lda TUNIT
        sta RB_UNIT
        lda BUF
        sta RB_BUF
        lda BUF+1
        sta RB_BUF+1
        lda BLK
        sta RB_BLK
        lda BLK+1
        sta RB_BLK+1
        jsr MLI
@cmd:   .byte $80
        .word RB_P
        rts
@img:   stx CWANT           ; $CA ler / $CB gravar
        lda BLK                 ; trilha = BLK / 8 (16 bits)
        sta CT
        lda BLK+1
        sta CT+1
        lsr CT+1
        ror CT
        lsr CT+1
        ror CT
        lsr CT+1
        ror CT
        lda CT
        cmp CTRK
        bne @ld
        lda CT+1
        cmp CTRK+1
        beq @hit
@ld:    jsr CFLUSH              ; outra trilha: grava a atual e le a nova
        bcc @ld1
        rts
@ld1:   lda CT
        sta CTRK
        lda CT+1
        sta CTRK+1
        jsr CSETUP
        bcc @ld2
        jsr CINVAL
        sec
        rts
@ld2:   lda #$CA
        sta TRWCMD
        jsr TRWCALL
        bcc @ld3
        pha
        jsr CINVAL
        pla
        sec
        rts
@ld3:   lda RW_TRANS            ; leu tudo?
        cmp RW_REQ
        bne @ld4
        lda RW_TRANS+1
        cmp RW_REQ+1
        beq @hit0
@ld4:   jsr CINVAL
        lda #$4C                ; arquivo menor que a imagem
        sec
        rts
@hit0:
@hit:   ; endereco das duas metades no cache
        lda #0
        sta HALF
@h:     lda BLK
        and #7
        ldx TFMT
        beq @hp
        asl                     ; ordem DOS: setor fisico na trilha
        ora HALF
        tay
        lda PO2DO,y
        clc
        adc #>CACHE
        bne @ha
@hp:    asl                     ; ordem ProDOS: bloco*2 + metade
        ora HALF
        clc
        adc #>CACHE
@ha:    sta CPTR+1
        lda #0
        sta CPTR
        lda BUF
        sta BPTR2
        lda BUF+1
        clc
        adc HALF
        sta BPTR2+1
        ldy #0
        lda CWANT
        cmp #$CB
        beq @wr
@rd:    lda (CPTR),y            ; cache -> buffer
        sta (BPTR2),y
        iny
        bne @rd
        beq @hn
@wr:    lda (BPTR2),y           ; buffer -> cache
        sta (CPTR),y
        iny
        bne @wr
        lda #1
        sta CDIRTY
@hn:    inc HALF
        lda HALF
        cmp #2
        bne @h
        clc
        rts

; CINVAL: cache vazio
CINVAL: lda #$FF
        sta CTRK
        sta CTRK+1
        lda #0
        sta CDIRTY
        rts

; CFLUSH: grava a trilha do cache, se mudou. C=1 erro.
CFLUSH: lda CDIRTY
        beq @ok
        lda TKIND
        beq @ok
        lda TREF
        beq @ok
        jsr CSETUP
        bcs @x
        lda #$CB
        sta TRWCMD
        jsr TRWCALL
        bcs @x
        lda #0
        sta CDIRTY
@ok:    clc
@x:     rts

; CSETUP: SET_MARK no inicio da trilha CTRK e RW_* = cache, tamanho da trilha
;   posicao = TOFF + CTRK*4096; tamanho = min(8, TBLKS - CTRK*8) blocos
CSETUP: lda TREF
        sta RW_REF
        sta MK_REF
        lda TOFFL
        sta MK_POS
        lda CTRK+1              ; *4096: alto = T >> 4, medio = (T & 15) << 4
        asl
        asl
        asl
        asl
        sta MK_POS+2
        lda CTRK
        lsr
        lsr
        lsr
        lsr
        ora MK_POS+2
        sta MK_POS+2
        lda CTRK
        asl
        asl
        asl
        asl
        clc
        adc TOFFH
        sta MK_POS+1
        bcc :+
        inc MK_POS+2
:
        jsr SETMARK
        bcs @x
        lda CTRK                ; blocos restantes a partir da trilha
        asl
        sta CN
        lda CTRK+1
        rol
        sta CN+1
        asl CN
        rol CN+1
        asl CN
        rol CN+1
        lda TBLKS
        sec
        sbc CN
        sta CN
        lda TBLKS+1
        sbc CN+1
        bne @n8                 ; >= 256: trilha cheia
        lda CN
        cmp #8
        bcc @nk
@n8:    lda #8
@nk:    asl                     ; blocos * 2 = paginas
        sta RW_REQ+1
        lda #0
        sta RW_REQ
        lda #<CACHE
        sta RW_BUF
        lda #>CACHE
        sta RW_BUF+1
        clc
@x:     rts

TRWCALL1:
        lda #$CA
        sta TRWCMD
TRWCALL:
        jsr MLI
TRWCMD: .byte $CA
        .word RW_P
        rts

SETMARK:
        jsr MLI
        .byte $CE
        .word MK_P
        rts

; =====================================================================
;  SISTEMA DE ARQUIVOS ProDOS (no alvo, bloco a bloco)
; =====================================================================

; SETB: BLK = A (bloco < 256 do byte baixo) e BUF = DIRBUF
SETBD:  sta BLK
        lda #0
        sta BLK+1
        lda #<DIRBUF
        sta BUF
        lda #>DIRBUF
        sta BUF+1
        rts

; VOLCHK: le o cabecalho do volume (bloco 2). C=1 se nao for ProDOS.
VOLCHK: lda #$FF
        sta BMIDX
        lda #0
        sta BMDIRTY
        sta ALLOC
        sta ALLOC+1
        lda #2
        jsr SETBD
        jsr TREAD
        bcc @v1
        rts
@v1:    lda DIRBUF
        ora DIRBUF+1
        bne @no
        lda DIRBUF+4
        and #$F0
        cmp #$F0
        bne @no
        lda DIRBUF+4
        and #$0F
        beq @no
        lda DIRBUF+$23
        cmp #$27
        bne @no
        lda DIRBUF+$24
        cmp #$0D
        bne @no
        lda DIRBUF+$27
        sta BMPTR
        lda DIRBUF+$28
        sta BMPTR+1
        lda DIRBUF+$29          ; total = min(cabecalho, tamanho da imagem)
        sta TOT
        lda DIRBUF+$2A
        sta TOT+1
        cmp TBLKS+1
        bcc @v2
        bne @v3
        lda TOT
        cmp TBLKS
        bcc @v2
@v3:    lda TBLKS
        sta TOT
        lda TBLKS+1
        sta TOT+1
@v2:    lda DIRBUF+4            ; nome do volume
        and #$0F
        sta TVOL
        tax
@vn:    lda DIRBUF+4,x
        sta TVOL,x
        dex
        bne @vn
        clc
        rts
@no:    lda #$52                ; nao e disco ProDOS
        sec
        rts

; ---------------------------------------------------------------------
;  Bitmap
; ---------------------------------------------------------------------
; BMLOAD: A = indice do bloco de bitmap (0..15)
BMLOAD: cmp BMIDX
        beq @ok
        pha
        jsr BMFLUSH
        pla
        bcs @x
        sta BMIDX
        clc
        adc BMPTR
        sta BLK
        lda BMPTR+1
        adc #0
        sta BLK+1
        lda #<BMBUF
        sta BUF
        lda #>BMBUF
        sta BUF+1
        jsr TREAD
        bcc @x
        ldx #$FF
        stx BMIDX
        rts
@ok:    clc
@x:     rts

BMFLUSH:
        lda BMDIRTY
        beq @ok
        lda BMIDX
        clc
        adc BMPTR
        sta BLK
        lda BMPTR+1
        adc #0
        sta BLK+1
        lda #<BMBUF
        sta BUF
        lda #>BMBUF
        sta BUF+1
        jsr TWRITE
        bcs @x
        lda #0
        sta BMDIRTY
@ok:    clc
@x:     rts

; BMPOS: bloco B -> BPTR = byte do bitmap, X = bit. C=1 erro.
BMPOS:  lda B+1
        lsr
        lsr
        lsr
        lsr
        jsr BMLOAD
        bcs @x
        lda B+1
        and #$0F
        sta TMPH
        lda B
        sta TMPL
        lsr TMPH
        ror TMPL
        lsr TMPH
        ror TMPL
        lsr TMPH
        ror TMPL
        lda TMPL
        clc
        adc #<BMBUF
        sta BPTR
        lda TMPH
        adc #>BMBUF
        sta BPTR+1
        lda B
        and #7
        tax
        ldy #0
        clc
@x:     rts

; BMFREE: marca o bloco B como livre
BMFREE: jsr BMPOS
        bcs @x
        lda (BPTR),y
        ora BITM,x
        sta (BPTR),y
        lda #1
        sta BMDIRTY
        clc
@x:     rts

; ALLOCB: procura um bloco livre a partir de ALLOC, marca como usado.
; Saida: NEWB. C=1 se o disco estiver cheio (A = $48).
ALLOCB: lda ALLOC
        sta B
        lda ALLOC+1
        sta B+1
@l:     lda B+1                 ; B >= TOT ?
        cmp TOT+1
        bcc @in
        bne @full
        lda B
        cmp TOT
        bcs @full
@in:    jsr BMPOS
        bcs @x
        lda (BPTR),y
        bne @bit
        lda B                   ; byte todo ocupado: pula 8 blocos
        ora #7
        sta B
@nx:    inc B
        bne @l
        inc B+1
        jmp @l
@bit:   and BITM,x
        beq @nx
        lda BITM,x              ; livre: marca como usado
        eor #$FF
        and (BPTR),y
        sta (BPTR),y
        lda #1
        sta BMDIRTY
        lda B
        sta NEWB
        clc
        adc #1
        sta ALLOC
        lda B+1
        sta NEWB+1
        adc #0
        sta ALLOC+1
        clc
@x:     rts
@full:  lda #$48
        sec
        rts

; COUNTFREE: FREE = blocos livres. C=1 erro.
COUNTFREE:
        lda #0
        sta FREE
        sta FREE+1
        sta B
        sta B+1
@l:     lda B+1
        cmp TOT+1
        bcc @in
        bne @ok
        lda B
        cmp TOT
        bcs @ok
@in:    jsr BMPOS
        bcs @x
        lda (BPTR),y
        sta TMP
        lda TOT                 ; faltam >= 8 blocos? conta o byte todo
        sec
        sbc B
        sta TMPL
        lda TOT+1
        sbc B+1
        bne @all
        lda TMPL
        cmp #8
        bcs @all
        ldx TMPL                ; ultimos bits: so os que existem
        lda TMP
        and LMASK,x
        sta TMP
@all:   lda TMP
        and #$0F
        tax
        lda POP4,x
        sta TMPL
        lda TMP
        lsr
        lsr
        lsr
        lsr
        tax
        lda POP4,x
        clc
        adc TMPL
        adc FREE
        sta FREE
        bcc @n
        inc FREE+1
@n:     lda B
        clc
        adc #8
        sta B
        bcc @l
        inc B+1
        bne @l
@ok:    clc
@x:     rts

; ---------------------------------------------------------------------
;  Diretorio raiz
; ---------------------------------------------------------------------
; DIRFIND: procura o nome (PTR2, com tamanho) no diretorio raiz.
;  C=1 achou: DEBLK = bloco, PTR = entrada (em DIRBUF, ja carregado).
;  C=0 nao achou (ou nome vazio = varredura completa). Em ambos os casos
;  (varredura completa) anota: FRBLK/FRDI = 1a entrada livre (FRFOUND),
;  NFREE = entradas livres, FSYS = 1o arquivo .SYSTEM (nome).
;  Erro de leitura: C=0 e DERR <> 0.
DIRFIND:
        lda #0
        sta FRFOUND
        sta NFREE
        sta FSYS
        sta DERR
        sta DB+1
        lda #2
        sta DB
        lda #1
        sta DFIRST
@blk:   lda DB
        sta BLK
        lda DB+1
        sta BLK+1
        lda #<DIRBUF
        sta BUF
        lda #>DIRBUF
        sta BUF+1
        jsr TREAD
        bcc @b1
        sta DERR
        clc
        rts
@b1:    lda #0
        sta DI
        lda DFIRST
        beq @e
        inc DI
@e:     ldx DI
        lda EOFL,x
        clc
        adc #<DIRBUF
        sta PTR
        lda EOFH,x
        adc #>DIRBUF
        sta PTR+1
        ldy #0
        lda (PTR),y
        and #$F0
        bne @act
        lda FRFOUND             ; entrada livre
        bne @fr
        lda #1
        sta FRFOUND
        lda DB
        sta FRBLK
        lda DB+1
        sta FRBLK+1
        lda DI
        sta FRDI
@fr:    inc NFREE
        jmp @nx
@act:   cmp #$D0                ; pasta ou cabecalho: so compara o nome
        bcs @cmp
        lda FSYS                ; 1o .SYSTEM do tipo SYS
        bne @cmp
        ldy #$10
        lda (PTR),y
        cmp #$FF
        bne @cmp
        jsr ISSYS
        bcc @cmp
        ldy #0
        lda (PTR),y
        and #$0F
        tay
@cs:    lda (PTR),y
        sta FSYS,y
        dey
        bne @cs
        lda (PTR),y
        and #$0F
        sta FSYS
@cmp:   ldy #0
        lda (PTR2),y
        beq @nx                 ; nome vazio: so varre
        jsr NAMECMP
        bcc @nx
        lda DB
        sta DEBLK
        lda DB+1
        sta DEBLK+1
        sec
        rts
@nx:    inc DI
        lda DI
        cmp #13
        beq :+
        jmp @e
:
        lda DIRBUF+2            ; proximo bloco do diretorio
        sta DB
        lda DIRBUF+3
        sta DB+1
        ora DB
        beq @end
        lda #0
        sta DFIRST
        jmp @blk
@end:   clc
        rts

; NAMECMP: nome da entrada (PTR) = nome (PTR2)? C=1 se igual
NAMECMP:
        ldy #0
        lda (PTR),y
        and #$0F
        sta TMP
        lda (PTR2),y
        and #$0F
        cmp TMP
        bne @no
        tay
@l:     lda (PTR),y
        cmp (PTR2),y
        bne @no
        dey
        bne @l
        sec
        rts
@no:    clc
        rts

; ISSYS: o nome da entrada (PTR) termina com ".SYSTEM"? C=1 se sim
ISSYS:  ldy #0
        lda (PTR),y
        and #$0F
        cmp #8
        bcc @no
        tay
        ldx #6
@l:     lda (PTR),y
        cmp SYSX,x
        bne @no
        dey
        dex
        bpl @l
        sec
        rts
@no:    clc
        rts
SYSX:   .byte ".SYSTEM"

; ---------------------------------------------------------------------
;  DELENTRY: apaga o arquivo da entrada (PTR) no bloco DEBLK (em DIRBUF):
;  libera os blocos no bitmap, zera a entrada e decrementa o contador.
; ---------------------------------------------------------------------
DELENTRY:
        ldy #0
        lda (PTR),y
        lsr
        lsr
        lsr
        lsr
        sta DST
        ldy #$11
        lda (PTR),y
        sta DKEY
        iny
        lda (PTR),y
        sta DKEY+1
        lda PTR                 ; guarda a posicao da entrada
        sta DPTR
        lda PTR+1
        sta DPTR+1
        lda DST
        cmp #1
        beq @seed
        cmp #2
        beq @sap
        cmp #3
        beq @tree
        lda #$4A                ; tipo de armazenamento desconhecido
        sec
        rts
@seed:  jmp @key
@sap:   lda DKEY
        sta BLK
        lda DKEY+1
        sta BLK+1
        lda #<IDXBUF
        sta BUF
        lda #>IDXBUF
        sta BUF+1
        jsr TREAD
        JCS @x
        jsr FREEIDX
        JCS @x
        jmp @key
@tree:  lda DKEY                ; bloco mestre em BLKA
        sta BLK
        lda DKEY+1
        sta BLK+1
        lda #<BLKA
        sta BUF
        lda #>BLKA
        sta BUF+1
        jsr TREAD
        bcc :+
        jmp @x
:
        lda #0
        sta MI
@tm:    ldx MI
        lda BLKA,x
        sta BLK
        lda BLKA+256,x
        sta BLK+1
        ora BLK
        beq @tn
        lda BLK                 ; libera o bloco indice e seus dados
        sta B
        lda BLK+1
        sta B+1
        jsr BMFREE
        bcs @x
        lda B
        sta BLK
        lda B+1
        sta BLK+1
        lda #<IDXBUF
        sta BUF
        lda #>IDXBUF
        sta BUF+1
        jsr TREAD
        bcs @x
        jsr FREEIDX
        bcs @x
@tn:    inc MI
        lda MI
        cmp #128
        bne @tm
@key:   lda DKEY                ; libera o bloco chave
        sta B
        lda DKEY+1
        sta B+1
        jsr BMFREE
        bcs @x
        ldy #0                  ; zera a entrada
        lda DPTR
        sta PTR
        lda DPTR+1
        sta PTR+1
        tya
        sta (PTR),y
        lda DEBLK
        sta BLK
        lda DEBLK+1
        sta BLK+1
        lda #<DIRBUF
        sta BUF
        lda #>DIRBUF
        sta BUF+1
        jsr TWRITE
        bcs @x
        jsr BMFLUSH
        bcs @x
        lda #0                  ; blocos liberados podem ser reusados
        sta ALLOC
        sta ALLOC+1
        lda #$FF                ; file_count - 1
        jmp FCOUNT
@x:     rts

; FREEIDX: libera os blocos apontados pelo indice em IDXBUF
FREEIDX:
        lda #0
        sta MJ
@l:     ldx MJ
        lda IDXBUF,x
        sta B
        lda IDXBUF+256,x
        sta B+1
        ora B
        beq @n
        jsr BMFREE
        bcs @x
@n:     inc MJ
        bne @l
        clc
@x:     rts

; FCOUNT: soma A (+1 ou -1) ao contador de arquivos do diretorio raiz
FCOUNT: sta TMP2
        lda #2
        jsr SETBD
        jsr TREAD
        bcs @x
        lda TMP2
        bmi @dec
        inc DIRBUF+$25
        bne @w
        inc DIRBUF+$26
        jmp @w
@dec:   lda DIRBUF+$25
        bne @d1
        dec DIRBUF+$26
@d1:    dec DIRBUF+$25
@w:     jsr TWRITE
@x:     rts

; ---------------------------------------------------------------------
;  WRITEFILE: grava o arquivo FIDX (na memoria, em FBUF, F_LEN bytes) na
;  entrada livre FRBLK/FRDI (de um DIRFIND anterior). C=1 erro.
; ---------------------------------------------------------------------
WRITEFILE:
        ldx FIDX
        lda F_LENL,x            ; ND = (tamanho + 511) / 512
        clc
        adc #$FF
        lda F_LENH,x
        adc #$01
        ror
        bne @w0
        lda #1
@w0:    sta ND
        cmp #2
        bcs @sap
        ; seedling
        jsr ALLOCB
        bcc :+
        jmp @x
:
        lda NEWB
        sta WKEY
        sta DBLK
        lda NEWB+1
        sta WKEY+1
        sta DBLK+1
        lda #0
        sta IBI
        jsr WRDATA
        bcc :+
        jmp @x
:
        lda #1
        sta WST
        sta WUSED
        jmp @dir
@sap:   jsr ALLOCB
        bcs @x
        lda NEWB
        sta WKEY
        lda NEWB+1
        sta WKEY+1
        ldy #0
        tya
@z:     sta IDXBUF,y
        sta IDXBUF+256,y
        iny
        bne @z
        sta IBI
@l:     jsr ALLOCB
        bcs @x
        ldy IBI
        lda NEWB
        sta IDXBUF,y
        sta DBLK
        lda NEWB+1
        sta IDXBUF+256,y
        sta DBLK+1
        jsr WRDATA
        bcs @x
        inc IBI
        lda IBI
        cmp ND
        bne @l
        lda WKEY
        sta BLK
        lda WKEY+1
        sta BLK+1
        lda #<IDXBUF
        sta BUF
        lda #>IDXBUF
        sta BUF+1
        jsr TWRITE
        bcs @x
        lda #2
        sta WST
        lda ND
        clc
        adc #1
        sta WUSED
@dir:   jsr MKENTRY
        bcs @x
        jsr BMFLUSH
        bcs @x
        lda #1
        jmp FCOUNT
@x:     rts

; MKENTRY: preenche e grava a entrada FRBLK/FRDI do arquivo FIDX
MKENTRY:
        lda FRBLK
        sta BLK
        lda FRBLK+1
        sta BLK+1
        lda #<DIRBUF
        sta BUF
        lda #>DIRBUF
        sta BUF+1
        jsr TREAD
        bcc :+
        jmp @x
:
        ldx FRDI
        lda EOFL,x
        clc
        adc #<DIRBUF
        sta PTR
        lda EOFH,x
        adc #>DIRBUF
        sta PTR+1
        ldy #$26
        lda #0
@c:     sta (PTR),y
        dey
        bpl @c
        jsr FNPTR2              ; nome
        ldy #0
        lda (PTR2),y
        sta TMP
        lda WST
        asl
        asl
        asl
        asl
        ora TMP
        sta (PTR),y
@n:     iny
        lda (PTR2),y
        sta (PTR),y
        cpy TMP
        bne @n
        ldx FIDX
        ldy #$10
        lda F_TYPE,x
        sta (PTR),y
        iny
        lda WKEY
        sta (PTR),y
        iny
        lda WKEY+1
        sta (PTR),y
        iny
        lda WUSED
        sta (PTR),y
        iny
        lda #0
        sta (PTR),y
        iny                     ; $15 EOF
        lda F_LENL,x
        sta (PTR),y
        iny
        lda F_LENH,x
        sta (PTR),y
        iny
        lda #0
        sta (PTR),y
        iny                     ; $18 criacao
        lda F_CDL,x
        sta (PTR),y
        iny
        lda F_CDH,x
        sta (PTR),y
        iny
        lda F_CTL,x
        sta (PTR),y
        iny
        lda F_CTH,x
        sta (PTR),y
        ldy #$1E
        lda F_ACC,x
        sta (PTR),y
        iny
        lda F_AUXL,x
        sta (PTR),y
        iny
        lda F_AUXH,x
        sta (PTR),y
        iny                     ; $21 modificacao
        lda F_MDL,x
        sta (PTR),y
        iny
        lda F_MDH,x
        sta (PTR),y
        iny
        lda F_MTL,x
        sta (PTR),y
        iny
        lda F_MTH,x
        sta (PTR),y
        ldy #$25                ; bloco chave do diretorio
        lda #2
        sta (PTR),y
        jmp TWRITE
@x:     rts

; WRDATA: copia o bloco IBI do arquivo FIDX (FBUF) para BLKB, zera o
; que passa do fim do arquivo e grava no bloco DBLK.
WRDATA: ldx FIDX
        lda IBI
        asl
        clc
        adc F_BUFP,x
        sta PTR2+1
        lda #0
        sta PTR2
        tay
@c1:    lda (PTR2),y
        sta BLKB,y
        iny
        bne @c1
        inc PTR2+1
@c2:    lda (PTR2),y
        sta BLKB+256,y
        iny
        bne @c2
        lda IBI
        asl
        sta TMP
        lda F_LENH,x
        sec
        sbc TMP
        cmp #2
        bcs @w
        cmp #1
        beq @h1
        ldy F_LENL,x
        lda #0
@z1:    sta BLKB,y
        iny
        bne @z1
@z2:    sta BLKB+256,y
        iny
        bne @z2
        beq @w
@h1:    ldy F_LENL,x
        lda #0
@z3:    sta BLKB+256,y
        iny
        bne @z3
@w:     lda DBLK
        sta BLK
        lda DBLK+1
        sta BLK+1
        lda #<BLKB
        sta BUF
        lda #>BLKB
        sta BUF+1
        jmp TWRITE

; BLOCOS: A = indice do arquivo -> A = blocos que ele ocupara (dados +
; indice). Arquivos ate 128 KB.
BLOCOS: tax
        lda F_LENL,x
        clc
        adc #$FF
        lda F_LENH,x
        adc #$01
        ror
        bne @b
        lda #1
@b:     cmp #2
        bcc @x
        adc #0                  ; carry=1: +1 do bloco indice
@x:     rts
; =====================================================================
;  OPERACOES DO MENU
; =====================================================================

OPERR:  jsr PRERR
        jmp NEXT

; PRTGT: mostra o alvo
PRTGT:  jsr PRINTI
        .byte "ALVO: ",0
        lda TKIND
        bne @i
        jsr PRINTI
        .byte "VOLUME ",0
        jsr PRTPATH
        jsr PRINTI
        .byte " (",0
        lda TUNIT
        jsr PRUNIT
        jsr PRINTI
        .byte ")",CR,0
        jmp @v
@i:     jsr PRINTI
        .byte "IMAGEM ",0
        jsr PRTPATH
        jsr PRINTI
        .byte CR,"FORMATO: ",0
        lda TOFFL
        ora TOFFH
        beq @i1
        jsr PRINTI
        .byte "2IMG, ",0
@i1:    lda TFMT
        bne @i2
        jsr PRINTI
        .byte "ORDEM PRODOS",CR,0
        jmp @v
@i2:    jsr PRINTI
        .byte "ORDEM DOS",CR,0
@v:     jsr PRINTI
        .byte "VOLUME: /",0
        lda #<TVOL
        sta PTR
        lda #>TVOL
        sta PTR+1
        jsr PRLSTR
        jsr PRINTI
        .byte "  (",0
        lda TOT
        sta NUM
        lda TOT+1
        sta NUM+1
        jsr PRDEC
        jsr PRINTI
        .byte " BLOCOS)",CR,CR,0
        rts

PRTPATH:
        lda #<TPATH
        sta PTR
        lda #>TPATH
        sta PTR+1
        jmp PRLSTR

; BLK0: le o bloco 0 do alvo em TBLK
BLK0:   lda #0
        sta BLK
        sta BLK+1
        lda #<TBLK
        sta BUF
        lda #>TBLK
        sta BUF+1
        jmp TREAD

; WBOOT: grava o bootblock em uso no bloco 0 do alvo
WBOOT:  lda #0
        sta BLK
        sta BLK+1
        lda #<SRCBLK
        sta BUF
        lda #>SRCBLK
        sta BUF+1
        jsr TWRITE
        bcs @x
        jsr CFLUSH
        bcs @x
        lda #0                  ; confere: le de volta e compara
        sta BLK
        sta BLK+1
        lda #<TBLK
        sta BUF
        lda #>TBLK
        sta BUF+1
        jsr TREAD
        bcs @x
        jsr CMPBOOT
        beq @ok
        lda #ERR_NB0            ; o dispositivo nao guardou o bloco 0
        sec                     ; (ex.: /RAM do ProDOS)
        rts
@ok:    clc
@x:     rts

; CMPINT: TBLK = bootblock padrao (o embutido)? Z=1 se igual
CMPINT: ldx #0
@c:     lda BOOTINT,x
        cmp TBLK,x
        bne @x
        lda BOOTINT+256,x
        cmp TBLK+256,x
        bne @x
        inx
        bne @c
@x:     rts

; CMPBOOT: TBLK = SRCBLK? Z=1 se igual
CMPBOOT:
        ldx #0
@c:     lda SRCBLK,x
        cmp TBLK,x
        bne @x
        lda SRCBLK+256,x
        cmp TBLK+256,x
        bne @x
        inx
        bne @c
@x:     rts

; ---------------------------------------------------------------------
;  1) INSTALAR BOOTBLOCK
; ---------------------------------------------------------------------
OPBOOT: jsr PRTGT
        jsr BLK0
        JCS OPERR
        lda #>TBLK
        jsr VALIDBB
        bcc @nob
        jsr CMPBOOT
        bne @dif
        jsr PRINTI
        .byte "O BOOTBLOCK JA E IGUAL AO EM USO.",CR,0
        jmp @chk
@dif:   jsr PRINTI
        .byte "JA TEM BOOTBLOCK PRODOS (DIFERENTE).",CR
        .byte "SUBSTITUIR",0
        jmp @ask
@nob:   lda TBLK
        cmp #$01
        bne @nob2
        jsr PRINTI
        .byte "O BLOCO 0 NAO E BOOT PRODOS (EX.: SO",CR
        .byte "MENSAGEM DO FORMATADOR).",CR,0
@nob2:  jsr PRINTI
        .byte "GRAVAR O BOOTBLOCK",0
@ask:   jsr YESNO
        bcs @wr
        jmp NEXT
@wr:    jsr WBOOT
        JCS OPERR
        jsr PRINTI
        .byte "  BOOTBLOCK GRAVADO.",CR,0
@chk:   lda #<FN_PRODOS
        sta PTR2
        lda #>FN_PRODOS
        sta PTR2+1
        jsr DIRFIND
        bcs @ok
        jsr PRINTI
        .byte CR,"OBS: FALTA O ARQUIVO PRODOS NA RAIZ",CR
        .byte "     (USE A OPCAO 2).",CR,0
@ok:    jmp NEXT

; ---------------------------------------------------------------------
;  2) INCLUIR ARQUIVOS DE SISTEMA
; ---------------------------------------------------------------------
OPSYS:  jsr PRTGT
        lda F_HAVE+IX_PRODOS
        bne @s1
        jsr PRINTI
        .byte "O ARQUIVO PRODOS NAO FOI ENCONTRADO NA",CR
        .byte "PASTA DO PROGRAMA NEM NA RAIZ.",CR,0
        jmp NEXT
@s1:    jsr PRINTI
        .byte "INCLUIR:",CR
        .byte "  1) PRODOS + BASIC.SYSTEM",0
        lda F_HAVE+IX_BASIC
        bne @s2
        jsr PRINTI
        .byte " (NAO HA)",0
@s2:    jsr PRINTI
        .byte CR,"  2) PRODOS + BITSY BYE (QUIT.SYSTEM)",0
        lda F_HAVE+IX_QUIT
        bne @s3
        jsr PRINTI
        .byte " (NAO HA)",0
@s3:    jsr PRINTI
        .byte CR,"  3) SO O PRODOS",CR
        .byte "ESCOLHA (ESC=CANCELA): ",0
@k:     jsr GETKEY
        cmp #KESC
        bne @k1
        jmp MAIN
@k1:    ldx #IX_BASIC
        cmp #'1'|$80
        beq @k2
        ldx #IX_QUIT
        cmp #'2'|$80
        beq @k2
        ldx #$FF
        cmp #'3'|$80
        beq @k3
@kb:    jsr BELL
        jmp @k
@k2:    pha
        lda F_HAVE,x
        bne @k2a
        pla
        jmp @kb
@k2a:   pla
@k3:    stx LAUNCH
        jsr COUT
        jsr CROUT
        jsr CROUT
        lda #1
        sta ASKQ
        jsr SYSINST
        JCS OPERR
        jmp NEXT

; ---------------------------------------------------------------------
;  SYSINST: grava PRODOS (+ LAUNCH, se <> $FF) no alvo.
;  ASKQ=1: pergunta (bootblock ausente, substituir). C=1 erro.
; ---------------------------------------------------------------------
; BBOFFER: se ASKQ=1 e o alvo nao tem bootblock ProDOS, oferece instalar.
; C=1 erro (A = codigo).
BBOFFER:
        lda ASKQ
        beq @ok
        jsr BLK0
        bcc @b0
        rts
@b0:    lda #>TBLK
        jsr VALIDBB
        bcs @ok
        jsr PRINTI
        .byte "O ALVO NAO TEM BOOTBLOCK PRODOS.",CR
        .byte "INSTALAR TAMBEM",0
        jsr YESNO
        bcc @ok
        jsr WBOOT
        bcc @b1
        rts
@b1:    jsr PRINTI
        .byte "  BOOTBLOCK GRAVADO.",CR,0
@ok:    clc
        rts

SYSINST:
        lda #IX_PRODOS
        sta SL_IX
        lda LAUNCH
        sta SL_IX+1
        lda #0
        sta SL_ST
        sta SL_ST+1
        ldx #1
        lda LAUNCH
        cmp #$FF
        beq @n1
        inx
@n1:    stx NSL
        lda TKIND
        beq @vol0
        jmp @img
@vol0:  jsr BBOFFER             ; volume: oferece o bootblock ja
        bcc @vol
        rts

        ; ---- volume: pelo proprio ProDOS (CREATE/WRITE) ----
@vol:   ldx TVOL
@v0:    lda TVOL,x
        sta DSTVOL,x
        dex
        bpl @v0
        jsr MKDSTDIR
        lda #<DSTDIR
        sta SAVEDIR
        lda #>DSTDIR
        sta SAVEDIR+1
        lda #0
        sta SK
@vl:    ldx SK
        lda SL_IX,x
        tax
        jsr LOADSRC
        bcc @v1
        rts
@v1:    jsr SAVEFILE
        inc SK
        lda SK
        cmp NSL
        bne @vl
        jmp @fin

        ; ---- imagem: rotinas proprias, bloco a bloco ----
@img:   lda #0
        sta REP
        sta REP+1
        sta NEEDB
        sta NEEDB+1
        sta NEEDE
        sta SK
@pl:    ldx SK                  ; planeja: ja existe? quanto espaco?
        lda SL_IX,x
        sta FIDX
        jsr FNPTR2
        jsr DIRFIND
        bcc @pn
        lda ASKQ
        beq @pr
        jsr PRINTI
        .byte "  ",0
        jsr PRFNAME
        jsr PRINTI
        .byte " JA EXISTE. SUBSTITUIR",0
        jsr YESNO
        bcs @pr
        ldx SK
        lda #2                  ; pula este arquivo
        sta SL_ST,x
        jmp @pnx
@pr:    ldx SK
        lda #1
        sta SL_ST,x
        ldy #$13                ; blocos que serao liberados
        lda (PTR),y
        clc
        adc REP
        sta REP
        iny
        lda (PTR),y
        adc REP+1
        sta REP+1
        jmp @pb
@pn:    lda DERR
        beq @pn1
        sec
        rts
@pn1:   inc NEEDE
@pb:    lda FIDX
        jsr BLOCOS
        clc
        adc NEEDB
        sta NEEDB
        bcc @pnx
        inc NEEDB+1
@pnx:   inc SK
        lda SK
        cmp NSL
        beq :+
        jmp @pl
:
        jsr COUNTFREE           ; confere o espaco
        bcc @c0
        rts
@c0:    lda #<NULLN
        sta PTR2
        lda #>NULLN
        sta PTR2+1
        jsr DIRFIND
        lda NFREE
        cmp NEEDE
        bcs @c1
        lda #$49                ; diretorio cheio
        sec
        rts
@c1:    lda FREE                ; disponivel = livres + liberados
        clc
        adc REP
        sta AVAIL
        lda FREE+1
        adc REP+1
        sta AVAIL+1
        lda AVAIL+1
        cmp NEEDB+1
        bcc @nesp
        bne @go
        lda AVAIL
        cmp NEEDB
        bcs @go
@nesp:  jsr PRINTI
        .byte "  PRECISA DE ",0
        lda NEEDB
        sta NUM
        lda NEEDB+1
        sta NUM+1
        jsr PRDEC
        jsr PRINTI
        .byte " BLOCOS; HA ",0
        lda AVAIL
        sta NUM
        lda AVAIL+1
        sta NUM+1
        jsr PRDEC
        jsr PRINTI
        .byte ".",CR,0
        lda #ERR_ESP
        sec
        rts
@go:    jsr BBOFFER             ; imagem: so depois de saber que cabe
        bcc @go0
        rts
@go0:   lda #0
        sta SK
@gl:    ldx SK
        lda SL_ST,x
        cmp #2
        beq @gn
        lda SL_IX,x
        tax
        jsr LOADSRC
        bcc @g1
        rts
@g1:    ldx SK
        lda SL_ST,x
        beq @g2
        jsr FNPTR2              ; substitui: apaga o antigo
        jsr DIRFIND
        bcc @g2
        jsr DELENTRY
        bcc @g2
        rts
@g2:    lda #<NULLN             ; entrada livre
        sta PTR2
        lda #>NULLN
        sta PTR2+1
        jsr DIRFIND
        jsr WRITEFILE
        bcs @g3e
        jsr CFLUSH
        bcc @g3
@g3e:   rts
@g3:    jsr PRINTI
        .byte "  ",0
        jsr PRFNAME
        jsr PRINTI
        .byte " GRAVADO (",0
        ldx FIDX
        lda F_LENL,x
        sta NUM
        lda F_LENH,x
        sta NUM+1
        jsr PRDEC
        jsr PRINTI
        .byte " BYTES)",CR,0
@gn:    inc SK
        lda SK
        cmp NSL
        bne @gl

        ; ---- avisos: qual .SYSTEM roda no boot ----
@fin:   lda #<NULLN
        sta PTR2
        lda #>NULLN
        sta PTR2+1
        jsr DIRFIND
        lda FSYS
        bne @f1
        jsr PRINTI
        .byte CR,"OBS: NAO HA NENHUM ARQUIVO .SYSTEM NA",CR
        .byte "     RAIZ PARA O PRODOS EXECUTAR.",CR,0
        clc
        rts
@f1:    lda LAUNCH
        cmp #$FF
        beq @fok
        sta FIDX
        jsr FNPTR2
        lda #<FSYS
        sta PTR
        lda #>FSYS
        sta PTR+1
        jsr NAMECMP
        bcs @fok
        jsr PRINTI
        .byte CR,"OBS: INICIALIZA COM O ",0
        lda #<FSYS
        sta PTR
        lda #>FSYS
        sta PTR+1
        jsr PRLSTR
        jsr PRINTI
        .byte ".",CR,"FAZER O ",0
        jsr PRFNAME
        jsr PRINTI
        .byte CR,"INICIALIZAR",0
        jsr YESNO
        bcc @fok
        jsr FNPTR2
        jmp SWAPNAME
@fok:   clc
        rts

; ---------------------------------------------------------------------
;  SYSCHOOSE: lista os .SYSTEM da raiz e deixa escolher qual boota.
;  (o ProDOS executa no boot o 1o arquivo SYS "*.SYSTEM" do diretorio)
;  C=1 erro.
; ---------------------------------------------------------------------
SYSCHOOSE:
        jsr SYSLIST
        bcc :+
        rts
:       lda NSYS
        cmp #2
        bcs :+
        clc                     ; so um: nada a escolher
        rts
:       jsr PRINTI
        .byte CR,"TROCAR O QUE INICIALIZA",0
        jsr YESNO
        bcs :+
        rts
:       lda #0
        sta MI
@l:     lda MI                  ; "  A) NOME"
        clc
        adc #'A'|$80
        pha
        jsr PRINTI
        .byte "  ",0
        pla
        jsr COUT
        jsr PRINTI
        .byte ") ",0
        lda MI
        jsr SLADDR
        jsr PRLSTR
        jsr CROUT
        inc MI
        lda MI
        cmp NSYS
        bne @l
        jsr PRINTI
        .byte "QUAL (ESC=NENHUM)? ",0
@k:     jsr GETKEY
        cmp #KESC
        bne :+
        jsr CROUT
        clc
        rts
:       sec
        sbc #'A'|$80
        bcc @kb
        cmp NSYS
        bcs @kb
        pha
        clc
        adc #'A'|$80
        jsr COUT
        jsr CROUT
        pla
        bne :+
        clc                     ; o 1o ja e o que boota
        rts
:       jsr SLADDR
        lda PTR
        sta PTR2
        lda PTR+1
        sta PTR2+1
        jmp SWAPNAME
@kb:    jsr BELL
        jmp @k

; SLADDR: A = indice -> PTR = nome na lista (FBUF + A*16)
SLADDR: sta PTR
        lda #0
        sta PTR+1
        ldx #4
@m:     asl PTR
        rol PTR+1
        dex
        bne @m
        lda PTR+1
        clc
        adc #>FBUF
        sta PTR+1
        rts

; SYSLIST: NSYS nomes (ate MAXSYS) dos arquivos SYS "*.SYSTEM" da raiz,
; na ordem do diretorio, em FBUF (16 bytes cada). C=1 erro.
SYSLIST:
        lda #0
        sta NSYS
        lda #1
        sta DFIRST
        lda #2
        sta DB
        lda #0
        sta DB+1
@b:     lda DB
        sta BLK
        lda DB+1
        sta BLK+1
        lda #<DIRBUF
        sta BUF
        lda #>DIRBUF
        sta BUF+1
        jsr TREAD
        bcc :+
        rts
:       lda #0
        sta DI
        lda DFIRST
        beq @e
        inc DI                  ; cabecalho
@e:     ldx DI
        lda EOFL,x
        clc
        adc #<DIRBUF
        sta PTR
        lda EOFH,x
        adc #>DIRBUF
        sta PTR+1
        ldy #0
        lda (PTR),y
        beq @n
        cmp #$D0
        bcs @n
        ldy #$10
        lda (PTR),y
        cmp #$FF
        bne @n
        jsr ISSYS
        bcc @n
        lda NSYS
        cmp #MAXSYS
        bcs @n
        lda PTR                 ; copia o nome
        sta SPTR
        lda PTR+1
        sta SPTR+1
        lda NSYS
        jsr SLADDR
        ldy #0
        lda (SPTR),y
        and #$0F
        sta (PTR),y
        tay
@c:     lda (SPTR),y
        sta (PTR),y
        dey
        bne @c
        inc NSYS
@n:     inc DI
        lda DI
        cmp #13
        bne @e
        lda #0
        sta DFIRST
        lda DIRBUF+2            ; proximo bloco
        sta DB
        lda DIRBUF+3
        sta DB+1
        ora DB
        beq :+
        jmp @b
:
        clc
        rts

; ---------------------------------------------------------------------
;  SWAPNAME: PTR2 = nome. Troca de lugar no diretorio raiz a entrada desse
;  arquivo e a do .SYSTEM que boota hoje (FSYS): ele passa a ser o 1o.
;  C=1 erro (A = codigo).
; ---------------------------------------------------------------------
SWAPNAME:
        ldy #15                 ; copia o nome (o DIRFIND mexe nos ponteiros)
@c00:   lda (PTR2),y
        sta SWN2,y
        dey
        bpl @c00
        lda #<SWN2
        sta PTR2
        lda #>SWN2
        sta PTR2+1
        jsr DIRFIND             ; entrada 1 = o escolhido
        bcs @f0
        lda #$46
        sec
        rts
@f0:    jsr @save
        ldx #38
@c1:    lda SWE,x
        sta SWE1,x
        dex
        bpl @c1
        lda SWB
        sta SWB1
        lda SWB+1
        sta SWB1+1
        lda SWO
        sta SWO1
        lda SWO+1
        sta SWO1+1
        ldx #15                 ; entrada 2 = o que boota hoje
@c2:    lda FSYS,x
        sta SWN,x
        dex
        bpl @c2
        lda #<SWN
        sta PTR2
        lda #>SWN
        sta PTR2+1
        jsr DIRFIND
        bcs @f1
        lda #$46
        sec
        rts
@f1:    jsr @save               ; (DIRBUF = bloco da entrada 2)
        lda SWO                 ; entrada 1 no lugar da 2
        sta PTR
        lda SWO+1
        sta PTR+1
        ldy #38
@p1:    lda SWE1,y
        sta (PTR),y
        dey
        bpl @p1
        lda SWB
        ldx SWB+1
        jsr @wr
        bcs @x
        lda SWB1                ; rele o bloco da entrada 1 e poe a 2 la
        sta BLK
        lda SWB1+1
        sta BLK+1
        jsr @buf
        jsr TREAD
        bcs @x
        lda SWO1
        sta PTR
        lda SWO1+1
        sta PTR+1
        ldy #38
@p2:    lda SWE,y
        sta (PTR),y
        dey
        bpl @p2
        lda SWB1
        ldx SWB1+1
        jsr @wr
        bcs @x
        jsr PRINTI
        .byte "  PRONTO: INICIALIZA O ",0
        lda #<SWN2
        sta PTR
        lda #>SWN2
        sta PTR+1
        jsr PRLSTR
        jsr PRINTI
        .byte ".",CR,0
        clc
@x:     rts
@wr:    sta BLK                 ; grava DIRBUF no bloco A/X
        stx BLK+1
        jsr @buf
        jsr TWRITE
        bcs @wx
        jsr CFLUSH
@wx:    rts
@buf:   lda #<DIRBUF
        sta BUF
        lda #>DIRBUF
        sta BUF+1
        rts
@save:  lda DEBLK               ; SWB/SWO/SWE = entrada achada pelo DIRFIND
        sta SWB
        lda DEBLK+1
        sta SWB+1
        lda PTR
        sta SWO
        lda PTR+1
        sta SWO+1
        ldy #38
@sv:    lda (PTR),y
        sta SWE,y
        dey
        bpl @sv
        rts

; LOADSRC: X = indice. Le o arquivo de origem (pasta do programa ou
; raiz) para FBUF. C=1 erro.
LOADSRC:
        stx FIDX
        lda F_ROOT,x
        beq @s
        lda #<ROOTDIR
        sta PTR
        lda #>ROOTDIR
        sta PTR+1
        jmp @p
@s:     lda #<SRCDIR
        sta PTR
        lda #>SRCDIR
        sta PTR+1
@p:     jsr FNPTR2
        jsr CATPATH
        jsr MLI                 ; OPEN (buffer 2)
        .byte $C8
        .word OPEN2_P
        bcc @o
        rts
@o:     lda OPEN2_REF
        sta RW_REF
        ldx FIDX
        lda #<FBUF
        sta RW_BUF
        lda #>FBUF
        sta RW_BUF+1
        lda F_LENL,x
        sta RW_REQ
        lda F_LENH,x
        sta RW_REQ+1
        ora RW_REQ
        beq @c
        jsr MLI                 ; READ
        .byte $CA
        .word RW_P
@c:     php
        pha
        lda OPEN2_REF
        sta CL_REF
        jsr MLI
        .byte $CC
        .word CL_P
        pla
        plp
        rts

; ---------------------------------------------------------------------
;  3) CAPTURAR BOOTBLOCK
; ---------------------------------------------------------------------
OPCAPT: jsr PRTGT
        jsr BLK0
        JCS OPERR
        lda #>TBLK
        jsr VALIDBB
        bcs @c1
        lda #ERR_BOOT
        jmp OPERR
@c1:    jsr PRINTI
        .byte "BOOTBLOCK PRODOS ENCONTRADO.",CR
        .byte "USAR ESTE E SALVAR EM ARQUIVO",0
        jsr YESNO
        bcs @c2
        jmp NEXT
@c2:    jsr TCLOSE              ; libera o buffer 1 para gravar o arquivo
        ldx #0
@cp:    lda TBLK,x
        sta SRCBLK,x
        lda TBLK+256,x
        sta SRCBLK+256,x
        inx
        bne @cp
        lda #2
        sta BBSRC
        ldx #IX_BOOT
        lda #$C3
        sta F_ACC,x
        lda #$06
        sta F_TYPE,x
        lda #<SRCBLK
        sta F_AUXL,x
        lda #>SRCBLK
        sta F_AUXH,x
        lda #0
        sta F_MDL,x
        sta F_MDH,x
        sta F_MTL,x
        sta F_MTH,x
        sta F_CDL,x
        sta F_CDH,x
        sta F_CTL,x
        sta F_CTH,x
        sta F_LENL,x
        lda #2
        sta F_LENH,x
        lda #<SRCDIR
        sta SAVEDIR
        lda #>SRCDIR
        sta SAVEDIR+1
        stx FIDX
        jsr SAVEFILE
        jsr PRINTI
        .byte "  BOOTBLOCK EM USO: O CAPTURADO.",CR,0
        jmp NEXT

; ---------------------------------------------------------------------
;  6) INFORMACOES
; ---------------------------------------------------------------------
OPINFO: jsr PRTGT
        jsr COUNTFREE
        JCS OPERR
        jsr PRINTI
        .byte "BLOCOS LIVRES: ",0
        lda FREE
        sta NUM
        lda FREE+1
        sta NUM+1
        jsr PRDEC
        jsr CROUT
        jsr PRINTI
        .byte "BOOTBLOCK    : ",0
        jsr BLK0
        JCS OPERR
        lda #>TBLK
        jsr VALIDBB
        bcc @b1
        jsr CMPINT
        bne @b0
        jsr PRINTI
        .byte "PRODOS (PADRAO)",CR,0
        jmp @f
@b0:    jsr PRINTI
        .byte "PRODOS (VARIANTE)",CR,0
        jmp @f
@b1:    lda TBLK
        cmp #$01
        bne @b2
        jsr PRINTI
        .byte "NAO E BOOT PRODOS",CR,0
        jmp @f
@b2:    jsr PRINTI
        .byte "NAO TEM",CR,0
@f:     lda #IX_PRODOS          ; arquivos de sistema
        jsr INFOF
        lda #IX_BASIC
        jsr INFOF
        lda #IX_QUIT
        jsr INFOF
        lda #<NULLN
        sta PTR2
        lda #>NULLN
        sta PTR2+1
        jsr DIRFIND
        jsr PRINTI
        .byte "INICIALIZA   : ",0
        lda FSYS
        bne @s1
        jsr PRINTI
        .byte "(NENHUM .SYSTEM NA RAIZ)",CR,0
        jmp NEXT
@s1:    lda #<FSYS
        sta PTR
        lda #>FSYS
        sta PTR+1
        jsr PRLSTR
        jsr CROUT
        jsr SYSCHOOSE
        bcc @s2
        jsr PRERR
@s2:    jmp NEXT

; INFOF: A = indice; mostra "NOME: PRESENTE/NAO HA" (+ versao do PRODOS)
INFOF:  sta FIDX
        jsr FNPTR2
        lda PTR2
        sta PTR
        lda PTR2+1
        sta PTR+1
        jsr PRLSTR
        ldy #0                  ; alinha em 13 colunas
        lda (PTR),y
        sta TMP2
@sp:    lda TMP2
        cmp #13
        bcs @sx
        lda #' '|$80
        jsr COUT
        inc TMP2
        bne @sp
@sx:    jsr PRINTI
        .byte ": ",0
        jsr FNPTR2
        jsr DIRFIND
        bcs @y
        jsr PRINTI
        .byte "NAO HA",CR,0
        rts
@y:     jsr PRINTI
        .byte "PRESENTE",0
        lda FIDX
        bne @yx
        jsr VERSCAN             ; PRODOS: procura a versao
        bcc @yx
        jsr PRINTI
        .byte " (",0
        lda #<VERS
        sta PTR
        lda #>VERS
        sta PTR+1
        jsr PRLSTR
        jsr PRINTI
        .byte ")",0
@yx:    jmp CROUT

; VERSCAN: entrada (PTR) do PRODOS -> VERS = "V2.4.3" etc. C=1 se achou
VERSCAN:
        ldy #0
        lda (PTR),y
        lsr
        lsr
        lsr
        lsr
        sta DST
        ldy #$11
        lda (PTR),y
        sta BLK
        iny
        lda (PTR),y
        sta BLK+1
        lda #0
        sta MJ
        lda DST
        cmp #1
        beq @blk
        cmp #2
        bne @no
        lda #<IDXBUF            ; sapling: le o indice
        sta BUF
        lda #>IDXBUF
        sta BUF+1
        jsr TREAD
        bcs @no
@nx:    ldx MJ                  ; proximo bloco de dados
        cpx #48
        bcs @no
        lda IDXBUF,x
        sta BLK
        lda IDXBUF+256,x
        sta BLK+1
        inc MJ
        ora BLK
        beq @nx
@blk:   lda #<TBLK
        sta BUF
        lda #>TBLK
        sta BUF+1
        jsr TREAD
        bcs @no
        jsr SCANV
        bcs @yes
        lda DST
        cmp #2
        beq @nx
@no:    clc
        rts
@yes:   sec
        rts

; SCANV: procura "PRODOS [8 ][V]d." em TBLK; copia a versao para VERS
SCANV:  lda #<TBLK
        sta PTR2
        lda #>TBLK
        sta PTR2+1
@l:     ldy #0
@c:     lda (PTR2),y
        and #$5F
        cmp PRODS,y
        bne @nx
        iny
        cpy #6
        bne @c
        lda (PTR2),y
        and #$7F
        cmp #' '
        bne @nx
        iny
        lda (PTR2),y
        and #$7F
        cmp #'8'
        bne @v
        iny
        lda (PTR2),y
        and #$7F
        cmp #' '
        bne @nx
        iny
@v:     lda (PTR2),y
        and #$5F
        cmp #'V'
        bne @d
        iny
@d:     lda (PTR2),y
        and #$7F
        cmp #'0'
        bcc @nx
        cmp #'9'+1
        bcs @nx
        iny
        lda (PTR2),y
        and #$7F
        dey
        cmp #'.'
        bne @nx
        ldx #1                  ; copia "V" + digitos e pontos
        lda #'V'
        sta VERS,x
@cv:    lda (PTR2),y
        and #$7F
        cmp #'.'
        beq @ok
        cmp #'0'
        bcc @end
        cmp #'9'+1
        bcs @end
@ok:    inx
        sta VERS,x
        iny
        cpx #12
        bcc @cv
@end:   stx VERS
        sec
        rts
@nx:    inc PTR2
        bne @n2
        inc PTR2+1
@n2:    lda PTR2+1              ; ate TBLK + $1F0
        cmp #>(TBLK+$1F0)
        bcc @l
        lda PTR2
        cmp #<(TBLK+$1F0)
        bcs :+
        jmp @l
:
        clc
        rts
PRODS:  .byte "PRODOS"
; =====================================================================
;  4) e 5) CRIAR IMAGEM DE DISCO (vazia ou bootavel)
;  TPATH = pasta escolhida no navegador
; =====================================================================
CREATE: lda MODE
        cmp #5
        beq :+
        jmp @cn
:
        lda F_HAVE+IX_PRODOS    ; bootavel: precisa de PRODOS + lancador
        bne @c0
        jsr PRINTI
        .byte "SEM O ARQUIVO PRODOS NAO DA PARA CRIAR",CR
        .byte "IMAGEM INICIALIZAVEL.",CR,0
        jmp NEXT
@c0:    lda F_HAVE+IX_BASIC
        ora F_HAVE+IX_QUIT
        bne @cn
        jsr PRINTI
        .byte "FALTA O BASIC.SYSTEM OU O QUIT.SYSTEM",CR
        .byte "PARA A IMAGEM INICIALIZAVEL.",CR,0
        jmp NEXT

        ; ---- nome do arquivo ----
@cn:    jsr PRINTI
        .byte "PASTA: ",0
        jsr PRTPATH
        jsr PRINTI
        .byte CR,CR,"NOME DO ARQUIVO, SEM EXTENSAO",CR
        .byte "(ENTER = CANCELA): ",0
        jsr GETLN1
        stx LINELEN
        cpx #0
        bne @cn1
        jmp MAIN
@cn1:   lda #11                 ; 15 - extensao (ate 4)
        sta VMAX
        lda #<NAMEBUF
        sta PTR
        lda #>NAMEBUF
        sta PTR+1
        jsr VALNAME
        bcs @ty
        jsr PRINTI
        .byte "NOME INVALIDO: ATE 11 LETRAS, DIGITOS",CR
        .byte "OU PONTO, COMECANDO COM LETRA.",CR,0
        jmp @cn

        ; ---- tipo ----
@ty:    jsr PRINTI
        .byte CR,"TIPO DE IMAGEM:",CR
        .byte "  1) .PO   140K  5,25 (ORDEM PRODOS)",CR
        .byte "  2) .DSK  140K  5,25 (ORDEM DOS)",CR
        .byte "  3) .2MG  140K  5,25",CR
        .byte "  4) .PO   800K  3,5",CR
        .byte "  5) .2MG  800K  3,5",CR
        .byte "TIPO (ESC=CANCELA): ",0
@tk:    jsr GETKEY
        cmp #KESC
        bne @tk1
        jmp MAIN
@tk1:   cmp #'1'|$80
        bcc @tkb
        cmp #('5'|$80)+1
        bcs @tkb
        jsr COUT
        pha                     ; (o CROUT da ROM devolve A = $8D)
        jsr CROUT
        pla
        and #$07
        sec
        sbc #1
        sta ITYPE
        tax
        lda ITY_FMT,x
        sta IFMT
        lda ITY_BLKL,x
        sta IBLKS
        lda ITY_BLKH,x
        sta IBLKS+1
        lda #0
        sta IOFF
        lda IFMT
        cmp #2
        bne @fn
        lda #64
        sta IOFF
        jmp @fn
@tkb:   jsr BELL
        jmp @tk

        ; ---- FNIMG = nome + extensao ----
@fn:    ldy #0
        lda NAMEBUF
        sta TMP
@f1:    cpy TMP
        beq @f2
        lda NAMEBUF+1,y
        sta FNIMG+1,y
        iny
        bne @f1
@f2:    ldx ITYPE
        lda ITY_EXTO,x
        tax
@f3:    lda EXTS,x
        beq @f4
        sta FNIMG+1,y
        inx
        iny
        bne @f3
@f4:    sty FNIMG

        ; ---- nome do volume ----
@cv:    jsr PRINTI
        .byte "NOME DO VOLUME [",0
        lda #<NAMEBUF
        sta PTR
        lda #>NAMEBUF
        sta PTR+1
        jsr PRLSTR
        jsr PRINTI
        .byte "]: ",0
        jsr GETLN1
        stx LINELEN
        cpx #0
        bne @cv1
        ldx NAMEBUF
@cv0:   lda NAMEBUF,x
        sta IVOL,x
        dex
        bpl @cv0
        jmp @cl
@cv1:   lda #15
        sta VMAX
        lda #<IVOL
        sta PTR
        lda #>IVOL
        sta PTR+1
        jsr VALNAME
        bcs @cl
        jsr PRINTI
        .byte "NOME INVALIDO: ATE 15 LETRAS, DIGITOS",CR
        .byte "OU PONTO, COMECANDO COM LETRA.",CR,0
        jmp @cv

        ; ---- bootavel: qual lancador ----
@cl:    lda MODE
        cmp #5
        beq @cl0
        jmp @cf
@cl0:   lda #IX_BASIC
        sta LAUNCH
        lda F_HAVE+IX_BASIC
        bne @cl1
        jmp @lq0
@cl1:   lda F_HAVE+IX_QUIT
        bne @cl2
        jmp @cf
@cl2:   jsr PRINTI
        .byte "ARQUIVOS DE SISTEMA DA IMAGEM:",CR
        .byte "  1) PRODOS + BASIC.SYSTEM",CR
        .byte "  2) PRODOS + BITSY BYE (QUIT.SYSTEM)",CR
        .byte "ESCOLHA: ",0
@lk:    jsr GETKEY
        cmp #'1'|$80
        beq @lb
        cmp #'2'|$80
        beq @lq
        cmp #KESC
        bne @lk1
        jmp MAIN
@lk1:   jsr BELL
        jmp @lk
@lb:    jsr COUT
        jsr CROUT
        jmp @cf
@lq:    jsr COUT
        jsr CROUT
@lq0:   lda #IX_QUIT
        sta LAUNCH

        ; ---- caminho e confirmacao ----
@cf:    ldx TPATH               ; IMGPATH = pasta + "/" + FNIMG
@p0:    lda TPATH,x
        sta IMGPATH,x
        dex
        bpl @p0
        ldx IMGPATH
        inx
        lda #'/'
        sta IMGPATH,x
        ldy #0
@p1:    iny
        inx
        lda FNIMG,y
        sta IMGPATH,x
        cpy FNIMG
        bne @p1
        stx IMGPATH
@p2:    lda IMGPATH,x           ; PATH = IMGPATH
        sta PATH,x
        dex
        bpl @p2
        jsr CROUT
        jsr PRINTI
        .byte "CRIAR ",0
        jsr PRPATH
        jsr PRINTI
        .byte CR,"  ",0
        lda IBLKS
        sta NUM
        lda IBLKS+1
        sta NUM+1
        jsr PRDEC
        jsr PRINTI
        .byte " BLOCOS, VOLUME /",0
        lda #<IVOL
        sta PTR
        lda #>IVOL
        sta PTR+1
        jsr PRLSTR
        lda MODE
        cmp #5
        bne @cf1
        jsr PRINTI
        .byte CR,"  INICIALIZAVEL: PRODOS + ",0
        lda LAUNCH
        cmp #IX_QUIT
        beq @cf0
        jsr PRINTI
        .byte "BASIC.SYSTEM",0
        jmp @cf1
@cf0:   jsr PRINTI
        .byte "BITSY BYE",0
@cf1:   jsr PRINTI
        .byte CR,"CONFIRMA",0
        jsr YESNO
        bcs @ex
        jmp MAIN

        ; ---- ja existe? ----
@ex:    lda #0
        sta EXISTS
        sta REPB
        sta REPB+1
        jsr GFIPATH
        bcs @ex1
        jsr PRINTI
        .byte "  O ARQUIVO JA EXISTE. SUBSTITUIR",0
        jsr YESNO
        bcs @exs
        jmp MAIN
@exs:   inc EXISTS
        lda GFI_BLKS
        sta REPB
        lda GFI_BLKS+1
        sta REPB+1
        jmp @sp
@ex1:   cmp #$46
        beq @sp
        jmp CERR0

        ; ---- espaco: o volume da pasta tem lugar para o arquivo inteiro? ----
@sp:    lda IBLKS               ; blocos de dados (+1 com o cabecalho 2IMG)
        sta NEEDC
        lda IBLKS+1
        sta NEEDC+1
        lda IOFF
        beq @sp1
        inc NEEDC
        bne @sp1
        inc NEEDC+1
@sp1:   lda #1                  ; blocos de indice: 1 ate 256 blocos,
        sta TMPL                ; senao 1 mestre + teto(n/256)
        lda NEEDC+1
        beq @sp3
        cmp #1
        bne @sp2
        lda NEEDC
        beq @sp3
@sp2:   lda NEEDC+1
        clc
        adc #1
        ldx NEEDC
        beq :+
        adc #1
:       sta TMPL
@sp3:   lda TMPL                ; total = dados + indices + 1 (folga da pasta)
        sec
        adc NEEDC
        sta NEEDC
        bcc :+
        inc NEEDC+1
:       ldx #1                  ; PATH = "/VOLUME"
@sv:    lda IMGPATH,x
        sta PATH,x
        inx
        cpx IMGPATH
        beq @sv0
        bcs @sv1
@sv0:   lda IMGPATH,x
        cmp #'/'
        bne @sv
@sv1:   dex
        stx PATH
        jsr GFIPATH             ; total (aux) e usados do volume
        php
        pha
        ldx IMGPATH             ; PATH = o arquivo de novo
@sv2:   lda IMGPATH,x
        sta PATH,x
        dex
        bpl @sv2
        pla
        plp
        bcc @sv3
        jmp CERR0
@sv3:   jsr ROOTCHK             ; raiz do volume sem entrada livre?
        bcc @sv4
        jsr PRINTI
        .byte "  A RAIZ DO VOLUME ESTA CHEIA (NAO HA",CR
        .byte "  ENTRADA LIVRE). ESCOLHA UMA PASTA.",CR,0
        jmp NEXT
@sv4:   lda GFI_AUX             ; livres = total - usados + os do antigo
        sec
        sbc GFI_BLKS
        sta AVAIL
        lda GFI_AUX+1
        sbc GFI_BLKS+1
        sta AVAIL+1
        lda AVAIL
        clc
        adc REPB
        sta AVAIL
        lda AVAIL+1
        adc REPB+1
        sta AVAIL+1
        lda AVAIL+1
        cmp NEEDC+1
        bcc @nsp
        bne @spok
        lda AVAIL
        cmp NEEDC
        bcs @spok
@nsp:   jsr PRINTI
        .byte "  ESPACO INSUFICIENTE NO VOLUME:",CR
        .byte "  PRECISA DE ",0
        lda NEEDC
        sta NUM
        lda NEEDC+1
        sta NUM+1
        jsr PRDEC
        jsr PRINTI
        .byte " BLOCOS, TEM ",0
        lda AVAIL
        sta NUM
        lda AVAIL+1
        sta NUM+1
        jsr PRDEC
        jsr PRINTI
        .byte ".",CR,0
        jmp NEXT
@spok:  lda EXISTS
        bne :+
        jmp @cr
:       jsr GFIPATH             ; (de novo: os dados do arquivo para destravar)
        JCS CERR0
@ex0:   lda #$C3
        sta GFI_ACC
        lda #$07
        sta GFI_P
        jsr MLI                 ; destrava
        .byte $C3
        .word GFI_P
        JCS CERR0
        jsr MLI                 ; DESTROY
        .byte $C1
        .word DS_P
        JCS CERR0
        jmp @cr

        ; ---- cria, abre e enche de zeros ----
@cr:    lda #$C3
        sta CR_ACC
        ldx IFMT
        lda IT_TYPE,x
        sta CR_TYPE
        lda IT_AUXL,x
        sta CR_AUX
        lda IT_AUXH,x
        sta CR_AUX+1
        lda #$01
        sta CR_STYPE
        lda #0
        sta CR_CDATE
        sta CR_CDATE+1
        sta CR_CTIME
        sta CR_CTIME+1
        jsr MLI                 ; CREATE
        .byte $C0
        .word CR_P
        JCS CERR0
        jsr MLI                 ; OPEN (buffer 1) -> vira o alvo
        .byte $C8
        .word OPEN_P
        JCS CERRD
        jsr CINVAL
        lda OPEN_REF
        sta TREF
        sta RW_REF
        sta MK_REF
        lda #1
        sta TKIND
        lda #0
        sta TFMT
        lda IFMT
        cmp #1
        bne @o1
        sta TFMT                ; .DSK: ordem DOS
@o1:    lda IOFF
        sta TOFFL
        lda #0
        sta TOFFH
        lda IBLKS
        sta TBLKS
        lda IBLKS+1
        sta TBLKS+1
        lda IFMT                ; cabecalho 2IMG
        cmp #2
        bne @z0
        lda IBLKS
        sta HDR2MG+20
        lda IBLKS+1
        sta HDR2MG+21
        lda #0
        sta HDR2MG+28
        lda IBLKS
        asl
        sta HDR2MG+29
        lda IBLKS+1
        rol
        sta HDR2MG+30
        lda #<HDR2MG
        sta RW_BUF
        lda #>HDR2MG
        sta RW_BUF+1
        lda #64
        sta RW_REQ
        lda #0
        sta RW_REQ+1
        jsr MLI
        .byte $CB
        .word RW_P
        JCS CERRC
@z0:    lda #'A'                ; marca: inicio da gravacao
        jsr TMARK
        jsr PRINTI
        .byte "GRAVANDO",0
        lda #<FBUF              ; 16 KB de zeros em FBUF
        sta PTR
        lda #>FBUF
        sta PTR+1
        ldx #ZPAGES
        lda #0
        tay
@z1:    sta (PTR),y
        iny
        bne @z1
        inc PTR+1
        dex
        bne @z1
        lda IBLKS
        sta CNT
        lda IBLKS+1
        sta CNT+1
@zl:    lda #<FBUF
        sta RW_BUF
        lda #>FBUF
        sta RW_BUF+1
        lda #0
        sta RW_REQ
        lda CNT+1               ; pedaco = min(CNT, ZPAGES/2) blocos
        bne @zf
        lda CNT
        cmp #ZPAGES/2
        bcs @zf
        asl
        bne @zs
@zf:    lda #ZPAGES
@zs:    sta RW_REQ+1
        jsr MLI                 ; WRITE de zeros
        .byte $CB
        .word RW_P
        JCS CERRC
        lda #'.'|$80
        jsr COUT
        lda RW_REQ+1            ; CNT -= blocos gravados
        lsr
        sta TMPL
        lda CNT
        sec
        sbc TMPL
        sta CNT
        bcs @z3
        dec CNT+1
@z3:    lda CNT
        ora CNT+1
        bne @zl
        jsr CROUT
        lda #'Z'                ; marca: zeros gravados
        jsr TMARK

        ; ---- formata: bootblock, diretorio (2-5), bitmap (6) ----
        jsr WBOOT
        JCS CERRC
        lda #2
        sta WB
@dl:    jsr CLRA
        lda WB
        cmp #2
        beq @dp
        sec
        sbc #1
        sta BLKA
@dp:    lda WB
        cmp #5
        beq @dn
        clc
        adc #1
        sta BLKA+2
@dn:    lda WB
        cmp #2
        bne @dw
        jsr DIRHDR
@dw:    lda WB
        sta BLK
        lda #0
        sta BLK+1
        lda #<BLKA
        sta BUF
        lda #>BLKA
        sta BUF+1
        jsr TWRITE
        JCS CERRC
        inc WB
        lda WB
        cmp #6
        bne @dl
        jsr CLRA                ; bitmap: livres de 7 ate o fim
        lda #7
        sta CB
        lda #0
        sta CB+1
@bl:    lda CB+1
        cmp IBLKS+1
        bcc @b1
        bne @bx
        lda CB
        cmp IBLKS
        bcs @bx
@b1:    lda CB
        sta TMPL
        lda CB+1
        sta TMPH
        lsr TMPH
        ror TMPL
        lsr TMPH
        ror TMPL
        lsr TMPH
        ror TMPL
        ldy TMPL
        lda CB
        and #7
        tax
        lda BITM,x
        ora BLKA,y
        sta BLKA,y
        inc CB
        bne @bl
        inc CB+1
        jmp @bl
@bx:    lda #6
        sta BLK
        lda #0
        sta BLK+1
        lda #<BLKA
        sta BUF
        lda #>BLKA
        sta BUF+1
        jsr TWRITE
        JCS CERRC

        ; ---- bootavel: PRODOS + lancador ----
        lda MODE
        cmp #5
        bne @fim
        jsr VOLCHK
        JCS CERRC
        lda #0
        sta ASKQ
        jsr SYSINST
        JCS CERRC
@fim:   lda #'C'                ; marca: conteudo no cache/arquivo
        jsr TMARK
        jsr TCLOSE
        bcc @fim1
        jmp CERRD               ; apaga o arquivo e mostra o erro
@fim1:  jsr PRINTI
        .byte "IMAGEM CRIADA: ",0
        lda #<IMGPATH
        sta PTR
        lda #>IMGPATH
        sta PTR+1
        jsr PRLSTR
        jsr CROUT
        lda MODE
        cmp #5
        beq @ok5
        jsr PRINTI
        .byte "(VAZIA: TEM O BOOTBLOCK, MAS SEM O",CR
        .byte " PRODOS NAO DA BOOT)",CR,0
        jmp NEXT
@ok5:   jsr PRINTI
        .byte "(INICIALIZAVEL)",CR,0
        jmp NEXT

; erros da criacao: C = fecha e apaga; D = apaga; 0 = so mostra
CERRC:  pha
        jsr TCLOSE
        pla
CERRD:  pha
        ldx IMGPATH
@p:     lda IMGPATH,x
        sta PATH,x
        dex
        bpl @p
        jsr MLI                 ; DESTROY do arquivo incompleto
        .byte $C1
        .word DS_P
        pla
CERR0:  jsr PRERR
        jmp NEXT

; ROOTCHK: a imagem nova vai para a raiz do volume (TPATH = "/VOL") e a
; raiz nao tem entrada livre? C=1 se cheia. (Uma subpasta cresce sozinha;
; a raiz tem tamanho fixo, normalmente 4 blocos = 51 entradas.)
ROOTCHK:
        lda EXISTS              ; substituindo: reaproveita a entrada
        bne @no
        ldx TPATH
@s:     lda TPATH,x
        cmp #'/'
        beq @sl
        dex
        bne @s
@sl:    cpx #1                  ; a unica barra e a do comeco?
        bne @no
        lda BUNIT
        sta RB_UNIT
        lda #<DIRBUF
        sta RB_BUF
        lda #>DIRBUF
        sta RB_BUF+1
        lda #2
        sta RB_BLK
        lda #0
        sta RB_BLK+1
        sta MI                  ; blocos da raiz
@b:     jsr MLI
        .byte $80
        .word RB_P
        bcs @no                 ; (erro: deixa o CREATE decidir)
        lda MI
        bne @b1
        lda DIRBUF+$25          ; arquivos na raiz
        sta TMPL
        lda DIRBUF+$26
        sta TMPH
@b1:    inc MI
        lda DIRBUF+2
        sta RB_BLK
        lda DIRBUF+3
        sta RB_BLK+1
        ora RB_BLK
        bne @b
        lda #0                  ; capacidade = blocos*13 - 1
        ldx MI
@m:     clc
        adc #13
        dex
        bne @m
        sec
        sbc #1
        ldx TMPH
        bne @full
        cmp TMPL
        beq @full
        bcc @full
@no:    clc
        rts
@full:  sec
        rts

; CLRA: zera BLKA
CLRA:   lda #0
        tay
@c:     sta BLKA,y
        sta BLKA+256,y
        iny
        bne @c
        rts

; DIRHDR: cabecalho do volume novo em BLKA (bloco 2)
DIRHDR: lda IVOL
        ora #$F0
        sta BLKA+4
        ldy IVOL
@n:     lda IVOL,y
        sta BLKA+4,y
        dey
        bne @n
        ldy #3
@d:     lda PDATE,y
        sta BLKA+$1C,y
        dey
        bpl @d
        lda #$C3
        sta BLKA+$22
        lda #$27
        sta BLKA+$23
        lda #$0D
        sta BLKA+$24
        lda #6
        sta BLKA+$27
        lda IBLKS
        sta BLKA+$29
        lda IBLKS+1
        sta BLKA+$2A
        rts
QUITPGM:
        jsr CROUT
        jsr MLI
        .byte $65
        .word QUIT_P
        brk                     ; nao deve voltar

; ---------------------------------------------------------------------
;  FATAL: A = erro. Mostra, espera tecla e sai.
; ---------------------------------------------------------------------
FATAL:  jsr PRERR
        jsr PRINTI
        .byte "TECLE ALGO PARA SAIR.",0
        jsr GETKEY
        jmp QUITPGM

; =====================================================================
;  GETDIRS: descobre a pasta do programa (SRCDIR) e a raiz do volume
;  dele (ROOTDIR). SAMEDIR=1 se forem iguais.
; =====================================================================
GETDIRS:
        jsr MLI                 ; GET_PREFIX
        .byte $C7
        .word PFX_P
        bcs @dev
        lda SRCDIR
        beq @dev
        ; raiz = "/" + 1o componente + "/"
        ldx #1
        lda #'/'
        sta ROOTDIR+1
@g1:    inx
        cpx SRCDIR
        beq @g2
        bcs @g3
@g2:    lda SRCDIR,x
        and #$7F
        sta ROOTDIR,x
        cmp #'/'
        bne @g1
@g3:    stx ROOTDIR
        jmp @cmp
@dev:   ; sem prefixo: raiz do volume de onde o programa foi carregado
        lda BOOTUNIT
        sta ONL_UNIT
        jsr MLI
        .byte $C5
        .word ONL_P
        bcc @d1
        jmp FATAL
@d1:    lda ONLBUF
        and #$0F
        bne @d2
        lda ONLBUF+1
        jmp FATAL
@d2:    lda #<DSTVOL
        sta PTR
        lda #>DSTVOL
        sta PTR+1
        ldx #0
        jsr COPYNAME
        jsr MKDSTDIR            ; DSTDIR = "/VOL/"
        ldx DSTDIR
@d3:    lda DSTDIR,x
        sta ROOTDIR,x
        sta SRCDIR,x
        dex
        bpl @d3
@cmp:   ldx ROOTDIR             ; SAMEDIR = (SRCDIR == ROOTDIR)
        lda #0
        sta SAMEDIR
        cpx SRCDIR
        bne @cx
@c1:    lda ROOTDIR,x
        cmp SRCDIR,x
        bne @cx
        dex
        bne @c1
        inc SAMEDIR
@cx:    rts

; MKDSTDIR: DSTDIR = "/" + DSTVOL + "/"
MKDSTDIR:
        lda #'/'
        sta DSTDIR+1
        ldx #0
@m1:    cpx DSTVOL
        beq @m2
        lda DSTVOL+1,x
        sta DSTDIR+2,x
        inx
        bne @m1
@m2:    lda #'/'
        sta DSTDIR+2,x
        inx
        inx
        stx DSTDIR
        rts

; INTBOOT: copia o bootblock embutido para SRCBLK
INTBOOT:
        ldx #0
@i1:    lda BOOTINT,x
        sta SRCBLK,x
        lda BOOTINT+256,x
        sta SRCBLK+256,x
        inx
        bne @i1
        rts

; PRBBSRC: mostra de onde vem o bootblock em uso
PRBBSRC:
        jsr PRINTI
        .byte "BOOTBLOCK EM USO: ",0
        lda BBSRC
        beq @p0
        cmp #1
        beq @p1
        jsr PRINTI
        .byte "CAPTURADO",CR,0
        rts
@p1:    jsr PRINTI
        .byte "ARQUIVO BOOTBLOCK",CR,0
        rts
@p0:    jsr PRINTI
        .byte "PADRAO (INTERNO)",CR,0
        rts

; VALIDBB: A = pagina de um bloco de 512 bytes.
; C=1 se for bootblock ProDOS: 1o byte $01 e contem "PRODOS".
VALIDBB:
        sta PTR+1
        lda #0
        sta PTR
        ldy #0
        lda (PTR),y
        cmp #$01
        bne @no
        lda #2
        sta VCNT
@lp:    sty TMP
        ldx #0
@ch:    lda (PTR),y
        cmp PNAME,x
        bne @nx
        iny
        inx
        cpx #6
        bne @ch
        sec
        rts
@nx:    ldy TMP
        iny
        bne @lp
        inc PTR+1
        dec VCNT
        bne @lp
@no:    clc
        rts

; =====================================================================
;  LOADFILE: X = indice. Procura o arquivo na pasta do programa e
;  depois na raiz do volume dele; le para a memoria.
; =====================================================================
LOADFILE:
        stx FIDX
        lda #0
        sta F_HAVE,x
        sta F_ROOT,x
        jsr PRINTI
        .byte "  ",0
        jsr PRFNAME
        jsr PRINTI
        .byte ": ",0
        lda #<SRCDIR
        sta PTR
        lda #>SRCDIR
        sta PTR+1
        jsr FNPTR2
        jsr CATPATH
        jsr GFIPATH
        bcc @lfound
        cmp #$46
        beq @l0
        cmp #$44
        beq @l0
        jmp @lerr
@l0:    lda SAMEDIR             ; tenta a raiz do volume
        bne @lnf
        lda #<ROOTDIR
        sta PTR
        lda #>ROOTDIR
        sta PTR+1
        jsr FNPTR2
        jsr CATPATH
        jsr GFIPATH
        bcc @lroot
        cmp #$46
        beq @lnf
        cmp #$44
        beq @lnf
        jmp @lerr
@lnf:   jsr PRINTI
        .byte "NAO ENCONTRADO",CR,0
        rts
@lroot: ldx FIDX
        lda #1
        sta F_ROOT,x
        bne @l1
@lfound:
        lda SAMEDIR
        ldx FIDX
        sta F_ROOT,x
@l1:    lda GFI_STYPE
        cmp #$04                ; 1..3 = arquivo comum
        bcc @l2
        lda #$4A
        jmp @lerr
@l2:    ldx FIDX
        lda GFI_ACC
        sta F_ACC,x
        lda GFI_TYPE
        sta F_TYPE,x
        lda GFI_AUX
        sta F_AUXL,x
        lda GFI_AUX+1
        sta F_AUXH,x
        lda GFI_MDATE
        sta F_MDL,x
        lda GFI_MDATE+1
        sta F_MDH,x
        lda GFI_MTIME
        sta F_MTL,x
        lda GFI_MTIME+1
        sta F_MTH,x
        lda GFI_CDATE
        sta F_CDL,x
        lda GFI_CDATE+1
        sta F_CDH,x
        lda GFI_CTIME
        sta F_CTL,x
        lda GFI_CTIME+1
        sta F_CTH,x

        jsr OPENPATH
        bcc @l3
        jmp @lerr
@l3:    lda REF
        sta EOF_REF
        jsr MLI                 ; GET_EOF
        .byte $D1
        .word EOF_P
        bcc :+
        jmp @lerrc
:
        lda EOF+2
        beq :+
        jmp @lbig
:
        ldx FIDX
        lda EOF+1
        cmp F_MAXP,x
        bcc :+
        jmp @lbig
:
        lda REF
        sta RW_REF
        lda #0
        sta RW_BUF
        lda F_BUFP,x
        sta RW_BUF+1
        lda EOF
        sta RW_REQ
        lda EOF+1
        sta RW_REQ+1
        lda #0
        sta RW_TRANS
        sta RW_TRANS+1
        ora RW_REQ
        ora RW_REQ+1
        beq @l4                 ; arquivo vazio: nada a ler
        lda FIDX                ; so o BOOTBLOCK e lido agora; os outros
        cmp #IX_BOOT            ; so tem o tamanho anotado (lidos na hora)
        beq @lrd
        lda EOF
        sta RW_TRANS
        lda EOF+1
        sta RW_TRANS+1
        jmp @l4
@lrd:   jsr MLI                 ; READ
        .byte $CA
        .word RW_P
        bcs @lerrc
@l4:    ldx FIDX
        lda RW_TRANS
        sta F_LENL,x
        sta NUM
        lda RW_TRANS+1
        sta F_LENH,x
        sta NUM+1
        jsr CLOSEREF
        ldx FIDX
        lda #1
        sta F_HAVE,x
        jsr PRPATH
        jmp CROUT
@lbig:  lda #ERR_BIG
@lerrc: pha
        jsr CLOSEREF
        pla
@lerr:  jsr PRERR
        rts

; =====================================================================
;  COPYONE: X = indice. Copia o arquivo para a raiz do destino.
; =====================================================================
COPYONE:
        stx FIDX
        lda F_HAVE,x
        bne @c1
        rts
@c1:    jsr PRINTI
        .byte "COPIANDO ",0
        jsr PRFNAME
        jsr PRINTI
        .byte "...",CR,0
        ldx FIDX
        lda F_ROOT,x            ; veio da raiz do proprio destino?
        and DSTORIG
        beq @c2
        jsr PRINTI
        .byte "  E O PROPRIO ARQUIVO DE ORIGEM.",CR,0
        rts
@c2:    jmp SAVEFILE

; =====================================================================
;  SAVEFILE: FIDX = indice, SAVEDIR = pasta destino ("/VOL/.../").
;  Grava o arquivo da memoria.
; =====================================================================
SAVEFILE:
        lda SAVEDIR
        sta PTR
        lda SAVEDIR+1
        sta PTR+1
        jsr FNPTR2
        jsr CATPATH
        jsr GFIPATH             ; ja existe?
        bcs @snew
        jsr PRINTI
        .byte "  ",0
        jsr PRPATH
        jsr PRINTI
        .byte " JA EXISTE.",CR,"  SUBSTITUIR",0
        jsr YESNO
        bcs @s0
        rts
@s0:    lda #$C3                ; destrava (SET_FILE_INFO usa os mesmos
        sta GFI_ACC             ; 15 primeiros bytes do GET_FILE_INFO)
        lda #$07
        sta GFI_P
        jsr MLI
        .byte $C3
        .word GFI_P
        JCS @serr
        jsr MLI                 ; DESTROY
        .byte $C1
        .word DS_P
        JCS @serr
        jmp @screate
@snew:  cmp #$46
        beq @screate
        jmp @serr

@screate:
        ldx FIDX
        lda #$C3
        sta CR_ACC
        lda F_TYPE,x
        sta CR_TYPE
        lda F_AUXL,x
        sta CR_AUX
        lda F_AUXH,x
        sta CR_AUX+1
        lda #$01
        sta CR_STYPE
        lda F_CDL,x
        sta CR_CDATE
        lda F_CDH,x
        sta CR_CDATE+1
        lda F_CTL,x
        sta CR_CTIME
        lda F_CTH,x
        sta CR_CTIME+1
        jsr MLI                 ; CREATE
        .byte $C0
        .word CR_P
        JCS @serr
        jsr OPENPATH
        JCS @serr
        ldx FIDX
        lda REF
        sta RW_REF
        lda #0
        sta RW_BUF
        lda F_BUFP,x
        sta RW_BUF+1
        lda F_LENL,x
        sta RW_REQ
        lda F_LENH,x
        sta RW_REQ+1
        ora RW_REQ
        beq @s1                 ; vazio
        jsr MLI                 ; WRITE
        .byte $CB
        .word RW_P
        JCS @swerr
@s1:    jsr CLOSEREF
        JCS @serr
        ldx FIDX                ; atributos e data originais
        lda F_ACC,x
        sta SFI_ACC
        lda F_TYPE,x
        sta SFI_TYPE
        lda F_AUXL,x
        sta SFI_AUX
        lda F_AUXH,x
        sta SFI_AUX+1
        lda F_MDL,x
        sta SFI_MDATE
        lda F_MDH,x
        sta SFI_MDATE+1
        lda F_MTL,x
        sta SFI_MTIME
        lda F_MTH,x
        sta SFI_MTIME+1
        ora SFI_MTIME
        ora SFI_MDATE
        ora SFI_MDATE+1
        beq @s2                 ; sem data original: fica a da criacao
        jsr MLI                 ; SET_FILE_INFO
        .byte $C3
        .word SFI_P
        JCS @serr
        jmp @s3
@s2:    lda F_ACC,x             ; so o acesso: le a data que o ProDOS
        pha                     ; gravou e reaplica junto
        jsr GFIPATH
        pla
        sta GFI_ACC
        lda #$07
        sta GFI_P
        jsr MLI
        .byte $C3
        .word GFI_P
        JCS @serr
@s3:    jsr PRINTI
        .byte "  ",0
        jsr PRPATH
        jsr PRINTI
        .byte " GRAVADO.",CR,0
        rts
@swerr: pha                     ; erro na escrita: fecha e apaga o resto
        jsr CLOSEREF
        jsr MLI
        .byte $C1
        .word DS_P
        pla
@serr:  jsr PRERR
        rts

; =====================================================================
;  Rotinas auxiliares de arquivo
; =====================================================================
GFIPATH:
        lda #$0A
        sta GFI_P
        jsr MLI                 ; GET_FILE_INFO em PATH
        .byte $C4
        .word GFI_P
        rts

OPENPATH:
        jsr MLI
        .byte $C8
        .word OPEN_P
        bcs @o1
        lda OPEN_REF
        sta REF
@o1:    rts

CLOSEREF:
        lda REF
        sta CL_REF
        jsr MLI
        .byte $CC
        .word CL_P
        rts

; FNPTR2: PTR2 = nome (com tamanho) do arquivo FIDX
FNPTR2: ldx FIDX
        lda FN_LO,x
        sta PTR2
        lda FN_HI,x
        sta PTR2+1
        rts

; CATPATH: PATH = (PTR) + (PTR2)   (strings com tamanho)
CATPATH:
        ldx #0
        ldy #0
        lda (PTR),y
        sta TMP
        beq @c2
@c1:    iny
        inx
        lda (PTR),y
        sta PATH,x
        cpy TMP
        bne @c1
@c2:    ldy #0
        lda (PTR2),y
        sta TMP
@c3:    iny
        inx
        lda (PTR2),y
        sta PATH,x
        cpy TMP
        bne @c3
        stx PATH
        rts

; COPYNAME: copia nome da entrada ON_LINE (offset X) para (PTR)
COPYNAME:
        lda ONLBUF,x
        and #$0F
        ldy #0
        sta (PTR),y
        sta TMP
@cn:    inx
        iny
        lda ONLBUF,x
        sta (PTR),y
        cpy TMP
        bne @cn
        rts

; ISORIG: entrada ON_LINE (offset X) e o volume do programa? C=1 se sim
; (compara o nome com ROOTDIR = "/NOME/")
ISORIG: lda ONLBUF,x
        and #$0F
        clc
        adc #2
        cmp ROOTDIR
        bne @no
        ldy #2
@ib:    inx
        lda ONLBUF,x
        cmp ROOTDIR,y
        bne @no
        iny
        cpy ROOTDIR
        bne @ib
        sec
        rts
@no:    clc
        rts

; =====================================================================
;  Rotinas de tela/teclado
; =====================================================================

; PRINTI: imprime a string ASCII (terminada em 0) logo apos o JSR.
; Preserva X e Y.
PRINTI: stx PSX
        sty PSY
        pla
        sta SPTR
        pla
        sta SPTR+1
        ldy #0
@p1:    inc SPTR
        bne @p2
        inc SPTR+1
@p2:    lda (SPTR),y
        beq @p3
        ora #$80
        jsr COUT
        jmp @p1
@p3:    lda SPTR+1
        pha
        lda SPTR
        pha
        ldx PSX
        ldy PSY
        rts

; PRSTR: imprime string ASCII terminada em 0 apontada por PTR
PRSTR:  ldy #0
@ps:    lda (PTR),y
        beq @px
        ora #$80
        jsr COUT
        iny
        bne @ps
@px:    rts

; PRLSTR: imprime string com tamanho apontada por PTR
PRLSTR: ldy #0
        lda (PTR),y
        beq @lx
        sta TMP
@ll:    iny
        lda (PTR),y
        ora #$80
        jsr COUT
        cpy TMP
        bne @ll
@lx:    rts

; PRPATH: imprime PATH
PRPATH: lda #<PATH
        sta PTR
        lda #>PATH
        sta PTR+1
        jmp PRLSTR

; PRFNAME: imprime o nome do arquivo FIDX
PRFNAME:
        jsr FNPTR2
        lda PTR2
        sta PTR
        lda PTR2+1
        sta PTR+1
        jmp PRLSTR

; PRONL: imprime o nome da entrada ON_LINE no offset X
PRONL:  lda ONLBUF,x
        and #$0F
        beq @ox
        sta TMP
        ldy #0
@ol:    inx
        lda ONLBUF,x
        ora #$80
        jsr COUT
        iny
        cpy TMP
        bne @ol
@ox:    rts

; PRUNIT: A = unidade (DSSS0000) -> "S6,D1"
PRUNIT: pha
        lda #'S'|$80
        jsr COUT
        pla
        pha
        lsr
        lsr
        lsr
        lsr
        and #$07
        ora #$B0
        jsr COUT
        lda #','|$80
        jsr COUT
        lda #'D'|$80
        jsr COUT
        pla
        asl                     ; bit 7 -> carry
        lda #'1'|$80
        adc #0
        jmp COUT

; PRKEY: A = indice 0..15 -> imprime tecla '1'..'9','A'..'G'
PRKEY:  cmp #9
        bcs @k1
        adc #'1'|$80
        jmp COUT
@k1:    sbc #9                  ; carry ja esta 1
        clc
        adc #'A'|$80
        jmp COUT

; KEYIDX: A = tecla -> A = indice, C=0 se valida
KEYIDX: cmp #'1'|$80
        bcc @kbad
        cmp #('9'|$80)+1
        bcs @k2
        sbc #('1'|$80)-1        ; carry=0 aqui -> subtrai '1'
        clc
        rts
@k2:    cmp #'A'|$80
        bcc @kbad
        cmp #('G'|$80)+1
        bcs @kbad
        sbc #'A'|$80            ; carry=0 -> subtrai 'A'+1
        clc
        adc #10                 ; 'A' -> 9
        clc
        rts
@kbad:  sec
        rts

; =====================================================================
;  MODO DE TESTE PELA SERIAL (Super Serial no slot 1 + loader v2 em $0300)
;  So liga se o loader v2 estiver residente: "AT" em $0303 e JMP em $0308.
;  - teclas tambem pela serial (o KSW passa a ser SERKEY: vale para o
;    GETKEY e para a entrada de linha do Monitor);
;  - $1C (^\) volta ao loader ($0308); $1E manda a tela ('S' + 2 x 1024);
;  - TMARK manda $11 + letra nas fases da gravacao (o PC mede o tempo);
;  - Ctrl-Reset cai no loader.
; =====================================================================
TMINIT: lda #0
        sta TESTM
        lda $0303
        cmp #'A'
        bne @x
        lda $0304
        cmp #'T'
        bne @x
        lda $0308
        cmp #$4C
        bne @x
        inc TESTM
        lda #<SERKEY
        sta KSWL
        lda #>SERKEY
        sta KSWL+1
        lda #$08                ; reset -> $0308 (comandos do loader)
        sta $03F2
        lda #$03
        sta $03F3
        eor #$A5
        sta $03F4
@x:     rts

; SERKEY: tecla do teclado ou da serial (chamado pelo RDKEY via KSW)
SERKEY: sta SAVCH               ; caractere sob o cursor
@w:     lda KBD
        bmi @kb
        lda SSCSTAT
        and #$08                ; chegou byte?
        beq @w
        lda SSCDATA
        and #$7F
        cmp #$1C
        bne @s1
        bit $C082               ; ROM ligada, volta ao loader
        jmp $0308
@s1:    cmp #$1E
        bne @s2
        jsr DUMP
        jmp @w
@s2:    ora #$80
        bne @k
@kb:    sta KBDSTRB
@k:     pha
        ldy CH
        lda SAVCH
        sta (BASL),y            ; tira o cursor
        pla
        rts

; DUMP: 'S' + tela de texto ($0400-$07FF) duas vezes (formato do atpg_host)
DUMP:   lda #'S'
        jsr SSEND
        jsr @pg
@pg:    lda #0
        sta CPTR
        lda #4
        sta CPTR+1
        ldy #0
@l:     lda (CPTR),y
        jsr SSEND
        iny
        bne @l
        inc CPTR+1
        lda CPTR+1
        cmp #8
        bne @l
        rts

; TMARK: no modo de teste, manda $11 + A pela serial
TMARK:  ldx TESTM
        beq @x
        pha
        lda #$11
        jsr SSEND
        pla
        jsr SSEND
@x:     rts

SSEND:  pha
@w:     lda SSCSTAT
        and #$10
        beq @w
        pla
        sta SSCDATA
        rts

; GETKEY: le tecla, minusculas viram maiusculas
GETKEY: jsr RDKEY
        cmp #$E0
        bcc @g1
        and #$DF
@g1:    rts

; YESNO: imprime " (S/N)? " e espera. C=1 se SIM
YESNO:  jsr PRINTI
        .byte " (S/N)? ",0
@y0:    jsr GETKEY
        cmp #'S'|$80
        beq @ys
        cmp #'Y'|$80
        beq @ys
        cmp #'N'|$80
        beq @yn
        cmp #KESC
        beq @yn
        jsr BELL
        jmp @y0
@ys:    jsr PRINTI
        .byte "SIM",CR,0
        sec
        rts
@yn:    jsr PRINTI
        .byte "NAO",CR,0
        clc
        rts

; PRDEC: imprime NUM (16 bits) em decimal
PRDEC:  lda #0
        pha                     ; sentinela
@dv:    lda #0
        sta REM
        ldy #16
@ds:    asl NUM
        rol NUM+1
        rol REM
        lda REM
        sec
        sbc #10
        bcc @dn
        sta REM
        inc NUM
@dn:    dey
        bne @ds
        lda REM
        ora #$B0
        pha
        lda NUM
        ora NUM+1
        bne @dv
@dp:    pla
        beq @dx
        jsr COUT
        jmp @dp
@dx:    rts

; PRERR: A = codigo de erro -> "  ERRO $xx: mensagem"
PRERR:  sta ERRCODE
        jsr PRINTI
        .byte "  ERRO $",0
        lda ERRCODE
        jsr PRBYTE
        ldx #0
@e1:    lda ERR_COD,x
        beq @e3
        cmp ERRCODE
        beq @e2
        inx
        bne @e1
@e2:    lda ERR_LO,x
        sta PTR
        lda ERR_HI,x
        sta PTR+1
        jsr PRINTI
        .byte ": ",0
        jsr PRSTR
@e3:    jmp CROUT

; =====================================================================
;  Dados
; =====================================================================
VALNAME:
        lda LINELEN
        beq @bad
        cmp VMAX
        beq @v0
        bcs @bad
@v0:    ldy #0
        sta (PTR),y
        ldx #0
@vl:    lda INBUF,x
        and #$7F
        cmp #'a'
        bcc @v1
        cmp #'z'+1
        bcs @v1
        and #$DF                ; minuscula -> maiuscula
@v1:    sta TMP
        cmp #'A'
        bcc @nl
        cmp #'Z'+1
        bcc @ok                 ; letra
@nl:    cpx #0
        beq @bad                ; 1o caractere tem de ser letra
        cmp #'.'
        beq @ok
        cmp #'0'
        bcc @bad
        cmp #'9'+1
        bcs @bad
@ok:    txa
        tay
        iny
        lda TMP
        sta (PTR),y
        inx
        cpx LINELEN
        bne @vl
        sec
        rts
@bad:   clc
        rts

; ---------------------------------------------------------------------
;  WRBLK: grava 512 bytes de RW_BUF no bloco WBLK da imagem
;  (ordem ProDOS: posicao = bloco*512 + IOFF; ordem DOS: duas metades
;   nos setores DOS correspondentes da trilha)
; ---------------------------------------------------------------------
BOOTUNIT: .byte 0
DSTUNIT:  .byte 0
DSTORIG:  .byte 0         ; 1 = destino e o volume do programa
DSTVOL:   .res 16
SAMEDIR:  .byte 0         ; 1 = programa esta na raiz do volume
BBSRC:    .byte 0         ; 0 = interno, 1 = arquivo, 2 = capturado
SAVEDIR:  .word 0
NVOL:     .byte 0
MODE:     .byte 0         ; 1 = bootblock, 2 = arquivos, 3 = capturar
SEL:      .byte 0
XSAVE:    .byte 0
FIDX:     .byte 0
REF:      .byte 0
REM:      .byte 0
VCNT:     .byte 0
ERRCODE:  .byte 0
PSX:      .byte 0
PSY:      .byte 0
VOFF:     .res 16
VUNIT:    .res 16

PNAME:    .byte "PRODOS"

; tabelas por arquivo (0 = PRODOS, 1 = BASIC.SYSTEM, 2 = BOOTBLOCK,
; 3 = QUIT.SYSTEM)
FN_LO:    .byte <FN_PRODOS, <FN_BASIC, <FN_BOOT, <FN_QUIT
FN_HI:    .byte >FN_PRODOS, >FN_BASIC, >FN_BOOT, >FN_QUIT
F_BUFP:   .byte FBUFP, FBUFP, >SRCBLK, FBUFP   ; pagina inicial do buffer
F_MAXP:   .byte FMAXP, FMAXP, $03, FMAXP       ; tamanho maximo em paginas
F_HAVE:   .res 4
F_ROOT:   .res 4          ; 1 = veio da raiz do volume do programa
F_ACC:    .res 4
F_TYPE:   .res 4
F_AUXL:   .res 4
F_AUXH:   .res 4
F_MDL:    .res 4
F_MDH:    .res 4
F_MTL:    .res 4
F_MTH:    .res 4
F_CDL:    .res 4
F_CDH:    .res 4
F_CTL:    .res 4
F_CTH:    .res 4
F_LENL:   .res 4
F_LENH:   .res 4

FN_PRODOS: .byte 6, "PRODOS"
FN_BASIC:  .byte 12, "BASIC.SYSTEM"
FN_BOOT:   .byte 9, "BOOTBLOCK"
FN_QUIT:   .byte 11, "QUIT.SYSTEM"

; ---- criacao de imagens ----------------------------------------------
ITYPE:    .byte 0
IFMT:     .byte 0         ; 0 = .PO, 1 = .DSK (ordem DOS), 2 = .2MG
IBLKS:    .word 0
IOFF:     .byte 0
LINELEN:  .byte 0
VMAX:     .byte 0
NAMEBUF:  .res 16
FNIMG:    .res 16
IVOL:     .res 16
LAUNCH:   .byte 0         ; IX_BASIC, IX_QUIT ou $FF (so PRODOS)
CNT:      .word 0
WB:       .byte 0
CB:       .word 0
IMGPATH:  .res 66

; ---- alvo ---------------------------------------------------------------
TKIND:    .byte 0         ; 0 = volume, 1 = arquivo de imagem
TUNIT:    .byte 0
TREF:     .byte 0
TFMT:     .byte 0         ; 0 = ordem ProDOS, 1 = ordem DOS
TOFFL:    .byte 0         ; inicio dos dados no arquivo (2IMG)
TOFFH:    .byte 0
TBLKS:    .word 0         ; blocos que o arquivo comporta
TOT:      .word 0         ; blocos do volume
TVOL:     .res 16
TPATH:    .res 66
BLK:      .word 0
BUF:      .word 0
HALF:     .byte 0
TT:       .byte 0
DS:       .byte 0

; ---- sistema de arquivos ------------------------------------------------
BMPTR:    .word 0
BMIDX:    .byte $FF
BMDIRTY:  .byte 0
ALLOC:    .word 0
B:        .word 0
NEWB:     .word 0
FREE:     .word 0
DB:       .word 0
DI:       .byte 0
DFIRST:   .byte 0
FRFOUND:  .byte 0
FRBLK:    .word 0
FRDI:     .byte 0
NFREE:    .byte 0
FSYS:     .res 16
DERR:     .byte 0
DEBLK:    .word 0
DST:      .byte 0
DKEY:     .word 0
DPTR:     .word 0
MI:       .byte 0
MJ:       .byte 0
TMP2:     .byte 0
TMPL:     .byte 0
TMPH:     .byte 0
ND:       .byte 0
IBI:      .byte 0
DBLK:     .word 0
WKEY:     .word 0
WST:      .byte 0
WUSED:    .byte 0
ASKQ:     .byte 0
SL_IX:    .res 2
SL_ST:    .res 2
NSL:      .byte 0
SK:       .byte 0
REP:      .word 0
NEEDB:    .word 0
NEEDE:    .byte 0
AVAIL:    .word 0
VERS:     .res 13
NULLN:    .byte 0
TESTM:    .byte 0         ; 1 = modo de teste pela serial
SAVCH:    .byte 0
CTRK:     .word $FFFF     ; trilha no cache ($FFFF = nenhuma)
CDIRTY:   .byte 0
CWANT:    .byte 0
CT:       .word 0
CN:       .word 0
SWB:      .word 0         ; SWAPNAME: entradas trocadas
SWO:      .word 0
SWE:      .res 39
SWB1:     .word 0
SWO1:     .word 0
SWE1:     .res 39
SWN:      .res 16
SWN2:     .res 16
NSYS:     .byte 0
BCLR:     .byte 0         ; navegador: 1 = limpar a tela no proximo desenho
REPB:     .word 0         ; CREATE: blocos do arquivo que sera substituido
EXISTS:   .byte 0
NEEDC:    .word 0

; ---- navegador ----------------------------------------------------------
BMODE:    .byte 0
BLEVEL:   .byte 0
CUR:      .byte 0
TOPI:     .byte 0
NENT:     .byte 0
BUNIT:    .byte 0
BREF:     .byte 0
UTMP:     .byte 0
LIDX:     .byte 0
LCNT:     .byte 0
BPATH:    .res 66

ITY_FMT:  .byte 0, 1, 2, 0, 2
ITY_BLKL: .byte <280, <280, <280, <1600, <1600
ITY_BLKH: .byte >280, >280, >280, >1600, >1600
ITY_EXTN: .byte 3, 4, 4, 3, 4               ; tamanho da extensao
ITY_EXTO: .byte 0, 4, 9, 0, 9               ; posicao em EXTS
EXTS:     .byte ".PO",0, ".DSK",0, ".2MG",0
IT_TYPE:  .byte $06, $06, $E0               ; BIN, BIN, $E0/$0130 (2IMG)
IT_AUXL:  .byte $00, $00, $30
IT_AUXH:  .byte $00, $00, $01
PO2DO:    .byte 0,14,13,12,11,10,9,8,7,6,5,4,3,2,1,15
BITM:     .byte $80,$40,$20,$10,$08,$04,$02,$01
LMASK:    .byte $00,$80,$C0,$E0,$F0,$F8,$FC,$FE
POP4:     .byte 0,1,1,2,1,2,2,3,1,2,2,3,2,3,3,4
EOFL:     .byte <(4+0*39),<(4+1*39),<(4+2*39),<(4+3*39),<(4+4*39),<(4+5*39),<(4+6*39)
          .byte <(4+7*39),<(4+8*39),<(4+9*39),<(4+10*39),<(4+11*39),<(4+12*39)
EOFH:     .byte >(4+0*39),>(4+1*39),>(4+2*39),>(4+3*39),>(4+4*39),>(4+5*39),>(4+6*39)
          .byte >(4+7*39),>(4+8*39),>(4+9*39),>(4+10*39),>(4+11*39),>(4+12*39)

HDR2MG:   .byte "2IMG", "PBT!"
          .word 64, 1                       ; tam. cabecalho, versao
          .dword 1                          ; formato: ordem ProDOS
          .dword 0                          ; flags
          .dword 0                          ; blocos (preenchido)
          .dword 64                         ; inicio dos dados
          .dword 0                          ; tamanho dos dados (preenchido)
          .res 32                           ; comentario/criador/reservado

MK_P:     .byte 2                           ; SET_MARK
MK_REF:   .byte 0
MK_POS:   .res 3


; ---- listas de parametros do MLI ------------------------------------
PFX_P:    .byte 1
          .word SRCDIR

ONL_P:    .byte 2
ONL_UNIT: .byte 0
          .word ONLBUF

RB_P:     .byte 3               ; READ_BLOCK / WRITE_BLOCK
RB_UNIT:  .byte 0
RB_BUF:   .word 0
RB_BLK:   .word 0               ; sempre bloco 0

GFI_P:    .byte $0A
          .word PATH
GFI_ACC:  .byte 0
GFI_TYPE: .byte 0
GFI_AUX:  .word 0
GFI_STYPE:.byte 0
GFI_BLKS: .word 0
GFI_MDATE:.word 0
GFI_MTIME:.word 0
GFI_CDATE:.word 0
GFI_CTIME:.word 0

CR_P:     .byte 7
          .word PATH
CR_ACC:   .byte 0
CR_TYPE:  .byte 0
CR_AUX:   .word 0
CR_STYPE: .byte 0
CR_CDATE: .word 0
CR_CTIME: .word 0

SFI_P:    .byte 7
          .word PATH
SFI_ACC:  .byte 0
SFI_TYPE: .byte 0
SFI_AUX:  .word 0
          .res 3
SFI_MDATE:.word 0
SFI_MTIME:.word 0

OPEN_P:   .byte 3
          .word PATH
          .word IOBUF
OPEN_REF: .byte 0

OPEN2_P:  .byte 3                           ; buffer 2 (origem, pastas)
          .word PATH
          .word IOBUF2
OPEN2_REF:.byte 0

EOF_P:    .byte 2
EOF_REF:  .byte 0
EOF:      .res 3

RW_P:     .byte 4
RW_REF:   .byte 0
RW_BUF:   .word 0
RW_REQ:   .word 0
RW_TRANS: .word 0

CL_P:     .byte 1
CL_REF:   .byte 0

DS_P:     .byte 1
          .word PATH

QUIT_P:   .byte 4, 0
          .word 0
          .byte 0
          .word 0

; ---- mensagens de erro ----------------------------------------------
ERR_COD:  .byte $27,$28,$2B,$2F,$40,$44,$45,$46,$47,$48,$49,$4A,$4E,$52,$56,$57
          .byte ERR_BIG, ERR_BOOT, ERR_FMT, ERR_NIB, ERR_ESP, $4C, ERR_NB0, 0
ERR_LO:   .byte <E27,<E28,<E2B,<E2F,<E40,<E44,<E45,<E46,<E47,<E48,<E49,<E4A,<E4E,<E52,<E56,<E57
          .byte <EBIG,<EBOOT,<EFMT,<ENIB,<EESP,<E4C,<ENB0
ERR_HI:   .byte >E27,>E28,>E2B,>E2F,>E40,>E44,>E45,>E46,>E47,>E48,>E49,>E4A,>E4E,>E52,>E56,>E57
          .byte >EBIG,>EBOOT,>EFMT,>ENIB,>EESP,>E4C,>ENB0

E27:  .byte "ERRO DE E/S",0
E28:  .byte "SEM DISPOSITIVO",0
E2B:  .byte "PROTEGIDO CONTRA GRAVACAO",0
E2F:  .byte "DISPOSITIVO OFF-LINE",0
E40:  .byte "NOME INVALIDO",0
E44:  .byte "CAMINHO NAO ENCONTRADO",0
E45:  .byte "VOLUME NAO ENCONTRADO",0
E46:  .byte "ARQUIVO NAO ENCONTRADO",0
E47:  .byte "NOME DUPLICADO",0
E48:  .byte "DISCO CHEIO",0
E49:  .byte "DIRETORIO CHEIO",0
E4A:  .byte "FORMATO INCOMPATIVEL",0
E4E:  .byte "ACESSO NEGADO (TRAVADO)",0
E52:  .byte "NAO E DISCO PRODOS",0
E56:  .byte "BUFFER INVALIDO",0
E57:  .byte "VOLUME DUPLICADO",0
EBIG: .byte "ARQUIVO GRANDE DEMAIS",0
EBOOT:.byte "BLOCO 0 NAO E BOOT PRODOS",0
EFMT: .byte "FORMATO NAO SUPORTADO",0
ENIB: .byte "IMAGEM .NIB NAO E SUPORTADA",0
EESP: .byte "ESPACO INSUFICIENTE NO ALVO",0
E4C:  .byte "FIM DO ARQUIVO",0
ENB0: .byte "BLOCO 0 NAO FICA GRAVADO",0

; ---- bootblock embutido (bloco 0 de um disco ProDOS 8 V1.9) ---------
BOOTINT:  .incbin "bootblock.bin", 0, 512
