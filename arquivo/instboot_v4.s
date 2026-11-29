; =====================================================================
;  INSTBOOT.SYSTEM  v4
;  Utilitario ProDOS 8: torna bootavel um disco ProDOS que nao e.
;
;  Menu principal; em todas as opcoes o programa lista os drives
;  (volumes ProDOS on-line) e pede o destino:
;    1) INSTALAR BOOTBLOCK: grava o codigo de boot (bloco 0, os 2
;       setores de boot) no disco destino.
;    2) COPIAR ARQUIVOS DE SISTEMA: copia PRODOS e BASIC.SYSTEM para a
;       raiz do disco destino (pergunta antes de substituir).
;    3) CAPTURAR BOOTBLOCK: le o bloco 0 de um drive e salva no arquivo
;       BOOTBLOCK, na pasta do programa (passa a ser o bootblock usado).
;    4) CRIAR IMAGEM DE DISCO VAZIA: cria no drive escolhido um arquivo de
;       imagem (.PO/.DSK/.2MG, 140K ou 800K) ja formatado em ProDOS.
;    5) CRIAR IMAGEM DE DISCO BOOTAVEL: idem, com o bootblock em uso,
;       o PRODOS e o BASIC.SYSTEM ou o QUIT.SYSTEM (Bitsy Bye).
;
;  De onde vem o bootblock (por ordem de prioridade):
;    - arquivo BOOTBLOCK (512 bytes) na pasta do programa;
;    - copia embutida no programa (bootblock.bin, do ProDOS 8 V1.9).
;  Os dois sao validados: 1o byte $01 e o texto "PRODOS" no bloco
;  (o bloco 0 gravado por formatadores como o AppleCommander tambem
;  comeca com $01, mas so mostra uma mensagem e nao carrega o PRODOS).
;
;  PRODOS, BASIC.SYSTEM e QUIT.SYSTEM sao procurados na pasta do programa
;  (prefixo atual) e, se nao estiverem la, na raiz do volume do programa.
;  O programa roda de qualquer volume (disquete, 800K, 32 MB...) e de
;  qualquer subdiretorio.
;
;  Tudo e lido para a memoria no inicio: da para trocar o disco no
;  mesmo drive e teclar R para reler a lista.
;
;  Montagem (cc65):
;    ca65 instboot_v4.s -o instboot_v4.o -l instboot_v4.lst
;    ld65 -C instboot.cfg instboot_v4.o -o INSTBOOT.SYSTEM -m instboot_v4.map
;  (bootblock.bin precisa estar na mesma pasta do fonte)
;  Tipo de arquivo ProDOS: SYS ($FF), aux $2000.
;
;  Mapa de memoria:
;    $0800-$0BFF  buffer de E/S do ProDOS (OPEN)
;    $0C00-$0DFF  bootblock em uso
;    $0E00-$0FFF  bloco 0 do drive escolhido
;    $1000-$10FF  buffer do ON_LINE
;    $1100-$114F  pasta do programa (prefixo)
;    $1150-$1167  raiz do volume do programa
;    $1168-$117F  raiz do destino
;    $1180-$11FF  pathname montado
;    $1200-$13FF  arquivo QUIT.SYSTEM   (ate 512 bytes)
;    $1400-$15FF  bloco de trabalho A (diretorio/bitmap da imagem nova)
;    $1600-$17FF  bloco de trabalho B (dados)
;    $1800-$19FF  bloco indice
;    $1A00-$1BFF  bloco de zeros
;    $2000-$3FFF  este programa
;    $4000-$8FFF  arquivo PRODOS        (ate 20 KB)
;    $9000-$BEFF  arquivo BASIC.SYSTEM  (ate 11,75 KB)
; =====================================================================

        .setcpu "6502"

; desvio longo se carry=1
.macro JCS dest
        bcc :+
        jmp dest
:
.endmacro

; ---- ProDOS ----------------------------------------------------------
MLI      = $BF00
DEVNUM   = $BF30          ; ultimo dispositivo usado (= o do SYS)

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

; ---- pagina zero (livres sob ProDOS sem Applesoft) -------------------
PTR      = $06            ; ponteiro generico (2)
PTR2     = $08            ; ponteiro generico (2)
NUM      = $EB            ; numero p/ impressao decimal (2)
TMP      = $ED
SPTR     = $EE            ; ponteiro do PRINTI (2)

; ---- buffers ---------------------------------------------------------
IOBUF    = $0800
SRCBLK   = $0C00
DSTBLK   = $0E00
ONLBUF   = $1000
SRCDIR   = $1100          ; "/VOL/DIR/"  (com tamanho)
ROOTDIR  = $1150          ; "/VOL/"
DSTDIR   = $1168          ; "/VOL/"
PATH     = $1180
QBUF     = $1200          ; QUIT.SYSTEM
BLKA     = $1400
BLKB     = $1600
IDXBUF   = $1800
ZEROBUF  = $1A00
INBUF    = $0200          ; linha digitada (GETLN)
GETLN1   = $FD6F          ; le linha sem mostrar prompt

CR       = $0D
KESC     = $9B            ; ESC como vem do RDKEY

; indices de arquivo
IX_PRODOS = 0
IX_BASIC  = 1
IX_BOOT   = 2
IX_QUIT   = 3

; codigos de erro proprios
ERR_BIG  = $F0
ERR_BOOT = $F1

        .segment "CODE"

; =====================================================================
START:  cld
        ldx #$FF
        txs
        jsr SETNORM
        jsr INIT
        jsr SETVID
        jsr SETKBD
        sta $C00C               ; IIe: desliga 80 colunas
        sta $C00E               ; IIe: desliga ALTCHAR
        sta $C000               ; IIe: desliga 80STORE
        jsr HOME

        lda DEVNUM
        and #$F0
        sta BOOTUNIT

        jsr PRINTI
        .byte "INSTBOOT V4 - TORNA BOOTAVEL UM DISCO",CR
        .byte "PRODOS (BOOTBLOCK, PRODOS, BASIC.SYSTEM)",CR
        .byte "----------------------------------------",CR,0

        jsr GETDIRS             ; SRCDIR, ROOTDIR, SAMEDIR

        jsr PRINTI
        .byte "PASTA DO PROGRAMA: ",0
        lda #<SRCDIR
        sta PTR
        lda #>SRCDIR
        sta PTR+1
        jsr PRLSTR
        jsr CROUT

        ; ---- bootblock: interno, ou arquivo BOOTBLOCK ----------------
        jsr INTBOOT             ; copia o interno para SRCBLK
        ldx #IX_BOOT
        jsr LOADFILE
        lda F_HAVE+IX_BOOT
        beq @bint
        lda F_LENH+IX_BOOT      ; precisa ter 512 bytes...
        cmp #2
        bne @bbad
        lda F_LENL+IX_BOOT
        bne @bbad
        lda #>SRCBLK            ; ...e ser boot ProDOS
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

        ; ---- carrega PRODOS e BASIC.SYSTEM na memoria ---------------
        ldx #IX_PRODOS
        jsr LOADFILE
        ldx #IX_BASIC
        jsr LOADFILE
        ldx #IX_QUIT
        jsr LOADFILE

; =====================================================================
;  Menu principal
; =====================================================================
MAIN:   jsr PRINTI
        .byte CR,"==== MENU PRINCIPAL ====",CR
        .byte "  1) INSTALAR BOOTBLOCK",CR
        .byte "  2) COPIAR ARQUIVOS DE SISTEMA",CR
        .byte "     (PRODOS E BASIC.SYSTEM)",CR
        .byte "  3) CAPTURAR BOOTBLOCK DE UM DRIVE",CR
        .byte "  4) CRIAR IMAGEM DE DISCO VAZIA",CR
        .byte "  5) CRIAR IMAGEM DE DISCO BOOTAVEL",CR
        .byte "  ESC) SAIR",CR,0
        jsr PRBBSRC
        jsr PRINTI
        .byte "OPCAO: ",0
@mk:    jsr GETKEY
        cmp #KESC
        bne @m1
        jmp QUITPGM
@m1:    cmp #'1'|$80
        bcc @mbad
        cmp #('5'|$80)+1
        bcs @mbad
        jsr COUT
        and #$07                ; '1'->1 ... '5'->5
        sta MODE
        cmp #4
        bcc @m2
        jmp IMGTYPE
@m2:    cmp #2
        bne MENU
        lda F_HAVE+IX_PRODOS    ; opcao 2: ha algo para copiar?
        ora F_HAVE+IX_BASIC
        bne MENU
        jsr CROUT
        jsr PRINTI
        .byte "NENHUM ARQUIVO DE SISTEMA ENCONTRADO.",CR,0
        jmp MAIN
@mbad:  jsr BELL
        jmp @mk

; =====================================================================
;  Lista de drives (volumes ProDOS on-line) e escolha
; =====================================================================
MENU:   jsr CROUT
        jsr CROUT
        lda MODE
        cmp #2
        beq @t2
        cmp #3
        beq @t3
        cmp #4
        bcs @t5
        jsr PRINTI
        .byte "INSTALAR BOOTBLOCK EM QUAL DRIVE?",CR,0
        jmp @t4
@t5:    jsr PRINTI
        .byte "CRIAR A IMAGEM EM QUAL DRIVE?",CR,0
        jmp @t4
@t2:    jsr PRINTI
        .byte "COPIAR ARQUIVOS PARA QUAL DRIVE?",CR,0
        jmp @t4
@t3:    jsr PRINTI
        .byte "CAPTURAR O BOOTBLOCK DE QUAL DRIVE?",CR,0
@t4:    lda #0
        sta ONL_UNIT            ; 0 = todos
        jsr MLI
        .byte $C5
        .word ONL_P
        bcc @m0
        jsr PRERR
        jmp ASK
@m0:    lda #0
        sta NVOL
        ldx #0
@mloop: lda ONLBUF,x
        beq @mdone
        and #$0F
        beq @mnext              ; entrada de erro (disco nao-ProDOS etc.)
        ldy NVOL
        cpy #16
        bcs @mdone
        txa
        sta VOFF,y
        lda ONLBUF,x
        and #$F0
        sta VUNIT,y
        stx XSAVE
        jsr PRINTI
        .byte "  ",0
        lda NVOL
        jsr PRKEY
        jsr PRINTI
        .byte ") ",0
        ldy NVOL
        lda VUNIT,y
        jsr PRUNIT
        jsr PRINTI
        .byte " /",0
        ldx XSAVE
        jsr PRONL
        ldx XSAVE
        jsr ISORIG
        bcc @mnb
        jsr PRINTI
        .byte " (PROGRAMA)",0
@mnb:   jsr CROUT
        inc NVOL
        ldx XSAVE
@mnext: txa
        clc
        adc #16
        tax
        bne @mloop
@mdone: lda NVOL
        bne ASK
        jsr PRINTI
        .byte "  (NENHUM)",CR,0

ASK:    jsr PRINTI
        .byte CR,"DRIVE (ESC=VOLTAR, R=RELER): ",0
@ak:    jsr GETKEY
        cmp #KESC
        bne @a1
        jsr CROUT
        jmp MAIN
@a1:    cmp #'R'|$80
        bne @a2
        jsr COUT
        jmp MENU
@a2:    sta TMP
        jsr KEYIDX
        bcs @abad
        cmp NVOL
        bcs @abad
        sta SEL
        lda TMP
        jsr COUT
        jsr CROUT
        jmp DOSEL
@abad:  jsr BELL
        jmp @ak

; =====================================================================
;  Drive escolhido
; =====================================================================
DOSEL:  ldy SEL
        lda VUNIT,y
        sta DSTUNIT
        ldx VOFF,y
        jsr ISORIG
        lda #0
        rol                     ; C -> bit 0
        sta DSTORIG
        ldy SEL
        ldx VOFF,y
        lda #<DSTVOL
        sta PTR
        lda #>DSTVOL
        sta PTR+1
        jsr COPYNAME
        jsr MKDSTDIR

        jsr CROUT
        jsr PRINTI
        .byte "DRIVE: ",0
        lda DSTUNIT
        jsr PRUNIT
        jsr PRINTI
        .byte " ",0
        lda #<DSTDIR
        sta PTR
        lda #>DSTDIR
        sta PTR+1
        jsr PRLSTR
        jsr CROUT

        ; ---- le o bloco 0 do drive (todas as opcoes) ----------------
        lda DSTUNIT
        sta RB_UNIT
        lda #<DSTBLK
        sta RB_BUF
        lda #>DSTBLK
        sta RB_BUF+1
        jsr MLI
        .byte $80
        .word RB_P
        bcc @d2
        jsr PRERR
        jmp NEXT
@d2:    lda MODE
        cmp #4
        bcc @d2a
        jmp CREATE
@d2a:   cmp #2
        bne @d3
        jmp FILES
@d3:    cmp #3
        bne BOOTOPT
        jmp CAPTURE

; ---- opcao 1: instalar bootblock ------------------------------------
BOOTOPT:
        lda #>DSTBLK
        jsr VALIDBB
        bcc @nob
        ldx #0                  ; ja tem boot: compara com o em uso
@cmp:   lda SRCBLK,x
        cmp DSTBLK,x
        bne @dif
        lda SRCBLK+256,x
        cmp DSTBLK+256,x
        bne @dif
        inx
        bne @cmp
        jsr PRINTI
        .byte "O BOOTBLOCK JA E IGUAL AO EM USO.",CR,0
        jmp NEXT
@dif:   jsr PRINTI
        .byte "JA TEM BOOTBLOCK PRODOS (DIFERENTE).",CR
        .byte "SUBSTITUIR",0
        jmp @askw
@nob:   lda DSTBLK
        cmp #$01
        bne @nob2
        jsr PRINTI
        .byte "O BLOCO 0 NAO E BOOT PRODOS (EX.: SO",CR
        .byte "MENSAGEM DO FORMATADOR).",CR,0
@nob2:  jsr PRINTI
        .byte "GRAVAR O BOOTBLOCK",0
@askw:  jsr YESNO
        bcs @wr
        jmp NEXT
@wr:    lda DSTUNIT             ; grava o bloco 0
        sta RB_UNIT
        lda #<SRCBLK
        sta RB_BUF
        lda #>SRCBLK
        sta RB_BUF+1
        jsr MLI
        .byte $81
        .word RB_P
        bcc @w1
        jsr PRERR
        jmp NEXT
@w1:    jsr PRINTI
        .byte "  BOOTBLOCK GRAVADO.",CR,0
        lda #<DSTDIR            ; avisa se falta o PRODOS no destino
        sta PTR
        lda #>DSTDIR
        sta PTR+1
        lda #<FN_PRODOS
        sta PTR2
        lda #>FN_PRODOS
        sta PTR2+1
        jsr CATPATH
        jsr GFIPATH
        bcs @w2
        jmp NEXT
@w2:
        jsr PRINTI
        .byte "OBS: FALTA O ARQUIVO PRODOS NA RAIZ",CR
        .byte "     (USE A OPCAO 2).",CR,0
        jmp NEXT

; ---- opcao 2: copiar arquivos de sistema ----------------------------
FILES:  lda #<DSTDIR
        sta SAVEDIR
        lda #>DSTDIR
        sta SAVEDIR+1
        ldx #IX_PRODOS
        jsr COPYONE
        ldx #IX_BASIC
        jsr COPYONE
        lda #>DSTBLK            ; avisa se ainda falta o bootblock
        jsr VALIDBB
        bcc @f1
        jmp NEXT
@f1:
        jsr PRINTI
        .byte "OBS: ESTE DISCO AINDA NAO TEM BOOTBLOCK",CR
        .byte "     (USE A OPCAO 1).",CR,0
        jmp NEXT

; ---- opcao 3: capturar bootblock de um drive ------------------------
CAPTURE:
        lda #>DSTBLK
        jsr VALIDBB
        bcs @c1
        lda #ERR_BOOT
        jsr PRERR
        jmp NEXT
@c1:    jsr PRINTI
        .byte "BOOTBLOCK PRODOS ENCONTRADO.",CR
        .byte "USAR ESTE E SALVAR EM ARQUIVO",0
        jsr YESNO
        bcs @c2
        jmp NEXT
@c2:    ldx #0                  ; passa a ser o bootblock em uso
@cp:    lda DSTBLK,x
        sta SRCBLK,x
        lda DSTBLK+256,x
        sta SRCBLK+256,x
        inx
        bne @cp
        lda #2
        sta BBSRC
        ldx #IX_BOOT            ; atributos do arquivo BOOTBLOCK
        lda #$C3
        sta F_ACC,x
        lda #$06                ; BIN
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

NEXT:   jmp MAIN

; =====================================================================
;  Opcoes 4 e 5: criar imagem de disco (arquivo) vazia ou bootavel
; =====================================================================
IMGTYPE:
        lda MODE
        cmp #5
        beq @it00
        jmp @it1
@it00:
        lda F_HAVE+IX_PRODOS
        bne @it0
        jsr CROUT
        jsr PRINTI
        .byte "SEM O ARQUIVO PRODOS NAO DA PARA CRIAR",CR
        .byte "IMAGEM BOOTAVEL.",CR,0
        jmp MAIN
@it0:   lda F_HAVE+IX_BASIC
        ora F_HAVE+IX_QUIT
        bne @it1
        jsr CROUT
        jsr PRINTI
        .byte "FALTA O BASIC.SYSTEM OU O QUIT.SYSTEM",CR
        .byte "PARA A IMAGEM BOOTAVEL.",CR,0
        jmp MAIN
@it1:   jsr CROUT
        jsr CROUT
        jsr PRINTI
        .byte "TIPO DE IMAGEM:",CR
        .byte "  1) .PO   140K  5,25 (ORDEM PRODOS)",CR
        .byte "  2) .DSK  140K  5,25 (ORDEM DOS)",CR
        .byte "  3) .2MG  140K  5,25",CR
        .byte "  4) .PO   800K  3,5",CR
        .byte "  5) .2MG  800K  3,5",CR
        .byte "TIPO (ESC=VOLTAR): ",0
@ik:    jsr GETKEY
        cmp #KESC
        bne @ik1
        jsr CROUT
        jmp MAIN
@ik1:   cmp #'1'|$80
        bcc @ibad
        cmp #('5'|$80)+1
        bcs @ibad
        jsr COUT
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
        bne @ik2
        lda #64
        sta IOFF
@ik2:   jmp MENU
@ibad:  jsr BELL
        jmp @ik

; ---------------------------------------------------------------------
;  CREATE: drive escolhido (DSTDIR); pede nomes e cria a imagem
; ---------------------------------------------------------------------
CREATE:
@cn:    jsr PRINTI
        .byte "NOME DO ARQUIVO, SEM EXTENSAO",CR
        .byte "(ENTER = CANCELA): ",0
        jsr GETLN1
        stx LINELEN
        cpx #0
        bne @cn1
        jmp MAIN
@cn1:   ldx ITYPE
        lda #15
        sec
        sbc ITY_EXTN,x
        sta VMAX
        lda #<NAMEBUF
        sta PTR
        lda #>NAMEBUF
        sta PTR+1
        jsr VALNAME
        bcs @cn2
        jsr PRINTI
        .byte "NOME INVALIDO: ATE ",0
        lda VMAX
        sta NUM
        lda #0
        sta NUM+1
        jsr PRDEC
        jsr PRINTI
        .byte " LETRAS, DIGITOS",CR
        .byte "OU PONTO, COMECANDO COM LETRA.",CR,0
        jmp @cn
@cn2:   ; FNIMG = NAMEBUF + extensao
        ldy #0
        lda NAMEBUF
        sta TMP
@cn3:   cpy TMP
        beq @cn4
        lda NAMEBUF+1,y
        sta FNIMG+1,y
        iny
        bne @cn3
@cn4:   ldx ITYPE
        lda ITY_EXTO,x          ; offset da extensao em EXTS
        tax
@cn5:   lda EXTS,x
        beq @cn6
        sta FNIMG+1,y
        inx
        iny
        bne @cn5
@cn6:   sty FNIMG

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
        ldx NAMEBUF             ; ENTER: usa o nome do arquivo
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
@cfj:   jmp @cf
@cl0:   lda #IX_BASIC
        sta LAUNCH
        lda F_HAVE+IX_BASIC
        bne @cl1
        jmp @lq0
@cl1:   lda F_HAVE+IX_QUIT
        beq @cfj
        jsr PRINTI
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
        jsr CROUT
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

        ; ---- confirma ----
@cf:    lda #<DSTDIR
        sta PTR
        lda #>DSTDIR
        sta PTR+1
        lda #<FNIMG
        sta PTR2
        lda #>FNIMG
        sta PTR2+1
        jsr CATPATH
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
        .byte CR,"  BOOTAVEL: PRODOS + ",0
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
@ex:    jsr GFIPATH
        bcs @ex1
        jsr PRINTI
        .byte "  O ARQUIVO JA EXISTE. SUBSTITUIR",0
        jsr YESNO
        bcs @ex0
        jmp MAIN
@ex0:   lda #$C3
        sta GFI_ACC
        lda #$07
        sta GFI_P
        jsr MLI                 ; SET_FILE_INFO (destrava)
        .byte $C3
        .word GFI_P
        JCS CERR0
        jsr MLI                 ; DESTROY
        .byte $C1
        .word DS_P
        JCS CERR0
        jmp @cr
@ex1:   cmp #$46
        beq @cr
        jmp CERR0

        ; ---- cria e abre ----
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
        jsr OPENPATH
        JCS CERRD
        lda REF
        sta RW_REF
        sta MK_REF

        ; ---- cabecalho 2IMG ----
        lda IFMT
        cmp #2
        bne @z0
        lda IBLKS
        sta HDR2MG+20
        lda IBLKS+1
        sta HDR2MG+21
        lda #0
        sta HDR2MG+28
        lda IBLKS               ; tamanho = blocos * 512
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

        ; ---- preenche com zeros ----
@z0:    jsr PRINTI
        .byte "GRAVANDO",0
        ldy #0
        tya
@z1:    sta ZEROBUF,y
        sta ZEROBUF+256,y
        iny
        bne @z1
        lda #<ZEROBUF
        sta RW_BUF
        lda #>ZEROBUF
        sta RW_BUF+1
        lda #0
        sta RW_REQ
        lda #2
        sta RW_REQ+1
        lda IBLKS
        sta CNT
        lda IBLKS+1
        sta CNT+1
@zl:    jsr MLI                 ; WRITE 512 zeros
        .byte $CB
        .word RW_P
        JCS CERRC
        lda CNT
        and #$3F
        bne @z2
        lda #'.'|$80
        jsr COUT
@z2:    lda CNT
        bne @z3
        dec CNT+1
@z3:    dec CNT
        lda CNT
        ora CNT+1
        bne @zl
        jsr CROUT

        ; ---- arquivos (bootavel) ----
        lda #7
        sta NEXTB
        lda #0
        sta NEXTB+1
        sta NF
        lda MODE
        cmp #5
        bne @mt
        ldx #IX_PRODOS
        jsr PUTFILE
        JCS CERRC
        ldx LAUNCH
        jsr PUTFILE
        JCS CERRC

        ; ---- bootblock (bloco 0) ----
@mt:    lda #0
        sta WBLK
        sta WBLK+1
        lda #<SRCBLK
        sta RW_BUF
        lda #>SRCBLK
        sta RW_BUF+1
        jsr WRBLK
        JCS CERRC

        ; ---- diretorio raiz: blocos 2 a 5 ----
        lda #2
        sta WBLK
@dl:    jsr CLRA
        lda WBLK
        cmp #2
        beq @dp
        sec
        sbc #1
        sta BLKA                ; bloco anterior
@dp:    lda WBLK
        cmp #5
        beq @dn
        clc
        adc #1
        sta BLKA+2              ; bloco seguinte
@dn:    lda WBLK
        cmp #2
        bne @dw
        jsr DIRHDR
@dw:    lda #<BLKA
        sta RW_BUF
        lda #>BLKA
        sta RW_BUF+1
        jsr WRBLK
        JCS CERRC
        inc WBLK
        lda WBLK
        cmp #6
        bne @dl

        ; ---- bitmap (bloco 6): livres de NEXTB ate o fim ----
        jsr CLRA
        lda NEXTB
        sta CB
        lda NEXTB+1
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
        sta WBLK
        lda #0
        sta WBLK+1
        lda #<BLKA
        sta RW_BUF
        lda #>BLKA
        sta RW_BUF+1
        jsr WRBLK
        JCS CERRC

        jsr CLOSEREF
        JCS CERR0
        jsr PRINTI
        .byte "IMAGEM CRIADA: ",0
        jsr PRPATH
        jsr CROUT
        lda MODE
        cmp #5
        beq @ok5
        jsr PRINTI
        .byte "(VAZIA: TEM O BOOTBLOCK, MAS SEM O",CR
        .byte " PRODOS NAO DA BOOT)",CR,0
        jmp NEXT
@ok5:   jsr PRINTI
        .byte "(BOOTAVEL)",CR,0
        jmp NEXT

; erros da criacao: C = fecha e apaga; D = apaga; 0 = so mostra
CERRC:  pha
        jsr CLOSEREF
        pla
CERRD:  pha
        jsr MLI                 ; DESTROY do arquivo incompleto
        .byte $C1
        .word DS_P
        pla
CERR0:  jsr PRERR
        jmp NEXT

; ---------------------------------------------------------------------
;  VALNAME: valida a linha digitada (INBUF, LINELEN) como nome ProDOS
;  de ate VMAX caracteres; grava em (PTR) com tamanho. C=1 se valido.
; ---------------------------------------------------------------------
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
WRBLK:  lda IFMT
        cmp #1
        beq @do
        lda IOFF
        sta MK_POS
        lda WBLK
        asl
        sta MK_POS+1
        lda WBLK+1
        rol
        sta MK_POS+2
        jsr SETMARK
        bcs @x
        lda #0
        sta RW_REQ
        lda #2
        sta RW_REQ+1
        jmp WRITEIT
@do:    lda #0
        sta HALF
@h:     lda WBLK+1              ; t = bloco / 8
        lsr
        lda WBLK
        ror
        lsr
        lsr
        sta TT
        lda WBLK
        and #7
        asl
        ora HALF
        tay
        lda PO2DO,y
        sta DS
        lda #0
        sta MK_POS
        lda TT
        asl
        asl
        asl
        asl
        ora DS
        sta MK_POS+1
        lda TT
        lsr
        lsr
        lsr
        lsr
        sta MK_POS+2
        jsr SETMARK
        bcs @x
        lda #0
        sta RW_REQ
        lda #1
        sta RW_REQ+1
        jsr WRITEIT
        bcs @x
        inc RW_BUF+1
        inc HALF
        lda HALF
        cmp #2
        bne @h
        dec RW_BUF+1
        dec RW_BUF+1
        clc
@x:     rts

WRITEIT:
        jsr MLI
        .byte $CB
        .word RW_P
        rts

SETMARK:
        jsr MLI
        .byte $CE
        .word MK_P
        rts

; CLRA: zera BLKA (512 bytes)
CLRA:   lda #0
        tay
@c:     sta BLKA,y
        sta BLKA+256,y
        iny
        bne @c
        rts

; ---------------------------------------------------------------------
;  PUTFILE: X = indice do arquivo (na memoria). Grava os dados a partir
;  do bloco NEXTB (seedling ou sapling) e anota para o diretorio.
; ---------------------------------------------------------------------
PUTFILE:
        stx FIDX
        ldy NF
        txa
        sta PF_IX,y
        lda F_LENL,x            ; ND = (tamanho + 511) / 512
        clc
        adc #$FF
        lda F_LENH,x
        adc #$01
        ror
        bne @p0
        lda #1                  ; arquivo vazio: 1 bloco
@p0:    sta ND
        cmp #2
        bcs @sap
        ; seedling
        ldy NF
        lda #1
        sta PF_ST,y
        sta PF_USED,y
        lda NEXTB
        sta PF_KEYL,y
        sta DBLK
        lda NEXTB+1
        sta PF_KEYH,y
        sta DBLK+1
        lda #0
        sta IBI
        jsr WRDATA
        bcc @ps1
        rts
@ps1:   jsr INCNB
        jmp @pok
@sap:   ldy NF
        lda #2
        sta PF_ST,y
        lda ND
        clc
        adc #1
        sta PF_USED,y
        lda NEXTB
        sta PF_KEYL,y
        sta IXB
        lda NEXTB+1
        sta PF_KEYH,y
        sta IXB+1
        jsr INCNB
        ldy #0                  ; zera o bloco indice
        tya
@pz:    sta IDXBUF,y
        sta IDXBUF+256,y
        iny
        bne @pz
        sta IBI
@pl:    ldy IBI
        lda NEXTB
        sta IDXBUF,y
        sta DBLK
        lda NEXTB+1
        sta IDXBUF+256,y
        sta DBLK+1
        jsr WRDATA
        bcc @pl1
        rts
@pl1:   jsr INCNB
        inc IBI
        lda IBI
        cmp ND
        bne @pl
        lda IXB                 ; grava o bloco indice
        sta WBLK
        lda IXB+1
        sta WBLK+1
        lda #<IDXBUF
        sta RW_BUF
        lda #>IDXBUF
        sta RW_BUF+1
        jsr WRBLK
        bcs @px
@pok:   inc NF
        clc
@px:    rts

INCNB:  inc NEXTB
        bne @i
        inc NEXTB+1
@i:     rts

; WRDATA: copia o bloco IBI do arquivo FIDX (memoria) para BLKB,
; zerando o que passa do fim do arquivo, e grava no bloco DBLK.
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
        lda IBI                 ; resto = tamanho - IBI*512 (byte alto)
        asl
        sta TMP
        lda F_LENH,x
        sec
        sbc TMP
        cmp #2
        bcs @w
        cmp #1
        beq @h1
        ldy F_LENL,x            ; resto < 256: zera do resto em diante
        lda #0
@z1:    sta BLKB,y
        iny
        bne @z1
@z2:    sta BLKB+256,y
        iny
        bne @z2
        beq @w
@h1:    ldy F_LENL,x            ; 256 <= resto < 512
        lda #0
@z3:    sta BLKB+256,y
        iny
        bne @z3
@w:     lda DBLK
        sta WBLK
        lda DBLK+1
        sta WBLK+1
        lda #<BLKB
        sta RW_BUF
        lda #>BLKB
        sta RW_BUF+1
        jmp WRBLK

; ---------------------------------------------------------------------
;  DIRHDR: cabecalho do volume e entradas dos arquivos em BLKA (bloco 2)
; ---------------------------------------------------------------------
DIRHDR: lda IVOL
        ora #$F0
        sta BLKA+4
        ldy IVOL
@n:     lda IVOL,y
        sta BLKA+4,y
        dey
        bne @n
        ldy #3                  ; data/hora de criacao (relogio do ProDOS)
@d:     lda $BF90,y
        sta BLKA+$1C,y
        dey
        bpl @d
        lda #$C3
        sta BLKA+$22
        lda #$27
        sta BLKA+$23
        lda #$0D
        sta BLKA+$24
        lda NF
        sta BLKA+$25
        lda #6
        sta BLKA+$27
        lda IBLKS
        sta BLKA+$29
        lda IBLKS+1
        sta BLKA+$2A
        lda #0
        sta FCNT
@e:     lda FCNT
        cmp NF
        bne @e0
        rts
@e0:    tay                     ; PTR = BLKA + 4 + (FCNT+1)*39
        lda EOFFS,y
        clc
        adc #<BLKA
        sta PTR
        lda #>BLKA
        adc #0
        sta PTR+1
        ldx PF_IX,y
        stx FIDX
        jsr FNPTR2              ; PTR2 = nome
        ldy #0
        lda (PTR2),y
        sta TMP
        ldx FCNT
        lda PF_ST,x
        asl
        asl
        asl
        asl
        ora TMP
        sta (PTR),y
@nm:    iny
        lda (PTR2),y
        sta (PTR),y
        cpy TMP
        bne @nm
        ldx FCNT
        ldy #$11
        lda PF_KEYL,x
        sta (PTR),y
        iny
        lda PF_KEYH,x
        sta (PTR),y
        iny
        lda PF_USED,x
        sta (PTR),y
        iny
        lda #0
        sta (PTR),y
        ldx FIDX
        ldy #$10
        lda F_TYPE,x
        sta (PTR),y
        ldy #$15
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
        ldy #$25
        lda #2                  ; bloco chave do diretorio
        sta (PTR),y
        inc FCNT
        jmp @e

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
        .byte "INTERNO (PRODOS 8)",CR,0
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
        bcs @lerrc
        lda EOF+2
        bne @lbig
        ldx FIDX
        lda EOF+1
        cmp F_MAXP,x
        bcs @lbig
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
        jsr MLI                 ; READ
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
        jsr PRINTI
        .byte " (",0
        jsr PRDEC
        jsr PRINTI
        .byte " BYTES)",CR,0
        rts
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
F_BUFP:   .byte $40, $90, >SRCBLK, >QBUF   ; pagina inicial do buffer
F_MAXP:   .byte $50, $2F, $03, $02         ; tamanho maximo em paginas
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

; ---- criacao de imagens (v4) -----------------------------------------
ITYPE:    .byte 0         ; 0..4 (menu de tipos)
IFMT:     .byte 0         ; 0 = .PO, 1 = .DSK (ordem DOS), 2 = .2MG
IBLKS:    .word 0         ; blocos do volume
IOFF:     .byte 0         ; inicio dos dados no arquivo (64 no .2MG)
LINELEN:  .byte 0
VMAX:     .byte 0
NAMEBUF:  .res 16
FNIMG:    .res 16
IVOL:     .res 16
LAUNCH:   .byte 0
CNT:      .word 0
NEXTB:    .word 0
NF:       .byte 0
WBLK:     .word 0
HALF:     .byte 0
TT:       .byte 0
DS:       .byte 0
CB:       .word 0
TMPL:     .byte 0
TMPH:     .byte 0
ND:       .byte 0
IBI:      .byte 0
IXB:      .word 0
DBLK:     .word 0
FCNT:     .byte 0
PF_IX:    .res 2
PF_ST:    .res 2
PF_USED:  .res 2
PF_KEYL:  .res 2
PF_KEYH:  .res 2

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
EOFFS:    .byte 4+39, 4+78                  ; entradas 1 e 2 do bloco 2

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
          .byte ERR_BIG, ERR_BOOT, 0
ERR_LO:   .byte <E27,<E28,<E2B,<E2F,<E40,<E44,<E45,<E46,<E47,<E48,<E49,<E4A,<E4E,<E52,<E56,<E57
          .byte <EBIG,<EBOOT
ERR_HI:   .byte >E27,>E28,>E2B,>E2F,>E40,>E44,>E45,>E46,>E47,>E48,>E49,>E4A,>E4E,>E52,>E56,>E57
          .byte >EBIG,>EBOOT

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

; ---- bootblock embutido (bloco 0 de um disco ProDOS 8 V1.9) ---------
BOOTINT:  .incbin "bootblock.bin", 0, 512
