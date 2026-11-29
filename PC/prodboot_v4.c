/*
 * PRODBOOT v4 - torna bootavel uma imagem de disco ProDOS (Apple II)
 *               e cria imagens novas (vazias ou bootaveis)
 * Versao para PC (MS-DOS / Windows) do INSTBOOT.SYSTEM.  Tabajara Labs.
 *
 * Uso: PRODBOOT [opcoes] imagem
 *      PRODBOOT /C  [/T:n] [/V:nome] imagem   cria imagem vazia
 *      PRODBOOT /CB [/T:n] [/V:nome] imagem   cria imagem bootavel
 *   /T:140 /T:800 /T:32M  tamanho da imagem nova (senao pergunta)
 *   /V:nome               nome do volume da imagem nova
 *   /S  responde SIM a todas as perguntas
 *   /N  so instala o bootblock (nao pergunta sobre os arquivos)
 *   /B  faz copia de seguranca da imagem antes de alterar (.BAK)
 *   /I  so mostra informacoes, nao altera nada
 *   /Y  com /S, escolhe o Bitsy Bye em vez do BASIC.SYSTEM
 *
 * Criacao (desde a v2): o formato vem da extensao (.PO .HDV .IMG .2MG: 140K, 800K
 * ou 32 MB; .DSK .DO .NIB: 140K; .DC .DC42 .IMAGE: 800K). A imagem e
 * formatada em ProDOS (bootblock, diretorio raiz nos blocos 2-5, bitmap a
 * partir do bloco 6) e, na bootavel, recebe PRODOS + BASIC.SYSTEM ou
 * PRODOS + QUIT.SYSTEM (Bitsy Bye).
 *
 * 1) abre a imagem e reconhece o formato:
 *      .PO .HDV .IMG   ordem ProDOS (qualquer tamanho, ate 32 MB)
 *      .DSK .DO        ordem DOS 140K (o .DSK pode ser das duas ordens:
 *                      testa as duas e usa a que tem diretorio ProDOS)
 *      .2MG .2IMG      2IMG (ordem DOS, ProDOS ou nibble)
 *      .DC .DC42 .IMAGE  DiskCopy 4.2 (recalcula o checksum)
 *      .NIB            nibble 6-and-2 de 35 trilhas
 * 2) grava o bootblock (bloco 0 = 2 setores de boot)
 * 3) confere se existem PRODOS e BASIC.SYSTEM na raiz; os que faltarem,
 *    se houver espaco (blocos livres e entradas no diretorio), pergunta
 *    se deve incluir. No lugar do BASIC.SYSTEM (21 blocos) pode incluir o
 *    Bitsy Bye: o QUIT.SYSTEM (1 bloco), que chama o seletor de programas
 *    embutido no PRODOS 2.4.
 *
 * O bootblock, o PRODOS, o BASIC.SYSTEM e o QUIT.SYSTEM estao dentro do executavel
 * (embed_v4.h, gerado por gera_embed_v4.py a partir de ProDOS_2_4_3.po).
 * O bootblock e o da Apple (identico desde o ProDOS 8 1.x). O ProDOS 2.4.3,
 * o BASIC.SYSTEM 1.7 e o QUIT.SYSTEM sao da versao mantida pela comunidade
 * (John Brooks e colaboradores, github.com/ProDOS-8), derivada do ProDOS 8
 * da Apple; nao sao versoes oficiais da Apple.
 *
 * Compilacao (Open Watcom):
 *   DOS 16 bits:  wcl -bt=dos -ml -ox -fe=PRODBOOT.EXE prodboot_v4.c
 *   Win32:        wcl386 -bt=nt -l=nt -ox -fe=PRODBOTW.EXE prodboot_v4.c
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
#include <time.h>

#include "embed_v4.h"

#define VERSAO "4"

typedef unsigned char  u8;
typedef unsigned short u16;
typedef unsigned long  u32;

/* ------------------------------------------------------------------ */
/*  Formatos                                                           */
/* ------------------------------------------------------------------ */
enum { F_PO, F_DO, F_NIB };

static FILE *img;
static char  imgname[260];
static int   fmt;            /* F_PO, F_DO ou F_NIB */
static long  dataoff;        /* inicio dos dados no arquivo */
static u32   datalen;        /* tamanho dos dados */
static u16   totblocks;      /* blocos do volume */
static int   is2mg, isdc42;
static const char *fmtname = "?";

/* ProDOS logico -> DOS logico (dentro da trilha) */
static const u8 po2do[16] = {0,14,13,12,11,10,9,8,7,6,5,4,3,2,1,15};
/* ProDOS logico -> fisico */
static const u8 po2ph[16] = {0,2,4,6,8,10,12,14,1,3,5,7,9,11,13,15};

static int g_sim = 0, g_naoarq = 0, g_bak = 0, g_info = 0, g_bitsy = 0;

static void erro(const char *msg)
{
    printf("ERRO: %s\n", msg);
    if (img) fclose(img);
    exit(1);
}

static u16 rd16(const u8 *p) { return (u16)((u16)p[0] | ((u16)p[1] << 8)); }
static void wr16(u8 *p, u16 v) { p[0] = (u8)v; p[1] = (u8)(v >> 8); }
static u32 rdbe32(const u8 *p)
{ return ((u32)p[0] << 24) | ((u32)p[1] << 16) | ((u32)p[2] << 8) | p[3]; }
static void wrbe32(u8 *p, u32 v)
{ p[0] = (u8)(v >> 24); p[1] = (u8)(v >> 16); p[2] = (u8)(v >> 8); p[3] = (u8)v; }

static void fseekx(long pos)
{
    if (fseek(img, pos, SEEK_SET) != 0) erro("posicionamento na imagem");
}
static void freadx(void *b, unsigned n)
{
    if (fread(b, 1, n, img) != n) erro("leitura da imagem");
}
static void fwritex(const void *b, unsigned n)
{
    if (fwrite(b, 1, n, img) != n) erro("gravacao na imagem");
}

/* ------------------------------------------------------------------ */
/*  NIB: 35 trilhas x 6656 nibbles, setores 6-and-2                    */
/* ------------------------------------------------------------------ */
#define NIBTRK 6656
static u8  nib[NIBTRK];
static int nibtrk = -1;          /* trilha carregada */
static int nibdirty = 0;
static int nibpos[16];           /* inicio do campo de dados (fisico) */
static u8  nibsec[16][256];      /* setores decodificados (fisico) */
static int nibok[16];

static const u8 wr62[64] = {
    0x96,0x97,0x9A,0x9B,0x9D,0x9E,0x9F,0xA6,0xA7,0xAB,0xAC,0xAD,0xAE,0xAF,0xB2,0xB3,
    0xB4,0xB5,0xB6,0xB7,0xB9,0xBA,0xBB,0xBC,0xBD,0xBE,0xBF,0xCB,0xCD,0xCE,0xCF,0xD3,
    0xD6,0xD7,0xD9,0xDA,0xDB,0xDC,0xDD,0xDE,0xDF,0xE5,0xE6,0xE7,0xE9,0xEA,0xEB,0xEC,
    0xED,0xEE,0xEF,0xF2,0xF3,0xF4,0xF5,0xF6,0xF7,0xF9,0xFA,0xFB,0xFC,0xFD,0xFE,0xFF };
static u8 rd62[256];

#define NB(i) nib[(i) % NIBTRK]

static int nib_decode(int pos, u8 *out)
{
    u8 twos[86], top[256], chk = 0, v;
    int i, n = pos, tp, ts;
    for (i = 85; i >= 0; i--) {
        v = NB(n); n++;
        if (rd62[v] == 0xFF) return 0;
        twos[i] = (u8)(rd62[v] ^ chk); chk = twos[i];
    }
    for (i = 0; i < 256; i++) {
        v = NB(n); n++;
        if (rd62[v] == 0xFF) return 0;
        top[i] = (u8)(rd62[v] ^ chk); chk = top[i];
    }
    v = NB(n);
    if (rd62[v] == 0xFF || rd62[v] != chk) return 0;
    tp = 85; ts = 0;
    for (i = 0; i < 256; i++) {
        u8 b = (u8)((twos[tp] >> ts) & 3);
        out[i] = (u8)((top[i] << 2) | ((b & 1) << 1) | ((b & 2) >> 1));
        if (tp == 0) { tp = 86; ts += 2; }
        tp--;
    }
    return 1;
}

static void nib_encode(int pos, const u8 *in)
{
    u8 twos[86], chk = 0;
    int i, n = pos, tp = 85, ts = 0;
    memset(twos, 0, sizeof twos);
    for (i = 0; i < 256; i++) {
        u8 v = in[i];
        twos[tp] |= (u8)((((v & 1) << 1) | ((v & 2) >> 1)) << ts);
        if (tp == 0) { tp = 86; ts += 2; }
        tp--;
    }
    for (i = 85; i >= 0; i--) { NB(n) = wr62[twos[i] ^ chk]; n++; chk = twos[i]; }
    for (i = 0; i < 256; i++) {
        u8 t = (u8)(in[i] >> 2);
        NB(n) = wr62[t ^ chk]; n++; chk = t;
    }
    NB(n) = wr62[chk];
}

static void nib_flush(void)
{
    if (nibtrk >= 0 && nibdirty) {
        fseekx(dataoff + (long)nibtrk * NIBTRK);
        fwritex(nib, NIBTRK);
        nibdirty = 0;
    }
}

static void nib_load(int t)
{
    int i, j, s;
    if (t == nibtrk) return;
    nib_flush();
    fseekx(dataoff + (long)t * NIBTRK);
    freadx(nib, NIBTRK);
    nibtrk = t;
    for (s = 0; s < 16; s++) nibok[s] = 0;
    for (i = 0; i < NIBTRK; i++) {
        if (NB(i) == 0xD5 && NB(i + 1) == 0xAA && NB(i + 2) == 0x96) {
            u8 trk = (u8)(((NB(i + 5) << 1) | 1) & NB(i + 6));
            u8 sec = (u8)(((NB(i + 7) << 1) | 1) & NB(i + 8));
            if (trk != t || sec > 15) continue;
            for (j = i + 11; j < i + 11 + 64; j++) {
                if (NB(j) == 0xD5 && NB(j + 1) == 0xAA && NB(j + 2) == 0xAD) {
                    int p = (j + 3) % NIBTRK;
                    if (!nibok[sec] && nib_decode(p, nibsec[sec])) {
                        nibok[sec] = 1;
                        nibpos[sec] = p;
                    }
                    break;
                }
            }
        }
    }
}

/* setor fisico */
static void nib_rdsec(int t, int ph, u8 *buf)
{
    nib_load(t);
    if (!nibok[ph]) erro("setor ilegivel na imagem NIB");
    memcpy(buf, nibsec[ph], 256);
}
static void nib_wrsec(int t, int ph, const u8 *buf)
{
    nib_load(t);
    if (!nibok[ph]) erro("setor ilegivel na imagem NIB");
    memcpy(nibsec[ph], buf, 256);
    nib_encode(nibpos[ph], buf);
    nibdirty = 1;
}

/* ------------------------------------------------------------------ */
/*  Acesso a blocos de 512 bytes                                       */
/* ------------------------------------------------------------------ */
static void rdblock(u16 b, u8 *buf)
{
    if (b >= totblocks) erro("bloco fora do volume");
    if (fmt == F_PO) {
        fseekx(dataoff + (long)b * 512);
        freadx(buf, 512);
    } else {
        int t = b / 8, k;
        for (k = 0; k < 2; k++) {
            int ls = (b % 8) * 2 + k;
            if (fmt == F_DO) {
                fseekx(dataoff + (long)t * 4096 + (long)po2do[ls] * 256);
                freadx(buf + k * 256, 256);
            } else nib_rdsec(t, po2ph[ls], buf + k * 256);
        }
    }
}

static void wrblock(u16 b, const u8 *buf)
{
    if (b >= totblocks) erro("bloco fora do volume");
    if (fmt == F_PO) {
        fseekx(dataoff + (long)b * 512);
        fwritex(buf, 512);
    } else {
        int t = b / 8, k;
        for (k = 0; k < 2; k++) {
            int ls = (b % 8) * 2 + k;
            if (fmt == F_DO) {
                fseekx(dataoff + (long)t * 4096 + (long)po2do[ls] * 256);
                fwritex(buf + k * 256, 256);
            } else nib_wrsec(t, po2ph[ls], buf + k * 256);
        }
    }
}

/* ------------------------------------------------------------------ */
/*  Reconhecimento do formato                                          */
/* ------------------------------------------------------------------ */
static u8 blk[512], dirblk[512], bmblk[512];

static int vol_ok(void)
{
    /* bloco 2 deve ser a chave do diretorio raiz */
    u16 save = totblocks;
    if (totblocks < 6) return 0;
    rdblock(2, blk);
    totblocks = save;
    if (rd16(blk) != 0) return 0;
    if ((blk[4] >> 4) != 0xF || (blk[4] & 15) == 0) return 0;
    if (blk[0x23] != 0x27 || blk[0x24] != 0x0D) return 0;
    if (rd16(blk + 0x29) < 6) return 0;
    return 1;
}

static const char *ext_of(const char *n)
{
    const char *p = strrchr(n, '.');
    const char *s1 = strrchr(n, '\\'), *s2 = strrchr(n, '/');
    if (!p || (s1 && s1 > p) || (s2 && s2 > p)) return "";
    return p + 1;
}

static int ext_is(const char *e, const char *x)
{
    while (*e && *x) {
        if (toupper((u8)*e) != toupper((u8)*x)) return 0;
        e++; x++;
    }
    return *e == 0 && *x == 0;
}

static void detecta(long fsize)
{
    u8 h[84];
    const char *e = ext_of(imgname);
    int preferpo;

    dataoff = 0;
    datalen = (u32)fsize;
    fseekx(0);
    if (fsize >= 64) freadx(h, 64);

    /* ---- 2IMG ---- */
    if (fsize >= 64 && memcmp(h, "2IMG", 4) == 0) {
        u32 f = (u32)rd16(h + 12);
        u32 flags = (u32)h[16] | ((u32)h[17] << 8) | ((u32)h[18] << 16) | ((u32)h[19] << 24);
        is2mg = 1;
        dataoff = (long)((u32)h[24] | ((u32)h[25] << 8) | ((u32)h[26] << 16) | ((u32)h[27] << 24));
        datalen = (u32)h[28] | ((u32)h[29] << 8) | ((u32)h[30] << 16) | ((u32)h[31] << 24);
        if (f == 1 && datalen == 0) datalen = (u32)rd16(h + 20) * 512;
        if (flags & 0x80000000UL) erro("imagem 2IMG travada contra gravacao (flag do cabecalho)");
        if (f == 0) { fmt = F_DO; fmtname = "2IMG (ordem DOS)"; }
        else if (f == 1) { fmt = F_PO; fmtname = "2IMG (ordem ProDOS)"; }
        else if (f == 2) { fmt = F_NIB; fmtname = "2IMG (nibble)"; }
        else erro("formato 2IMG desconhecido");
    }
    /* ---- DiskCopy 4.2 ---- */
    else if (fsize > 84) {
        fseekx(0);
        freadx(h, 84);
        if (h[82] == 0x01 && h[83] == 0x00 && h[0] > 0 && h[0] < 64 &&
            rdbe32(h + 64) > 0 && (long)(84 + rdbe32(h + 64) + rdbe32(h + 68)) == fsize) {
            isdc42 = 1;
            dataoff = 84;
            datalen = rdbe32(h + 64);
            fmt = F_PO;
            fmtname = "DiskCopy 4.2";
        }
    }

    if (!is2mg && !isdc42) {
        if (fsize == 35L * NIBTRK) { fmt = F_NIB; fmtname = "NIB (nibble 6-and-2)"; }
        else if (fsize == 143360L) {
            /* 140K: ordem DOS ou ProDOS? testa as duas */
            int okpo, okdo;
            preferpo = ext_is(e, "PO");
            totblocks = 280;
            fmt = F_PO; okpo = vol_ok();
            fmt = F_DO; okdo = vol_ok();
            if (okpo && okdo) fmt = preferpo ? F_PO : F_DO;
            else if (okpo) fmt = F_PO;
            else if (okdo) fmt = F_DO;
            else erro("nao achei um volume ProDOS nesta imagem (nem ordem DOS nem ProDOS)");
            fmtname = (fmt == F_PO) ? "140K ordem ProDOS" : "140K ordem DOS";
        } else {
            if (fsize % 512 != 0) erro("tamanho de imagem nao reconhecido");
            fmt = F_PO; fmtname = "ordem ProDOS (blocos)";
        }
    }

    if (fmt == F_NIB) totblocks = 280;
    else if (fmt == F_DO) {
        if (datalen != 143360UL) erro("imagem em ordem DOS precisa ter 140K");
        totblocks = 280;
    } else totblocks = (u16)((datalen / 512) > 65535UL ? 65535U : datalen / 512);

    if (!vol_ok()) erro("a imagem nao tem um volume ProDOS valido (bloco 2)");
    rdblock(2, blk);
    if (rd16(blk + 0x29) < totblocks) totblocks = rd16(blk + 0x29);
}

/* ------------------------------------------------------------------ */
/*  DiskCopy 4.2: checksum                                             */
/* ------------------------------------------------------------------ */
static void dc42_checksum(void)
{
    u32 sum = 0, left = datalen;
    u8 h[4];
    nib_flush();
    fseekx(84);
    while (left) {
        unsigned n = left > 512 ? 512 : (unsigned)left, i;
        freadx(blk, n);
        for (i = 0; i + 1 < n; i += 2) {
            sum += ((u32)blk[i] << 8) | (u32)blk[i + 1];
            sum = (sum >> 1) | (sum << 31);
        }
        left -= n;
    }
    wrbe32(h, sum);
    fseekx(72);
    fwritex(h, 4);
}

/* ------------------------------------------------------------------ */
/*  ProDOS: bitmap, diretorio, arquivos                                */
/* ------------------------------------------------------------------ */
static u16 bmptr, nbmblocks;
static u16 bmcur = 0xFFFF;
static int bmdirty = 0;

static void bm_load(u16 i)
{
    if (bmcur == i) return;
    if (bmdirty) { wrblock((u16)(bmptr + bmcur), bmblk); bmdirty = 0; }
    rdblock((u16)(bmptr + i), bmblk);
    bmcur = i;
}
static void bm_flush(void)
{
    if (bmdirty) { wrblock((u16)(bmptr + bmcur), bmblk); bmdirty = 0; }
}
static int bm_free(u16 b)
{
    bm_load((u16)(b / 4096));
    return (bmblk[(b % 4096) / 8] >> (7 - (b % 8))) & 1;
}
static void bm_use(u16 b)
{
    bm_load((u16)(b / 4096));
    bmblk[(b % 4096) / 8] &= (u8)~(0x80 >> (b % 8));
    bmdirty = 1;
}
static u16 conta_livres(void)
{
    u16 b, n = 0;
    for (b = 0; b < totblocks; b++) if (bm_free(b)) n++;
    return n;
}
static u16 proxlivre = 0;
static u16 aloca(void)
{
    u16 b;
    for (b = proxlivre; b < totblocks; b++)
        if (bm_free(b)) { bm_use(b); proxlivre = (u16)(b + 1); return b; }
    erro("disco cheio (inesperado)");
    return 0;
}

/* entradas do diretorio raiz */
typedef struct { u16 blk; int idx; } DirPos;

static int nome_igual(const u8 *e, const char *nome)
{
    int n = e[0] & 15, i;
    if ((int)strlen(nome) != n) return 0;
    for (i = 0; i < n; i++)
        if (toupper(e[1 + i]) != toupper((u8)nome[i])) return 0;
    return 1;
}

/* procura nome; conta entradas livres; acha o 1o .SYSTEM */
static int  livres_dir;
static DirPos livre_pos[8];
static char primeiro_sys[16];

static int acha_arquivo(const char *nome)
{
    u16 b = 2;
    int first = 1, i, achou = 0, guard = 0;
    livres_dir = 0;
    primeiro_sys[0] = 0;
    while (b && guard++ < 1000) {
        rdblock(b, dirblk);
        for (i = first ? 1 : 0; i < 13; i++) {
            u8 *e = dirblk + 4 + i * 0x27;
            if ((e[0] >> 4) == 0) {
                if (livres_dir < 8) { livre_pos[livres_dir].blk = b; livre_pos[livres_dir].idx = i; }
                livres_dir++;
                continue;
            }
            if (nome && nome_igual(e, nome)) achou = 1;
            if (!primeiro_sys[0] && e[0x10] == 0xFF) {
                int n = e[0] & 15;
                if (n > 7 && memcmp(e + 1 + n - 7, ".SYSTEM", 7) == 0) {
                    memcpy(primeiro_sys, e + 1, n);
                    primeiro_sys[n] = 0;
                }
            }
        }
        first = 0;
        b = rd16(dirblk + 2);
    }
    return achou;
}

static u16 blocos_para(u32 len)
{
    u32 d = (len + 511) / 512;
    if (d == 0) d = 1;
    if (d == 1) return 1;
    if (d <= 256) return (u16)(d + 1);
    return (u16)(d + (d + 255) / 256 + 1);    /* arvore */
}

static u8 idxblk[512];
static u16 rd16x(const u8 *ix, u16 i) { return (u16)((u16)ix[i] | ((u16)ix[256 + i] << 8)); }

/* grava o arquivo e cria a entrada no diretorio raiz */
static void grava_arquivo(const char *nome, const u8 *data, u32 len,
                          const u8 *attr, DirPos pos)
{
    u32 nd = (len + 511) / 512, i;
    u16 key, used = 0;
    int st;
    u8 *e;

    if (nd == 0) nd = 1;
    if (nd == 1) {
        st = 1;
        key = aloca(); used = 1;
        memset(blk, 0, 512);
        memcpy(blk, data, (unsigned)len);
        wrblock(key, blk);
    } else if (nd <= 256) {
        st = 2;
        key = aloca(); used = 1;
        memset(idxblk, 0, 512);
        for (i = 0; i < nd; i++) {
            u16 b = aloca(); u32 off = i * 512, n = len - off;
            if (n > 512) n = 512;
            memset(blk, 0, 512);
            memcpy(blk, data + off, (unsigned)n);
            wrblock(b, blk);
            idxblk[i] = (u8)b; idxblk[256 + i] = (u8)(b >> 8);
            used++;
        }
        wrblock(key, idxblk);
    } else {
        erro("arquivo grande demais");
        return;
    }

    rdblock(pos.blk, dirblk);
    e = dirblk + 4 + pos.idx * 0x27;
    memset(e, 0, 0x27);
    e[0] = (u8)((st << 4) | strlen(nome));
    memcpy(e + 1, nome, strlen(nome));
    e[0x10] = attr[0];                       /* tipo */
    wr16(e + 0x11, key);
    wr16(e + 0x13, used);
    e[0x15] = (u8)len; e[0x16] = (u8)(len >> 8); e[0x17] = (u8)(len >> 16);
    memcpy(e + 0x18, attr + 6, 4);           /* criacao */
    e[0x1C] = attr[4];                       /* versao */
    e[0x1D] = attr[5];                       /* versao minima */
    e[0x1E] = attr[3];                       /* acesso */
    e[0x1F] = attr[1]; e[0x20] = attr[2];    /* aux */
    memcpy(e + 0x21, attr + 10, 4);          /* modificacao */
    wr16(e + 0x25, 2);                       /* bloco chave do diretorio */
    wrblock(pos.blk, dirblk);

    rdblock(2, dirblk);                      /* file_count++ */
    wr16(dirblk + 0x25, (u16)(rd16(dirblk + 0x25) + 1));
    wrblock(2, dirblk);
}

/* ------------------------------------------------------------------ */
/*  Interface                                                          */
/* ------------------------------------------------------------------ */
static int pergunta(const char *txt)
{
    char l[32];
    printf("%s (S/N)? ", txt);
    if (g_sim) { printf("S\n"); return 1; }
    fflush(stdout);
    for (;;) {
        if (!fgets(l, sizeof l, stdin)) return 0;
        if (toupper((u8)l[0]) == 'S' || toupper((u8)l[0]) == 'Y') return 1;
        if (toupper((u8)l[0]) == 'N') return 0;
        printf("Responda S ou N: ");
        fflush(stdout);
    }
}

static int bootblock_valido(const u8 *b)
{
    int i;
    if (b[0] != 1) return 0;
    for (i = 0; i + 6 <= 512; i++)
        if (memcmp(b + i, "PRODOS", 6) == 0) return 1;
    return 0;
}

/* le o arquivo PRODOS do disco e procura o texto da versao */
static void versao_prodos(char *out)
{
    u16 b = 2, key = 0, n, i;
    int first = 1, guard = 0, k, st = 0;
    out[0] = 0;
    while (b && guard++ < 1000 && !key) {
        rdblock(b, dirblk);
        for (k = first ? 1 : 0; k < 13; k++) {
            u8 *e = dirblk + 4 + k * 0x27;
            if ((e[0] >> 4) && nome_igual(e, "PRODOS")) {
                st = e[0] >> 4; key = rd16(e + 0x11); break;
            }
        }
        first = 0;
        b = rd16(dirblk + 2);
    }
    if (!key || st < 1 || st > 2) return;
    if (st == 2) rdblock(key, idxblk);
    n = (u16)(st == 1 ? 1 : 64);
    for (i = 0; i < n; i++) {
        u16 db = (u16)(st == 1 ? key : rd16x(idxblk, i));
        int j;
        if (st == 2 && db == 0) continue;
        if (db >= totblocks) break;
        rdblock(db, blk);
        for (j = 0; j < 512 - 12; j++) {
            /* "PRODOS 8 V1.9", "ProDOS 8 v2.4.3" ou "PRODOS 1.1.1" (com/sem bit 7) */
            if ((blk[j] & 0x5F) == 'P' && (blk[j + 1] & 0x5F) == 'R' && (blk[j + 2] & 0x5F) == 'O' &&
                (blk[j + 3] & 0x5F) == 'D' && (blk[j + 4] & 0x5F) == 'O' && (blk[j + 5] & 0x5F) == 'S' &&
                (blk[j + 6] & 0x7F) == ' ') {
                int p = j + 7, m = 0;
                if ((blk[p] & 0x7F) == '8' && (blk[p + 1] & 0x7F) == ' ') p += 2;
                if ((blk[p] & 0x5F) == 'V') p++;
                if (!isdigit(blk[p] & 0x7F) || (blk[p + 1] & 0x7F) != '.') continue;
                out[m++] = 'V';
                while (p < 512 && m < 12) {
                    u8 c = (u8)(blk[p] & 0x7F);
                    if (!(isdigit(c) || c == '.')) break;
                    out[m++] = (char)c; p++;
                }
                out[m] = 0;
                return;
            }
        }
    }
}

/* versao >= 2.4 ? */
static int eh_24(const char *v)
{
    int ma = 0, mi = 0;
    if (!v[0]) return 0;
    if (sscanf(v + 1, "%d.%d", &ma, &mi) < 2) return 0;
    return ma > 2 || (ma == 2 && mi >= 4);
}

static void nao_cabe(int dir)
{
    printf("\nNAO HA ESPACO SUFICIENTE para incluir os arquivos de sistema.\n");
    if (dir) printf("(o diretorio raiz do ProDOS tem tamanho fixo e esta cheio)\n");
}

/* 1 = BASIC.SYSTEM, 2 = Bitsy Bye, 3 = so PRODOS, 0 = nada
   cabe3 = -1: opcao 3 nao existe */
static int escolhe(int cabe1, int cabe2, int cabe3)
{
    char l[32];
    const char *pr = cabe3 >= 0 ? "\nEscolha (1, 2, 3 ou N): " : "\nEscolha (1, 2 ou N): ";
    if (g_sim) {
        int e = g_bitsy ? 2 : 1;
        if ((e == 1 && !cabe1) || (e == 2 && !cabe2)) {
            printf("\n(/S: a opcao %d nao cabe; use %s)\n", e, e == 1 ? "/S /Y" : "/S");
            return 0;
        }
        printf("%s%d\n", pr, e);
        return e;
    }
    for (;;) {
        printf("%s", pr);
        fflush(stdout);
        if (!fgets(l, sizeof l, stdin)) return 0;
        {   /* so aceita um caractere (com espacos em volta) */
            char *p = l, c;
            while (*p == ' ' || *p == '\t') p++;
            c = *p++;
            while (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n') p++;
            if (*p) { printf("Resposta invalida."); continue; }
            l[0] = c;
        }
        if (l[0] == '1' && cabe1) return 1;
        if (l[0] == '2' && cabe2) return 2;
        if (l[0] == '3' && cabe3 > 0) return 3;
        if (toupper((u8)l[0]) == 'N') return 0;
        if (l[0] == '1' || l[0] == '2' || (l[0] == '3' && cabe3 >= 0))
            printf("Essa opcao nao cabe no disco.");
        else
            printf("Resposta invalida.");
    }
}

static void uso(void)
{
    printf("Uso: PRODBOOT [opcoes] imagem\n"
           "     PRODBOOT /C  [/T:tam] [/V:nome] imagem   cria imagem vazia\n"
           "     PRODBOOT /CB [/T:tam] [/V:nome] imagem   cria imagem bootavel\n\n"
           "Torna bootavel uma imagem de disco ProDOS do Apple II:\n"
           "grava o bootblock (bloco 0) e, se faltarem, oferece incluir\n"
           "os arquivos PRODOS e BASIC.SYSTEM (ou o Bitsy Bye, que ocupa menos).\n\n"
           "Opcoes:\n"
           "  /S  responde SIM a todas as perguntas\n"
           "  /N  so grava o bootblock (nao mexe nos arquivos)\n"
           "  /B  faz copia de seguranca da imagem (.BAK) antes de alterar\n"
           "  /I  so mostra informacoes, nao altera nada\n"
           "  /Y  com /S: inclui o Bitsy Bye (QUIT.SYSTEM, 1 bloco) em vez do\n"
           "      BASIC.SYSTEM (21 blocos)\n"
           "  /T:140 /T:800 /T:32M  tamanho da imagem nova (senao pergunta)\n"
           "  /V:nome  nome do volume da imagem nova (senao pergunta)\n\n"
           "Formatos: .PO .HDV .IMG .DSK .DO .2MG .2IMG .DC .DC42 .IMAGE .NIB\n"
           "Criar   : .PO .HDV .IMG .2MG (140K/800K/32MB), .DSK .DO .NIB (140K),\n"
           "          .DC .DC42 .IMAGE (800K)\n"
           "Embutido: bootblock (Apple) + PRODOS %s, BASIC.SYSTEM e QUIT.SYSTEM\n"
           "          (de %s; ProDOS 2.4 e versao da comunidade -\n"
           "          John Brooks e colaboradores - nao oficial da Apple)\n",
           EMB_PRODOS_VER, EMB_ORIGEM);
}

/* ------------------------------------------------------------------ */
/*  Criacao de imagens novas (desde a v2)                              */
/* ------------------------------------------------------------------ */
static int  g_cria = 0;          /* 1 = vazia, 2 = bootavel */
static long g_tam = 0;           /* blocos pedidos em /T: (0 = perguntar) */
static char g_vol[16] = "";      /* nome pedido em /V: */

/* nome de volume ProDOS valido? (1-15, letra + letras/digitos/ponto) */
static int nome_vol_ok(const char *s)
{
    int i, n = (int)strlen(s);
    if (n < 1 || n > 15 || !isalpha((u8)s[0])) return 0;
    for (i = 1; i < n; i++)
        if (!isalnum((u8)s[i]) && s[i] != '.') return 0;
    return 1;
}

/* nome de volume a partir do nome do arquivo */
static void vol_do_arquivo(char *out)
{
    const char *p = imgname, *q;
    int n = 0;
    if ((q = strrchr(p, '\\')) != 0) p = q + 1;
    if ((q = strrchr(p, '/')) != 0) p = q + 1;
    if ((q = strrchr(p, ':')) != 0) p = q + 1;
    while (*p && *p != '.' && n < 15) {
        u8 c = (u8)toupper((u8)*p++);
        if (isalnum(c)) {
            if (n == 0 && !isalpha(c)) out[n++] = 'V';
            if (n < 15) out[n++] = (char)c;
        }
    }
    if (n == 0) { strcpy(out, "NOVO"); return; }
    out[n] = 0;
}

/* data/hora atuais no formato ProDOS */
static void data_prodos(u8 *d)
{
    time_t t = time(0);
    struct tm *tm = localtime(&t);
    u16 dt = 0, hr = 0;
    if (tm) {
        dt = (u16)(((tm->tm_year % 100) << 9) | ((tm->tm_mon + 1) << 5) | tm->tm_mday);
        hr = (u16)((tm->tm_hour << 8) | tm->tm_min);
    }
    wr16(d, dt);
    wr16(d + 2, hr);
}

/* uma trilha NIB padrao (16 setores, volume 254, dados zerados) */
static void nib_monta_trilha(int t)
{
    static const u8 zero[256] = {0};
    int s, p = 0, k;
    u8 vol = 254;
    for (s = 0; s < 16; s++) {
        for (k = 0; k < 47; k++) nib[p++] = 0xFF;
        nib[p++] = 0xD5; nib[p++] = 0xAA; nib[p++] = 0x96;
        nib[p++] = (u8)((vol >> 1) | 0xAA); nib[p++] = (u8)(vol | 0xAA);
        nib[p++] = (u8)((t >> 1) | 0xAA);   nib[p++] = (u8)(t | 0xAA);
        nib[p++] = (u8)((s >> 1) | 0xAA);   nib[p++] = (u8)(s | 0xAA);
        k = vol ^ t ^ s;
        nib[p++] = (u8)((k >> 1) | 0xAA);   nib[p++] = (u8)(k | 0xAA);
        nib[p++] = 0xDE; nib[p++] = 0xAA; nib[p++] = 0xEB;
        for (k = 0; k < 6; k++) nib[p++] = 0xFF;
        nib[p++] = 0xD5; nib[p++] = 0xAA; nib[p++] = 0xAD;
        nib_encode(p, zero);
        p += 343;
        nib[p++] = 0xDE; nib[p++] = 0xAA; nib[p++] = 0xEB;
    }
}

/* le uma linha do teclado (sem o fim de linha) */
static void le_linha(char *b, int n)
{
    char *p;
    fflush(stdout);
    if (!fgets(b, n, stdin)) { printf("\n"); erro("fim da entrada: operacao cancelada"); }
    if ((p = strchr(b, '\n')) != 0) *p = 0;
    if ((p = strchr(b, '\r')) != 0) *p = 0;
}

static void cria_imagem(void)
{
    const char *e = ext_of(imgname);
    int okt[3], nt = 0, k, opc, esc = 0;
    static const long tam[3] = {280L, 1600L, 65535L};
    static const char *tnome[3] = {"140K - disquete 5,25\"", "800K - disquete 3,5\"",
                                   "32 MB - disco rigido (HD)"};
    char vol[16], l[64];
    u32 b, len;
    u16 nbm;
    FILE *t;

    /* ---- formato pela extensao e tamanhos permitidos ---- */
    okt[0] = okt[1] = okt[2] = 0;
    if (ext_is(e, "PO") || ext_is(e, "IMG") || ext_is(e, "HDV") ||
        ext_is(e, "2MG") || ext_is(e, "2IMG")) {
        okt[0] = okt[1] = okt[2] = 1;
        if (ext_is(e, "2MG") || ext_is(e, "2IMG")) { is2mg = 1; fmtname = "2IMG (ordem ProDOS)"; }
        else fmtname = "ordem ProDOS (blocos)";
        fmt = F_PO;
    } else if (ext_is(e, "DSK") || ext_is(e, "DO")) {
        okt[0] = 1; fmt = F_DO; fmtname = "140K ordem DOS";
    } else if (ext_is(e, "NIB")) {
        okt[0] = 1; fmt = F_NIB; fmtname = "NIB (nibble 6-and-2)";
    } else if (ext_is(e, "DC") || ext_is(e, "DC42") || ext_is(e, "IMAGE")) {
        okt[1] = 1; fmt = F_PO; isdc42 = 1; fmtname = "DiskCopy 4.2";
    } else
        erro("extensao desconhecida para criar imagem\n"
             "      use .PO .HDV .IMG .DSK .DO .2MG .2IMG .NIB .DC .DC42 .IMAGE");

    /* ---- nome do volume dado em /V: (confere antes de perguntar algo) ---- */
    if (g_vol[0]) {
        for (k = 0; g_vol[k]; k++) g_vol[k] = (char)toupper((u8)g_vol[k]);
        if (!nome_vol_ok(g_vol)) erro("nome de volume invalido (/V:)");
    }

    /* ---- ja existe? (pergunta antes de tudo) ---- */
    t = fopen(imgname, "rb");
    if (t) {
        fclose(t);
        printf("O arquivo %s ja existe.\n", imgname);
        if (!pergunta("Substituir")) erro("criacao cancelada");
    }

    /* ---- tamanho ---- */
    for (k = 0; k < 3; k++) nt += okt[k];
    if (g_tam) {
        for (k = 0; k < 3 && tam[k] != g_tam; k++) ;
        if (k == 3 || !okt[k]) erro("tamanho (/T:) nao serve para esse formato");
        opc = k;
    } else if (nt == 1) {
        for (opc = 0; !okt[opc]; opc++) ;
    } else {
        printf("Tamanho da imagem:\n");
        for (k = 0; k < 3; k++)
            if (okt[k]) printf("  %d) %s  (%ld blocos)\n", k + 1, tnome[k], tam[k]);
        for (;;) {
            printf("Escolha: ");
            le_linha(l, sizeof l);
            if (l[0] >= '1' && l[0] <= '3' && !l[1] && okt[l[0] - '1']) { opc = l[0] - '1'; break; }
            printf("Resposta invalida.\n");
        }
    }
    totblocks = (u16)tam[opc];

    /* ---- nome do volume ---- */
    if (g_vol[0]) {
        strcpy(vol, g_vol);
    } else {
        vol_do_arquivo(vol);
        if (!g_sim) for (;;) {
            printf("Nome do volume [%s]: ", vol);
            le_linha(l, sizeof l);
            if (!l[0]) break;
            for (k = 0; l[k]; k++) l[k] = (char)toupper((u8)l[k]);
            if (nome_vol_ok(l)) { strcpy(vol, l); break; }
            printf("Nome invalido: 1 a 15 caracteres, comecando com letra;\n"
                   "so letras, digitos e ponto.\n");
        } else printf("Nome do volume: %s\n", vol);
    }

    /* ---- bootavel: qual lancador ---- */
    if (g_cria == 2) {
        printf("\nArquivos de sistema da imagem bootavel:\n"
               "  1) PRODOS + BASIC.SYSTEM\n"
               "  2) PRODOS + BITSY BYE (QUIT.SYSTEM; seletor de programas)\n");
        esc = escolhe(1, 1, -1);
        if (!esc) erro("criacao cancelada");
    }

    /* ---- arquivo ---- */
    img = fopen(imgname, "w+b");
    if (!img) erro("nao consegui criar o arquivo");

    printf("\nCriando %s: %s, %u blocos, volume /%s...\n", imgname, fmtname, totblocks, vol);

    len = (u32)totblocks * 512;
    dataoff = 0;
    if (is2mg) {
        u8 h[64];
        memset(h, 0, 64);
        memcpy(h, "2IMG", 4); memcpy(h + 4, "PBT!", 4);
        wr16(h + 8, 64); wr16(h + 10, 1);
        h[12] = 1;                                   /* ordem ProDOS */
        wr16(h + 20, totblocks);
        h[24] = 64;                                  /* inicio dos dados */
        h[28] = (u8)len; h[29] = (u8)(len >> 8); h[30] = (u8)(len >> 16); h[31] = (u8)(len >> 24);
        fwritex(h, 64);
        dataoff = 64;
    } else if (isdc42) {
        u8 h[84];
        memset(h, 0, 84);
        h[0] = (u8)strlen(vol);
        memcpy(h + 1, vol, strlen(vol));
        wrbe32(h + 64, len);
        h[80] = 1;                                   /* 800K */
        h[81] = 0x24;                                /* Apple II ProDOS */
        h[82] = 0x01; h[83] = 0x00;
        fwritex(h, 84);
        dataoff = 84;
    }
    datalen = len;

    if (fmt == F_NIB) {
        int tr;
        for (tr = 0; tr < 35; tr++) { nib_monta_trilha(tr); fwritex(nib, NIBTRK); }
        nibtrk = -1;
    } else {
        memset(blk, 0, 512);
        for (b = 0; b < totblocks; b++) fwritex(blk, 512);
    }

    /* ---- formata: bootblock, diretorio raiz (2-5), bitmap (6...) ---- */
    wrblock(0, EMB_BOOT);
    for (b = 2; b <= 5; b++) {
        memset(dirblk, 0, 512);
        wr16(dirblk, (u16)(b == 2 ? 0 : b - 1));
        wr16(dirblk + 2, (u16)(b == 5 ? 0 : b + 1));
        if (b == 2) {
            dirblk[4] = (u8)(0xF0 | strlen(vol));
            memcpy(dirblk + 5, vol, strlen(vol));
            data_prodos(dirblk + 0x1C);
            dirblk[0x22] = 0xC3;                     /* acesso */
            dirblk[0x23] = 0x27;                     /* tamanho da entrada */
            dirblk[0x24] = 0x0D;                     /* entradas por bloco */
            wr16(dirblk + 0x27, 6);                  /* bitmap */
            wr16(dirblk + 0x29, totblocks);
        }
        wrblock((u16)b, dirblk);
    }
    nbm = (u16)((totblocks + 4095UL) / 4096);
    for (k = 0; k < nbm; k++) {
        memset(bmblk, 0, 512);
        for (b = (u32)k * 4096; b < (u32)(k + 1) * 4096 && b < totblocks; b++)
            if (b >= 6UL + nbm) bmblk[(b % 4096) / 8] |= (u8)(0x80 >> (b % 8));
        wrblock((u16)(6 + k), bmblk);
    }
    bmptr = 6; bmcur = 0xFFFF; bmdirty = 0; proxlivre = 0;

    /* ---- bootavel: PRODOS + lancador ---- */
    if (g_cria == 2) {
        acha_arquivo(0);
        grava_arquivo("PRODOS", EMB_PRODOS, sizeof EMB_PRODOS, EMB_PRODOS_ATTR, livre_pos[0]);
        printf("PRODOS       : INCLUIDO (%u bytes)\n", (unsigned)sizeof EMB_PRODOS);
        if (esc == 1) {
            grava_arquivo("BASIC.SYSTEM", EMB_BASIC, sizeof EMB_BASIC, EMB_BASIC_ATTR, livre_pos[1]);
            printf("BASIC.SYSTEM : INCLUIDO (%u bytes)\n", (unsigned)sizeof EMB_BASIC);
        } else {
            grava_arquivo("QUIT.SYSTEM", EMB_QUIT, sizeof EMB_QUIT, EMB_QUIT_ATTR, livre_pos[1]);
            printf("QUIT.SYSTEM  : INCLUIDO (%u bytes) - Bitsy Bye no boot\n", (unsigned)sizeof EMB_QUIT);
        }
        bm_flush();
    }
    nib_flush();
    if (isdc42) dc42_checksum();
    printf("Bootblock    : gravado (bloco 0)\n");
    printf("Livres       : %u de %u blocos\n", conta_livres(), totblocks);
    fclose(img);
    img = 0;
    if (g_cria == 2)
        printf("\nPronto: imagem BOOTAVEL criada.\n");
    else
        printf("\nPronto: imagem vazia criada (sem PRODOS ela nao da boot;\n"
               "use /CB para criar ja bootavel).\n");
}

static void faz_backup(void)
{
    char bak[264];
    char *p;
    FILE *o;
    long n;
    strcpy(bak, imgname);
    p = (char *)ext_of(bak);
    if (*p) strcpy(p, "BAK"); else strcat(bak, ".BAK");
    o = fopen(bak, "rb");
    if (o) { fclose(o); printf("A copia %s ja existe; nao foi sobrescrita.\n", bak); return; }
    o = fopen(bak, "wb");
    if (!o) erro("nao consegui criar a copia de seguranca");
    fseekx(0);
    while ((n = (long)fread(blk, 1, 512, img)) > 0)
        if (fwrite(blk, 1, (unsigned)n, o) != (unsigned)n) erro("gravando a copia de seguranca");
    fclose(o);
    printf("Copia de seguranca: %s\n", bak);
}

int main(int argc, char **argv)
{
    int i, alterou = 0, tem_pro, tem_bas, tem_qui;
    long fsize;
    u16 livres;
    char vol[16], verpro[24];

    printf("PRODBOOT v" VERSAO " - torna bootavel uma imagem ProDOS (Apple II)\n"
           "Tabajara Labs - versao PC do INSTBOOT.SYSTEM\n\n");

    for (i = 0; i < 256; i++) rd62[i] = 0xFF;
    for (i = 0; i < 64; i++) rd62[wr62[i]] = (u8)i;

    imgname[0] = 0;
    for (i = 1; i < argc; i++) {
        const char *a = argv[i];
        if ((a[0] == '/' || a[0] == '-') && a[1]) {
            char o = (char)toupper((u8)a[1]);
            if (o == 'C' && !a[2]) g_cria = 1;
            else if (o == 'C' && toupper((u8)a[2]) == 'B' && !a[3]) g_cria = 2;
            else if (o == 'T' && a[2] == ':') {
                if (strcmp(a + 3, "140") == 0) g_tam = 280;
                else if (strcmp(a + 3, "800") == 0) g_tam = 1600;
                else if (toupper((u8)a[3]) == '3' && a[4] == '2' &&
                         (toupper((u8)a[5]) == 'M' || !a[5])) g_tam = 65535L;
                else { uso(); return 1; }
            } else if (o == 'V' && a[2] == ':') {
                if (strlen(a + 3) > 15) { uso(); return 1; }
                strcpy(g_vol, a + 3);
            } else if (a[2]) { uso(); return 1; }
            else switch (o) {
            case 'S': g_sim = 1; break;
            case 'N': g_naoarq = 1; break;
            case 'B': g_bak = 1; break;
            case 'I': g_info = 1; break;
            case 'Y': g_bitsy = 1; break;
            default: uso(); return 1;
            }
        } else if (!imgname[0]) {
            strncpy(imgname, a, sizeof imgname - 1);
        } else { uso(); return 1; }
    }
    if (!imgname[0]) { uso(); return 1; }
    if (g_cria) { cria_imagem(); return 0; }

    img = fopen(imgname, g_info ? "rb" : "r+b");
    if (!img) {
        img = fopen(imgname, "rb");
        if (img) erro("a imagem esta protegida contra gravacao (somente leitura)");
        erro("nao consegui abrir a imagem");
    }
    fseek(img, 0, SEEK_END);
    fsize = ftell(img);
    detecta(fsize);

    rdblock(2, blk);
    memcpy(vol, blk + 5, blk[4] & 15);
    vol[blk[4] & 15] = 0;
    bmptr = rd16(blk + 0x27);
    nbmblocks = (u16)((totblocks + 4095) / 4096);
    livres = conta_livres();

    printf("Imagem : %s\n", imgname);
    printf("Formato: %s\n", fmtname);
    printf("Volume : /%s  (%u blocos, %u livres)\n\n", vol, totblocks, livres);

    if (g_bak && !g_info) faz_backup();

    /* ---- 1) bootblock ---- */
    rdblock(0, blk);
    if (memcmp(blk, EMB_BOOT, 512) == 0) {
        printf("Bootblock: ja e igual ao embutido. Nada a fazer.\n");
    } else {
        int grava = 1;
        if (bootblock_valido(blk)) {
            printf("Bootblock: a imagem ja tem um bootblock ProDOS (diferente).\n");
            grava = g_info ? 0 : pergunta("Substituir pelo embutido");
        } else if (blk[0] == 1) {
            printf("Bootblock: o bloco 0 nao e boot ProDOS (ex.: so mensagem do formatador).\n");
        } else {
            printf("Bootblock: a imagem nao tem bootblock.\n");
        }
        if (g_info) grava = 0;
        if (grava) {
            wrblock(0, EMB_BOOT);
            alterou = 1;
            printf("Bootblock: GRAVADO (2 setores / bloco 0).\n");
        }
    }

    /* ---- 2) arquivos de sistema ---- */
    tem_pro = acha_arquivo("PRODOS");
    if (tem_pro) versao_prodos(verpro);
    tem_bas = acha_arquivo("BASIC.SYSTEM");
    tem_qui = acha_arquivo("QUIT.SYSTEM");
    printf("\nPRODOS       : %s", tem_pro ? "presente" : "NAO ENCONTRADO");
    if (tem_pro && verpro[0]) printf(" (%s)", verpro);
    printf("\nBASIC.SYSTEM : %s\n", tem_bas ? "presente" : "NAO ENCONTRADO");
    if (tem_qui) printf("QUIT.SYSTEM  : presente (Bitsy Bye)\n");

    if ((!tem_pro || !tem_bas) && !g_naoarq) {
        u16 bpro = tem_pro ? 0 : blocos_para(sizeof EMB_PRODOS);
        u16 b1 = (u16)(bpro + (tem_bas ? 0 : blocos_para(sizeof EMB_BASIC)));
        u16 b2 = (u16)(bpro + (tem_qui ? 0 : blocos_para(sizeof EMB_QUIT)));
        int e1 = (!tem_pro) + (!tem_bas), e2 = (!tem_pro) + (!tem_qui);
        int cabe1, cabe2, cabe3 = 0, tem3, esc = 0;
        char outro_sys[16];
        acha_arquivo(0);
        strcpy(outro_sys, primeiro_sys);
        tem3 = !tem_pro && outro_sys[0];          /* ja tem um .SYSTEM proprio */
        cabe1 = b1 <= livres && e1 <= livres_dir;
        cabe2 = b2 <= livres && e2 <= livres_dir;
        if (tem3) cabe3 = bpro <= livres && 1 <= livres_dir;
        printf("\nEspaco livre: %u blocos e %d entrada(s) no diretorio raiz.\n",
               livres, livres_dir);
        if (tem_bas) {
            /* so falta o PRODOS */
            printf("Para incluir o PRODOS: %u blocos e 1 entrada.\n", bpro);
            if (!cabe1) nao_cabe(e1 > livres_dir);
            else if (!g_info && pergunta("\nIncluir PRODOS (" EMB_PRODOS_VER ")")) esc = 1;
        } else {
            printf("\nOpcoes:\n");
            printf("  1) %sBASIC.SYSTEM         %3u blocos  %s\n",
                   tem_pro ? "" : "PRODOS + ", b1, cabe1 ? "(cabe)" : "(NAO CABE)");
            printf("  2) %sBITSY BYE            %3u blocos  %s\n",
                   tem_pro ? "" : "PRODOS + ", b2, cabe2 ? "(cabe)" : "(NAO CABE)");
            printf("     (o Bitsy Bye e o seletor de programas do ProDOS 2.4;\n"
                   "      inclui o QUIT.SYSTEM, de 1 bloco, que o chama no boot)\n");
            if (tem3)
                printf("  3) So o PRODOS                  %3u blocos  %s\n"
                       "     (o disco ja tem %s, que roda no boot)\n",
                       bpro, cabe3 ? "(cabe)" : "(NAO CABE)", outro_sys);
            if (tem_pro && !eh_24(verpro))
                printf("  ATENCAO: o PRODOS deste disco (%s) nao tem o Bitsy Bye;\n"
                       "  com ele, o QUIT.SYSTEM cai no seletor antigo do ProDOS.\n",
                       verpro[0] ? verpro : "versao desconhecida");
            if (!cabe1 && !cabe2 && !cabe3) nao_cabe(e2 > livres_dir);
            else if (!g_info) esc = escolhe(cabe1, cabe2, tem3 ? cabe3 : -1);
        }
        if (esc) {
            int k = 0;
            acha_arquivo(0);
            if (!tem_pro) {
                grava_arquivo("PRODOS", EMB_PRODOS, sizeof EMB_PRODOS, EMB_PRODOS_ATTR, livre_pos[k++]);
                printf("PRODOS       : INCLUIDO (%u bytes)\n", (unsigned)sizeof EMB_PRODOS);
            }
            if (esc == 1 && !tem_bas) {
                grava_arquivo("BASIC.SYSTEM", EMB_BASIC, sizeof EMB_BASIC, EMB_BASIC_ATTR, livre_pos[k++]);
                printf("BASIC.SYSTEM : INCLUIDO (%u bytes)\n", (unsigned)sizeof EMB_BASIC);
            }
            if (esc == 2 && !tem_qui) {
                grava_arquivo("QUIT.SYSTEM", EMB_QUIT, sizeof EMB_QUIT, EMB_QUIT_ATTR, livre_pos[k++]);
                printf("QUIT.SYSTEM  : INCLUIDO (%u bytes) - Bitsy Bye no boot\n", (unsigned)sizeof EMB_QUIT);
            }
            bm_flush();
            alterou = 1;
        }
    }

    /* ---- avisos finais ---- */
    if (!acha_arquivo("PRODOS"))
        printf("\nOBS: sem o arquivo PRODOS na raiz o disco nao da boot.\n");
    else if (!primeiro_sys[0])
        printf("\nOBS: nao ha nenhum arquivo .SYSTEM na raiz para o ProDOS executar.\n");
    else if (strcmp(primeiro_sys, "BASIC.SYSTEM") != 0 && strcmp(primeiro_sys, "QUIT.SYSTEM") != 0)
        printf("\nOBS: o primeiro .SYSTEM da raiz e %s; e ele que o ProDOS\n"
               "     executa no boot.\n", primeiro_sys);

    bm_flush();
    nib_flush();
    if (alterou && isdc42) dc42_checksum();
    fclose(img);
    img = 0;

    if (alterou) {
        printf("\nPronto: imagem alterada.\n");
    } else printf("\nNenhuma alteracao feita.\n");
    return 0;
}
