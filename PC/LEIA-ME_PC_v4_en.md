# PRODBOOT v4 — the PC version of INSTBOOT.SYSTEM

*[Português](LEIA-ME_PC_v4.md)*

A **PC** program (MS-DOS and Windows) that makes an Apple II **ProDOS disk image** bootable:

1. it writes the **bootblock** (block 0, the 2 sectors of boot code);
2. it checks whether the root has **PRODOS** and **BASIC.SYSTEM**;
3. for any that are missing, it checks whether there is **space** (free blocks and root directory entries) and asks whether to add them. Instead of BASIC.SYSTEM, it can add **Bitsy Bye**, which takes much less space.

Since v2 it also **creates new disk images**, already formatted for ProDOS, **empty** (`/C`) or **bootable** (`/CB`):
- floppies: 140K (5.25") and 800K (3.5");
- a **32 MB hard disk**.

Everything the program writes is **inside the executable**: bootblock, PRODOS 2.4.3, BASIC.SYSTEM 1.7 and QUIT.SYSTEM. You only need a single `.EXE` file.

**The program's screens are in Portuguese only**, and this version is frozen. The section "The program's questions, translated" below explains what it asks.

Tabajara Labs — November 29, 2026

---

## Executables

| File | For | Size |
|---|---|---|
| `bin_v4/PRODBOOT.EXE` | MS-DOS (16-bit): real DOS, FreeDOS, DOSBox | 75,240 bytes |
| `bin_v4/PRODBOTW.EXE` | Windows (Win32 console): 32-bit and 64-bit Windows | 90,112 bytes |

64-bit Windows **does not run** 16-bit DOS programs. That is why there are two versions, compiled from the same source. The names follow the DOS 8.3 pattern (without `_v4`); the version is in the folder name.

Starting with **v4**, PRODBOOT and INSTBOOT (Apple II) share the **same version number**.

## Usage

```
PRODBOOT [options] image
PRODBOOT /C  [/T:size] [/V:name] image   creates an empty image
PRODBOOT /CB [/T:size] [/V:name] image   creates a bootable image

  /S  answers YES to every question
  /N  only writes the bootblock (leaves the files alone)
  /B  backs up the image (.BAK) before changing it
  /I  only shows information, changes nothing
  /Y  with /S: adds Bitsy Bye (QUIT.SYSTEM, 1 block) instead of
      BASIC.SYSTEM (21 blocks)
  /T:140 /T:800 /T:32M  size of the new image (otherwise it asks)
  /V:name  volume name of the new image (otherwise it asks)
```

Examples:

```
PRODBOOT GAMES.PO              asks everything
PRODBOOT /B HD32.HDV           makes HD32.BAK before touching it
PRODBOOT /S DISK.DSK           no questions: bootblock + PRODOS + BASIC.SYSTEM
PRODBOOT /S /Y DISK.DSK        no questions: bootblock + PRODOS + Bitsy Bye
PRODBOOT /I DISK.2MG           only shows the state of the image
PRODBOOT /C NEW.DSK            creates an empty 140K floppy (asks the volume name)
PRODBOOT /CB /T:32M HD.HDV     creates a bootable 32 MB hard disk (asks the launcher)
PRODBOOT /CB /S /Y /T:800 /V:UTIL UTIL.2MG
                               creates a bootable 800K with Bitsy Bye, no questions
```

On Windows, use `PRODBOTW` instead of `PRODBOOT`. The program returns 0 on success and 1 on error, so you can use it in `.BAT` files.

## The program's questions, translated

Yes/no questions show `(S/N)`: **S = yes** (*sim*), **N = no** (*não*).

| On screen | Meaning |
|---|---|
| `Escolha (1, 2 ou N)` | Choose 1, 2 or N (none) |
| `PRODOS + BASIC.SYSTEM ... (cabe)` | This option fits on the disk |
| `NAO ENCONTRADO` / `INCLUIDO` | Not found / added |
| `Nome do volume [HD]:` | Volume name; ENTER accepts the one in brackets |
| `Bootblock: GRAVADO` | Bootblock written |
| `Espaco livre: 272 blocos e 50 entrada(s)` | Free space: 272 blocks and 50 root directory entries |
| `NAO HA ESPACO SUFICIENTE` | Not enough space |
| `Pronto: imagem alterada.` | Done: image changed |
| `Pronto: imagem BOOTAVEL criada.` | Done: bootable image created |

## Sample session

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

In this session, block 0 had only the formatter's message, so the program wrote the bootblock; both files were missing, and option 2 added PRODOS and Bitsy Bye.

## Image formats

The format is recognized automatically, from the header and the size. The program then checks that block 2 has a valid ProDOS directory.

| Format | Extensions | Notes |
|---|---|---|
| ProDOS order | `.PO` `.HDV` `.IMG` | Any size: 140K, 800K, 32 MB (65,535 blocks) |
| DOS order | `.DSK` `.DO` | 140K. A `.DSK` can be in either order: the program tests both and uses the one with a ProDOS directory |
| 2IMG | `.2MG` `.2IMG` | DOS, ProDOS or nibble order, according to the header. Refuses images with the header's write lock set |
| DiskCopy 4.2 | `.DC` `.DC42` `.IMAGE` | 400K/800K/1.44M. Recalculates the checksum after writing |
| Nibble | `.NIB` | 35 tracks × 6656 nibbles (GCR 6-and-2). Decodes the sectors and rewrites only the data field of the changed ones; the rest of the track stays as it was |

Not supported:
- `.WOZ` (bit stream, usually from protected disks) — may come in a future version;
- `.D13` (13 sectors, DOS 3.2, never ProDOS);
- ShrinkIt archives (`.SHK`, `.SDK`, `.BXY`), which are archives, not disk images.

## Creating new images (`/C` and `/CB`)

The **format comes from the extension** of the file name, and the size depends on the format:

| Extension | Format | Sizes |
|---|---|---|
| `.PO` `.IMG` | ProDOS order | 140K, 800K, 32 MB |
| `.HDV` | ProDOS order (used for hard disks) | 140K, 800K, 32 MB |
| `.2MG` `.2IMG` | 2IMG, ProDOS order | 140K, 800K, 32 MB |
| `.DSK` `.DO` | DOS order | 140K |
| `.NIB` | 6-and-2 nibbles: 35 tracks with complete address and data fields, volume 254 | 140K |
| `.DC` `.DC42` `.IMAGE` | DiskCopy 4.2, with the checksum calculated | 800K |

Sequence:
1. If the file **already exists**, it asks whether to replace it. This question comes before all the others.
2. **Size:** if the format accepts more than one and `/T:` was not given, it asks (1 = 140K, 2 = 800K, 3 = 32 MB).
3. **Volume name:** without `/V:`, it asks and suggests the file name (ENTER accepts). ProDOS rules apply: 1 to 15 characters, starting with a letter, only letters, digits and periods.
4. With `/CB`: **PRODOS + BASIC.SYSTEM** (1) or **PRODOS + Bitsy Bye** (2). With `/S`, it uses BASIC.SYSTEM, or Bitsy Bye if `/Y` is given.
5. **Writes the image**:
   - block 0: bootblock;
   - blocks 2–5: root directory (51 entries), with the volume name and the PC's current date/time;
   - bitmap from block 6: 1 block for up to 4,096 blocks; 16 blocks on the 32 MB hard disk;
   - with `/CB`: `PRODOS` and the launcher.

Even an empty image gets the bootblock, as the ProDOS formatter does; without `PRODOS` it does not boot. You can make an empty image bootable later by running PRODBOOT on it as usual.

| Image | Blocks | Free — empty | With BASIC.SYSTEM | With Bitsy Bye |
|---|---|---|---|---|
| 140K | 280 | 273 | 217 | 237 |
| 800K | 1,600 | 1,593 | 1,537 | 1,557 |
| 32 MB | 65,535 | 65,513 | 65,457 | 65,477 |

The 32 MB hard disk has 65,535 blocks (33,553,920 bytes), the maximum for a ProDOS volume.

Example (creating the bootable volume `/MEUHD`):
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

In a `.BAT` file, use `/S` and give `/T:` and `/V:` so that it asks nothing. If a question gets no answer (end of input), the program cancels with an error instead of hanging.

## What the program does, step by step

### 1. Bootblock
- Writes the built-in bootblock to block 0. On 5.25" images, these are sectors 0 and 14 (DOS order) of track 0.
- If the image already has exactly this bootblock, it says so and writes nothing.
- If it has another ProDOS bootblock (1st byte `$01` and the text `PRODOS` in the block), it **asks** before replacing it.
- The block 0 written by formatters such as AppleCommander also starts with `$01`, but only shows a message and does not load PRODOS. The program recognizes and replaces it.
- Block 1 (the Apple III SOS loader) is left alone.

### 2. System files
For each missing file, the program works out the blocks needed (data + index block) and checks the free entries in the **root directory**, which has a fixed size in ProDOS (51 entries in 4 blocks). It then shows the options that fit:

| Option | Adds | Blocks | When to use it |
|---|---|---|---|
| 1 | PRODOS + BASIC.SYSTEM | 56 | A disk to use with BASIC |
| 2 | PRODOS + Bitsy Bye (QUIT.SYSTEM) | 36 | Saves 20 blocks; the program selector appears at boot |
| 3 | PRODOS only | 35 | Only offered when the disk already has its own `.SYSTEM` (e.g. a program that starts by itself at boot) |

- If PRODOS is already there, only what is missing counts (BASIC.SYSTEM = 21 blocks, Bitsy Bye = 1 block).
- If the disk's PRODOS is older than 2.4 (the program reads the version inside the file), it warns that it **does not have Bitsy Bye**. In that case, QUIT.SYSTEM falls back to the old selector, which asks for a prefix and a program name.
- If nothing fits: *NAO HA ESPACO SUFICIENTE* (not enough space), with the reason (blocks or full directory).
- The added files keep the original type, aux type, permissions and dates from the ProDOS 2.4.3 image.

### 3. Warnings at the end
- Without `PRODOS` in the root, the disk does not boot.
- At boot, ProDOS runs the **first** `*.SYSTEM` in the root. If there is another one before BASIC.SYSTEM or QUIT.SYSTEM, the program tells you which one will run.
- If there is no `.SYSTEM` at all, it also tells you.

## About Bitsy Bye
Bitsy Bye is the program selector that comes **inside PRODOS 2.4**: it runs when a program exits with QUIT. `QUIT.SYSTEM` (56 bytes, 1 block, by John Brooks) does nothing but make that QUIT call. When it is the `.SYSTEM` run at boot, it takes you straight to Bitsy Bye, which lists the volumes and files so you can choose what to run. It works on any Apple II with 64K, including the II+.

## What is built in

| Item | Origin | Size |
|---|---|---|
| Bootblock | Apple Computer; the same since ProDOS 8 1.x (the one in the 2.4.3 image is byte for byte equal to 1.9's) | 512 bytes |
| PRODOS 2.4.3 | ProDOS 8 maintained by the community (John Brooks and contributors, github.com/ProDOS-8), derived from Apple's ProDOS 8; **not an official Apple version** | 17,128 bytes |
| BASIC.SYSTEM 1.7 | Same (distributed with ProDOS 2.4.3) | 10,240 bytes |
| QUIT.SYSTEM | John Brooks (distributed with ProDOS 2.4.3) | 56 bytes |

The source is the `ProDOS_2_4_3.po` image, from releases.prodos8.com (MD5 `0577bdbb9c082787d00d50c830a75d67`). The author of the project authorized including these files in the executable and takes responsibility for distributing them; Apple released ProDOS for non-commercial use decades ago.

ProDOS 2.4.3 runs on every Apple II with 64K, from the II+ to the IIgs. 2.0.x required a 65C02.

## Project files

| File | Contents |
|---|---|
| `prodboot_v4.c` | C89 source (Open Watcom) |
| `embed_v4.h` | Built-in files (generated) |
| `gera_embed_v4.py` | Generates `embed_v4.h` from a ProDOS `.po` image |
| `testa_pc_v4.py` | Automatic tests |
| `teste_pc_v4_saida.txt` | Output of the last test run |
| `bin_v4/` | DOS and Windows executables |
| `LEIA-ME_PC_v4_en.md` / `.pdf` | This document |
| `arquivo/` | Older versions (v1, v2) |

## Compiling

With [Open Watcom v2](https://github.com/open-watcom/open-watcom-v2):

```
python3 gera_embed_v4.py ProDOS_2_4_3.po embed_v4.h
wcl    -bt=dos -ml -ox -fe=PRODBOOT.EXE prodboot_v4.c      (16-bit DOS)
wcl386 -bt=nt -l=nt -ox -fe=PRODBOTW.EXE prodboot_v4.c     (Windows)
```

To change the built-in ProDOS version, run `gera_embed_v4.py` with another image (a future version, for example) and recompile.

The DOS program uses the *large* memory model (data > 64K). It reads and writes block by block, without loading the whole image, so it works with 32 MB images even under DOS.

## Tests

`testa_pc_v4.py` runs `PRODBOOT.EXE` in the **emu2** DOS emulator. Each image is checked with **AppleCommander**, an independent tool: all files are extracted before and after the run and compared. The added files must be identical to the built-in ones, and block 0 must equal the bootblock.

**21 groups of tests, all passing:**

| # | Case | Image |
|---|---|---|
| 1–2 | ProDOS order, 140K and 800K; a 2nd run changes nothing | AppleCommander |
| 3–4 | DOS order, `.DO` and `.DSK` (sector mapping validated with AppleCommander) | Converted |
| 5 | Real 800K 2IMG (AppleTerm, with PRODOS 1.1.1) | Author's library |
| 6 | Real **32 MB** 2IMG (Post-Demuffin Patcher), with a different bootblock | Author's library |
| 7 | 32 MB `.HDV` (the same volume without the header) | Author's library |
| 8 | Generated 2IMG in DOS and ProDOS order; locked 2IMG; DOS 3.3 2IMG (refused) | Generated / library |
| 9–10 | **Real NIB images** (Bag of Tricks 2, Pro Disk Arranger): adds BASIC.SYSTEM and AppleCommander reads everything afterwards | Author's library |
| 11 | 800K DiskCopy 4.2, with the checksum verified | Generated |
| 12 | Disk without space: writes the bootblock, does not add the files | AppleCommander |
| 13 | Full root directory (51 files) | AppleCommander |
| 14 | PRODOS already there; different bootblock refused; warning about the 1st `.SYSTEM` | AppleCommander |
| 15 | Bitsy Bye: option 2, `/S /Y`, option 3 (PRODOS only), an option that does not fit, invalid answer | AppleCommander |
| 16 | Old PRODOS (1.1.1) on the disk: warning that it has no Bitsy Bye | Real NIB |
| 17 | Refusing; `/I`; `/N`; `/B`; read-only file; invalid image; missing file; usage screen | Various |
| 18 | **Creation** in 14 combinations of format and size (`.PO`/`.2MG`/`.2IMG` of 140K, 800K and 32 MB; `.HDV` 32 MB; `.IMG` 800K; `.DSK`/`.DO`/`.NIB` 140K; `.DC`/`.DC42`/`.IMAGE` 800K), each one **empty, with BASIC.SYSTEM and with Bitsy Bye**, verified by AppleCommander. PRODBOOT itself recognizes every image it created. | Created |
| 19 | Interactive creation: invalid then valid size, invalid then valid volume name, choice of launcher | Created |
| 20 | Existing file (refusing keeps it, accepting replaces it); invalid extension; size not allowed for the format; invalid `/V:`; end of input | Various |
| 21 | Full flow: `.NIB` created empty and then made bootable with Bitsy Bye | Created |

For the created images, AppleCommander checks:
- the volume name and total blocks;
- the expected free blocks;
- the exact list of files and their contents, byte for byte;
- block 0 equal to the bootblock;
- the DiskCopy checksum.

For `.NIB`, this also validates the generated address and data fields.

In v2, the tests caught:
- an endless loop when a question got no answer (end of input, as in a `.BAT`). Now the program cancels with an error;
- the order of the questions: the "file already exists" one now comes before all the others.

In v1, the tests caught two errors before release:
- a classic 16-bit DOS mistake: a byte shifted by 8 bits became negative in a 16-bit `int` and was sign-extended when turned into 32 bits. That broke the DiskCopy checksum and the reading of 2IMG above 32,768 blocks;
- recognition of the version `PRODOS 1.1.1`, which is written without the "8 V".

Limits of the tests:
- The **Windows** version compiles from the same source, but **has not been run**.
- The cross-check with INSTBOOT (Apple) was done: PRODBOOT reads the images created by INSTBOOT v4.
- None of the resulting images has been **booted** yet on a real Apple II or in an Apple II emulator. The checks are structural, with AppleCommander.

## History
- **v1** (November 27, 2026) — disk image as a parameter; several formats; bootblock + PRODOS 2.4.3 + BASIC.SYSTEM + Bitsy Bye built in.
- **v2** (November 29, 2026) — creation of new images (`/C` empty, `/CB` bootable), of 140K, 800K and 32 MB, in every format; `/T:` and `/V:` options; cancels instead of hanging when the input ends.
- **v4** (November 29, 2026) — version alignment: PRODBOOT and INSTBOOT now use the same number (there was no PRODBOOT v3). It works the same as v2; only the version number on screen and the file names change.
