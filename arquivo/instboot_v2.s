; =====================================================================
;  INSTBOOT.SYSTEM  v2
;  Utilitario ProDOS 8: torna bootavel um disco ProDOS que nao e.
;
;  Menu principal com duas opcoes; nas duas o programa lista os drives
;  (volumes ProDOS on-line) e pede o destino:
;    1) INSTALAR BOOTBLOCK: le o bloco 0 (os 2 setores de codigo de boot)
;       do disco de onde o proprio INSTBOOT foi carregado e grava no
;       bloco 0 do disco destino.
;    2) COPIAR ARQUIVOS DE SISTEMA: copia PRODOS e BASIC.SYSTEM da
;       origem para o destino (pergunta antes de substituir).
;
;  O codigo de boot NAO esta embutido no programa: ele e copiado do
;  disco de origem (que, por definicao, da boot). Assim o utilitario
;  serve para qualquer versao do ProDOS que voce use.
;
;  Os dois arquivos sao lidos para a memoria no inicio do programa,
;  entao da para trocar o disco no MESMO drive (uso com 1 drive so):
;  troque o disco e tecle R para reler a lista de volumes.
;
;  Montagem (cc65):
;    ca65 instboot_v2.s -o instboot_v2.o -l instboot_v2.lst
;    ld65 -C instboot.cfg instboot_v2.o -o INSTBOOT.SYSTEM
;  Tipo de arquivo ProDOS: SYS ($FF), aux $2000.
;
;  Mapa de memoria:
;    $0800-$0BFF  buffer de E/S do ProDOS (OPEN)
;    $0C00-$0DFF  bloco 0 da origem (codigo de boot)
;    $0E00-$0FFF  bloco 0 do destino (leitura para comparar)
;    $1000-$10FF  buffer do ON_LINE
;    $1100-$113F  pathname montado
;    $2000-$2FFF  este programa
;    $3000-$7FFF  arquivo PRODOS        (ate 20 KB)
;    $8000-$B7FF  arquivo BASIC.SYSTEM  (ate 14 KB)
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
DEVNUM   = $BF30          ; ultimo dispositivo usado (= o de boot do SYS)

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
PATH     = $1100

CR       = $0D
KESC     = $9B            ; ESC como vem do RDKEY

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

        lda DEVNUM              ; unidade de onde este SYS foi carregado
        and #$F0
        sta BOOTUNIT

        jsr PRINTI
        .byte "INSTBOOT V2 - TORNA BOOTAVEL UM DISCO",CR
        .byte "PRODOS (BLOCO 0 + PRODOS/BASIC.SYSTEM)",CR
        .byte "--------------------------------------",CR,0

        ; ---- nome do volume de origem --------------------------------
        lda BOOTUNIT
        sta ONL_UNIT
        jsr MLI
        .byte $C5
        .word ONL_P
        bcc @on1
        jmp FATAL
@on1:   lda ONLBUF
        and #$0F
        bne @on2
        lda ONLBUF+1
        jmp FATAL
@on2:   lda #<BOOTVOL
        sta PTR
        lda #>BOOTVOL
        sta PTR+1
        ldx #0
        jsr COPYNAME

        jsr PRINTI
        .byte "ORIGEM: ",0
        lda BOOTUNIT
        jsr PRUNIT
        jsr PRINTI
        .byte " /",0
        lda #<BOOTVOL
        sta PTR
        lda #>BOOTVOL
        sta PTR+1
        jsr PRLSTR
        jsr CROUT

        ; ---- le o bloco 0 da origem ---------------------------------
        lda BOOTUNIT
        sta RB_UNIT
        lda #<SRCBLK
        sta RB_BUF
        lda #>SRCBLK
        sta RB_BUF+1
        jsr MLI
        .byte $80
        .word RB_P
        bcc @rb1
        jmp FATAL
@rb1:   lda SRCBLK              ; boot ProDOS comeca com $01
        cmp #$01
        beq @rb2
        lda #ERR_BOOT
        jmp FATAL
@rb2:   jsr PRINTI
        .byte "  BLOCO DE BOOT: OK (512 BYTES)",CR,0

        ; ---- carrega PRODOS e BASIC.SYSTEM na memoria ---------------
        ldx #0
        jsr LOADFILE
        ldx #1
        jsr LOADFILE

; =====================================================================
;  Menu principal
; =====================================================================
MAIN:   jsr PRINTI
        .byte CR,"==== MENU PRINCIPAL ====",CR
        .byte "  1) INSTALAR BOOTBLOCK",CR
        .byte "  2) COPIAR ARQUIVOS DE SISTEMA",CR
        .byte "     (PRODOS E BASIC.SYSTEM)",CR
        .byte "  ESC) SAIR",CR
        .byte "OPCAO: ",0
@mk:    jsr GETKEY
        cmp #KESC
        bne @m1
        jmp QUITPGM
@m1:    cmp #'1'|$80
        beq @m2
        cmp #'2'|$80
        beq @m3
        jsr BELL
        jmp @mk
@m2:    jsr COUT
        lda #0
        sta MODE
        jmp MENU
@m3:    jsr COUT
        lda #1
        sta MODE
        lda F_HAVE              ; ha algo para copiar?
        ora F_HAVE+1
        bne MENU
        jsr CROUT
        jsr PRINTI
        .byte "NENHUM ARQUIVO DE SISTEMA NA ORIGEM.",CR,0
        jmp MAIN

; =====================================================================
;  Lista de drives (volumes ProDOS on-line) e escolha do destino
; =====================================================================
MENU:   jsr CROUT
        jsr CROUT
        lda MODE
        bne @t2
        jsr PRINTI
        .byte "INSTALAR BOOTBLOCK EM QUAL DRIVE?",CR,0
        jmp @t3
@t2:    jsr PRINTI
        .byte "COPIAR ARQUIVOS PARA QUAL DRIVE?",CR,0
@t3:    lda #0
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
        jsr ISBOOT
        bcc @mnb
        jsr PRINTI
        .byte " (ORIGEM)",0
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
        ldx VOFF,y
        jsr ISBOOT
        bcc @d1
        jsr PRINTI
        .byte "ESTE E O PROPRIO DISCO DE ORIGEM.",CR,0
        jmp ASK
@d1:    ldy SEL
        lda VUNIT,y
        sta DSTUNIT
        ldx VOFF,y
        lda #<DSTVOL
        sta PTR
        lda #>DSTVOL
        sta PTR+1
        jsr COPYNAME

        jsr CROUT
        jsr PRINTI
        .byte "DESTINO: ",0
        lda DSTUNIT
        jsr PRUNIT
        jsr PRINTI
        .byte " /",0
        lda #<DSTVOL
        sta PTR
        lda #>DSTVOL
        sta PTR+1
        jsr PRLSTR
        jsr CROUT

        ; ---- le o bloco 0 do destino (nas duas opcoes) --------------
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
        beq BOOTOPT
        jmp FILES

; ---- opcao 1: instalar bootblock ------------------------------------
BOOTOPT:
        lda DSTBLK
        cmp #$01
        bne @nob
        ldx #0                  ; ja tem boot: compara com a origem
@cmp:   lda SRCBLK,x
        cmp DSTBLK,x
        bne @dif
        lda SRCBLK+256,x
        cmp DSTBLK+256,x
        bne @dif
        inx
        bne @cmp
        jsr PRINTI
        .byte "O BOOTBLOCK JA E IGUAL AO DA ORIGEM.",CR,0
        jmp NEXT
@dif:   jsr PRINTI
        .byte "JA TEM BOOTBLOCK (DIFERENTE).",CR
        .byte "SUBSTITUIR",0
        jmp @askw
@nob:   jsr PRINTI
        .byte "GRAVAR O BOOTBLOCK",0
@askw:  jsr YESNO
        bcs @wr
        jmp NEXT
@wr:
        lda DSTUNIT             ; grava o bloco 0
        sta RB_UNIT
        lda #<SRCBLK
        sta RB_BUF
        lda #>SRCBLK
        sta RB_BUF+1
        jsr MLI
        .byte $81
        .word RB_P
        bcc @d3
        jsr PRERR
        jmp NEXT
@d3:    jsr PRINTI
        .byte "  BOOTBLOCK GRAVADO.",CR,0
        jmp NEXT

; ---- opcao 2: copiar arquivos de sistema ----------------------------
FILES:  ldx #0
        jsr COPYONE
        ldx #1
        jsr COPYONE
        lda DSTBLK              ; avisa se ainda falta o bootblock
        cmp #$01
        beq NEXT
        jsr PRINTI
        .byte "OBS: ESTE DISCO AINDA NAO TEM BOOTBLOCK",CR
        .byte "     (USE A OPCAO 1).",CR,0

NEXT:   jmp MAIN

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
;  LOADFILE: X = indice do arquivo (0=PRODOS, 1=BASIC.SYSTEM)
;  Le o arquivo do volume de origem para a memoria.
; =====================================================================
LOADFILE:
        stx FIDX
        lda #0
        sta F_HAVE,x
        jsr PRINTI
        .byte "  ",0
        jsr PRFNAME
        jsr PRINTI
        .byte ": ",0
        lda #<BOOTVOL
        sta PTR
        lda #>BOOTVOL
        sta PTR+1
        jsr FNPTR2
        jsr BUILDPATH
        lda #$0A
        sta GFI_P
        jsr MLI                 ; GET_FILE_INFO
        .byte $C4
        .word GFI_P
        bcc @l1
        cmp #$46
        beq @lnf
        cmp #$44
        beq @lnf
        jmp @lerr
@lnf:   jsr PRINTI
        .byte "NAO ENCONTRADO",CR,0
        rts
@l1:    lda GFI_STYPE
        cmp #$04                ; 1..3 = arquivo comum
        bcc @l2
        lda #$4A                ; "formato incompativel"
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
        jsr PRDEC
        jsr PRINTI
        .byte " BYTES",CR,0
        rts
@lbig:  lda #ERR_BIG
@lerrc: pha
        jsr CLOSEREF
        pla
@lerr:  jsr PRERR
        rts

; =====================================================================
;  COPYONE: X = indice. Copia o arquivo se ele existe na origem.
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
        jmp SAVEFILE

; =====================================================================
;  SAVEFILE: FIDX = indice. Grava o arquivo da memoria no destino.
; =====================================================================
SAVEFILE:
        lda #<DSTVOL
        sta PTR
        lda #>DSTVOL
        sta PTR+1
        jsr FNPTR2
        jsr BUILDPATH
        lda #$0A
        sta GFI_P
        jsr MLI                 ; ja existe?
        .byte $C4
        .word GFI_P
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
        jsr MLI                 ; SET_FILE_INFO
        .byte $C3
        .word SFI_P
        JCS @serr
        jsr PRINTI
        .byte "  ",0
        jsr PRPATH
        jsr PRINTI
        .byte " COPIADO.",CR,0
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

; BUILDPATH: PATH = "/" + (PTR) + "/" + (PTR2)   (strings com tamanho)
BUILDPATH:
        ldx #1
        lda #'/'
        sta PATH,x
        ldy #0
        lda (PTR),y
        sta TMP
@b1:    iny
        inx
        lda (PTR),y
        sta PATH,x
        cpy TMP
        bne @b1
        inx
        lda #'/'
        sta PATH,x
        ldy #0
        lda (PTR2),y
        sta TMP
@b2:    iny
        inx
        lda (PTR2),y
        sta PATH,x
        cpy TMP
        bne @b2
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

; ISBOOT: entrada ON_LINE (offset X) e o volume de origem? C=1 se sim
ISBOOT: lda ONLBUF,x
        and #$F0
        cmp BOOTUNIT
        bne @no
        lda ONLBUF,x
        and #$0F
        cmp BOOTVOL
        bne @no
        sta TMP
        ldy #0
@ib:    inx
        iny
        lda ONLBUF,x
        cmp BOOTVOL,y
        bne @no
        cpy TMP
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
BOOTVOL:  .res 16
DSTVOL:   .res 16
NVOL:     .byte 0
MODE:     .byte 0         ; 0 = bootblock, 1 = arquivos
SEL:      .byte 0
XSAVE:    .byte 0
FIDX:     .byte 0
REF:      .byte 0
REM:      .byte 0
ERRCODE:  .byte 0
PSX:      .byte 0
PSY:      .byte 0
VOFF:     .res 16
VUNIT:    .res 16

; tabelas por arquivo (indice 0 = PRODOS, 1 = BASIC.SYSTEM)
FN_LO:    .byte <FN_PRODOS, <FN_BASIC
FN_HI:    .byte >FN_PRODOS, >FN_BASIC
F_BUFP:   .byte $30, $80        ; pagina inicial do buffer
F_MAXP:   .byte $50, $38        ; tamanho maximo em paginas
F_HAVE:   .res 2
F_ACC:    .res 2
F_TYPE:   .res 2
F_AUXL:   .res 2
F_AUXH:   .res 2
F_MDL:    .res 2
F_MDH:    .res 2
F_MTL:    .res 2
F_MTH:    .res 2
F_CDL:    .res 2
F_CDH:    .res 2
F_CTL:    .res 2
F_CTH:    .res 2
F_LENL:   .res 2
F_LENH:   .res 2

FN_PRODOS: .byte 6, "PRODOS"
FN_BASIC:  .byte 12, "BASIC.SYSTEM"

; ---- listas de parametros do MLI ------------------------------------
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
EBOOT:.byte "BLOCO 0 DA ORIGEM NAO E BOOT PRODOS",0
