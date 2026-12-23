# ProdosBooter

*[Português](README.md)*

Tools that make Apple II **ProDOS** disks and disk images **bootable** and **create new disk images**, empty or already bootable. They write the bootblock (block 0, the 2 sectors of boot code) and, if you want, add the system files.

| Tool | Runs on | Works on | Version |
|---|---|---|---|
| **PRODBOOT.SYSTEM** | Apple II (ProDOS 8) | On-line volumes **and image files** (`.PO .DO .DSK .2MG .HDV`) in any folder; creates floppy images | **v3** (current) |
| INSTBOOT.SYSTEM | Apple II (ProDOS 8) | On-line volumes; creates floppy images | v4 (replaced by PRODBOOT.SYSTEM; in `arquivo/`) |
| PRODBOOT (PC) | MS-DOS and Windows | Image files, including `.NIB`, DiskCopy and 32 MB | v4 (frozen, no new versions; in `PC/`) |

**Languages:** PRODBOOT.SYSTEM speaks Portuguese, English and Spanish, all in the same program. It starts in Portuguese: **press E on the main menu for English**. The PC version is in Portuguese only.

How the repository is organized: in each directory, **only the current version is in the root**; older ones are in `arquivo/`. Since November 29, 2026 development is **for the Apple II only**: the program was renamed **PRODBOOT.SYSTEM** and its numbering restarted at **v1**. The PC version was frozen at v4.

---

## PRODBOOT.SYSTEM (Apple II) — repository root

A ProDOS 8 utility for the Apple II+, IIe, IIc and IIgs. It runs from any volume and any folder, including a 32 MB partition that does not boot yet.

```
PRODBOOT V3        (C)2026 TABAJARA LABS
========================================

  1) INSTALL BOOTBLOCK
  2) ADD SYSTEM FILES
    (PRODOS + BASIC.SYSTEM OR BITSY BYE)
  3) CAPTURE BOOTBLOCK
  4) CREATE EMPTY DISK IMAGE
  5) CREATE BOOTABLE DISK IMAGE
  6) VOLUME OR IMAGE INFORMATION

  ESC) BACK TO PRODOS

BOOTBLOCK IN USE: STANDARD (BUILT-IN)

OPTION:

(P)ORTUGUES  (E)NGLISH  E(S)PANOL
```

- **Three languages:** Portuguese, English and Spanish, chosen on the last line of the menu (keys P, E, S).
- A **browser** (arrows, RETURN, ESC) selects the target. The target can be a **whole volume** (`<WHOLE VOLUME>`) or an **image file** stored in any folder (`.PO`, `.DO`, `.DSK`, `.2MG`, `.2IMG`, `.HDV`, in ProDOS and DOS order).
- For images, the program uses its own ProDOS file system routines (directory, bitmap, seedling/sapling) and checks the space before writing.
- Options 4 and 5 create a formatted **floppy image file** (`.PO`, `.DSK` or `.2MG`, 140K or 800K) in any folder. With option 5, the image already contains the bootblock, PRODOS and either BASIC.SYSTEM or Bitsy Bye.
  - Before creating it, the program checks the space on the volume and whether the root has a free entry.
  - A 140K image takes about 10 s on an Apple IIe (measured).
- Option 6 shows the state of the target and lets you **choose which `.SYSTEM` boots** the disk.

| File | Contents |
|---|---|
| `prodboot_v3.po` | **Bootable** 140K disk: PRODOS 2.4.3 and `PRODBOOT.SYSTEM`, which starts by itself at boot, plus BASIC.SYSTEM and QUIT.SYSTEM (Bitsy Bye) |
| `PRODBOOT_v3.SYSTEM` | Binary (type SYS, aux $2000); on the Apple II it must be named `PRODBOOT.SYSTEM` |
| `prodboot_v3.s`, `.lst`, `.map`, `prodboot.cfg` | 6502 source (ca65), listing, map, ld65 configuration |
| `bootblock.bin` | Built-in bootblock (512 bytes) |
| `testa_prodboot_v3.py`, `prodosvol.py`, `teste_prodboot_v3_saida.txt` | Test simulator and its results (15 scenarios). The simulator has a 6502 CPU and an emulated ProDOS working on real ProDOS volumes; everything the program writes is checked with AppleCommander |
| `fixbr_v1.py` | Fixes out-of-range 6502 branches in the source |
| `tela40_v1.py` | Checks, in all 3 languages, that no text is longer than 40 columns |
| `tools/pb_host_v1.py`, `tools/atpg_host.py` | Tests on a real Apple IIe through the Super Serial Card (serial bridge v7 + the AppleTree loader) |
| `LEIA-ME_PRODBOOT_v3_en.pdf` ([.md](LEIA-ME_PRODBOOT_v3_en.md)) | Full documentation in English |

The bootblock comes from the `BOOTBLOCK` file (in the program's folder) or from the built-in copy. PRODOS, BASIC.SYSTEM and QUIT.SYSTEM are looked for in the program's folder and in the root of its volume.

The predecessor, **INSTBOOT.SYSTEM v1–v4**, is in [`arquivo/`](arquivo).

### An old disk that asks for an "ENHANCED APPLE IIE"

ProDOS 2.0.x requires an Enhanced IIe or newer. On a **non-Enhanced IIe** (original 6502), the disk stops with `REQUIRES ENHANCED APPLE IIE OR LATER`. To replace its ProDOS with 2.4.3, which works on both:

1. Boot from the program's disk (`prodboot_v3.po`), **not** from the old disk.
2. Keep the old disk as the second volume.
3. On the menu: **2**, select the old disk, `<WHOLE VOLUME>`, **1** (PRODOS + BASIC.SYSTEM), and answer **Y** to replace both files.
4. Boot from the old disk. Its other files are still there.

The program on the disk must also run on a 6502: changing ProDOS does not fix a program that needs a 65C02.

## PRODBOOT (PC) — [`PC/`](PC) folder — frozen at v4

It gets no new versions, but it is still useful for `.NIB`, DiskCopy and 32 MB images, which the Apple II program does not handle. A single executable already contains the bootblock, **PRODOS 2.4.3**, **BASIC.SYSTEM 1.7** and **QUIT.SYSTEM** (which starts Bitsy Bye). Its screens are in Portuguese; the English documentation translates its questions.

| Executable | For |
|---|---|
| [`PC/bin_v4/PRODBOOT.EXE`](PC/bin_v4/PRODBOOT.EXE) | 16-bit MS-DOS (real DOS, FreeDOS, DOSBox) |
| [`PC/bin_v4/PRODBOTW.EXE`](PC/bin_v4/PRODBOTW.EXE) | Windows (Win32 console; 64-bit Windows does not run 16-bit DOS programs) |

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

What it does:
1. **Recognizes the format** of the image:
   - `.PO`, `.HDV` and `.IMG`, up to 32 MB;
   - `.DSK` and `.DO` (a `.DSK` can be in either order; the program tests it and decides);
   - `.2MG` (DOS, ProDOS or nibble order);
   - DiskCopy 4.2;
   - `.NIB`.
2. **Writes the bootblock.** If there is already a different ProDOS bootblock, it asks before replacing it.
3. **Checks PRODOS and BASIC.SYSTEM.** For any that are missing, it checks the space (blocks and root directory entries) and offers the options that fit:
   - 1) PRODOS + BASIC.SYSTEM: 56 blocks
   - 2) PRODOS + **Bitsy Bye**: 36 blocks
   - 3) PRODOS only: 35 blocks, when the disk already has its own `.SYSTEM`
4. **Creates new images** (`/C` empty, `/CB` bootable), already formatted for ProDOS:
   - 140K, 800K or a **32 MB hard disk**;
   - in any format it can read; the format comes from the file extension.

Full documentation: [`PC/LEIA-ME_PC_v4_en.pdf`](PC/LEIA-ME_PC_v4_en.pdf) ([.md](PC/LEIA-ME_PC_v4_en.md)).

---

## Building and testing

- **PRODBOOT.SYSTEM (Apple II):** [cc65](https://github.com/cc65/cc65) and [AppleCommander](https://github.com/AppleCommander/AppleCommander).
- **PRODBOOT (PC):** [Open Watcom v2](https://github.com/open-watcom/open-watcom-v2). To generate `embed_v4.h`, use the `ProDOS_2_4_3.po` image from [releases.prodos8.com](https://releases.prodos8.com) (it is not in the repository).
- **PRODBOOT (PC) tests:** the [emu2](https://github.com/dmsc/emu2) DOS emulator + AppleCommander. There are 21 groups of cases, all passing:
  - all formats;
  - real `.NIB` and `.2MG` images, including 32 MB;
  - DiskCopy;
  - not enough space and full root directory;
  - the Bitsy Bye options;
  - image creation in 14 combinations of format and size, each one empty, with BASIC.SYSTEM and with Bitsy Bye.
- **PRODBOOT.SYSTEM tests:** a 6502 simulator (py65) with the MLI emulated on real ProDOS volumes. There are 15 scenarios:
  - creation in every type;
  - options 1/2/3/6 on a whole volume and on `.PO`, `.DSK` and `.2MG` images (ProDOS and DOS order);
  - errors, not enough space and full root;
  - choosing what boots;
  - a device that does not keep block 0;
  - browsing and scrolling;
  - source equal to target;
  - English and Spanish.

  AppleCommander checks every volume and every image. In addition, v2 was **tested on a real Enhanced Apple IIe**, loaded and driven through the Super Serial Card.

The exact commands are in each tool's documentation.

**PRODBOOT.SYSTEM v3 runs on a real Apple IIe, Enhanced and non-Enhanced; it still has to be tested on a II+.** On the Enhanced one, it was tested in all three languages. On the **non-Enhanced** one (original 6502, December 23, 2026), option 2 replaced ProDOS 2.0.3 on a disk with 2.4.3; the disk, which used to stop halfway through booting, now boots and reads and writes without errors. The Windows version of PRODBOOT has only been compiled, not run yet.

## Credits and origin of the built-in files

Developed by [Tabajara Labs](https://tabalabs.com.br).

- **Bootblock:** Apple Computer code. It has been the same, byte for byte, since ProDOS 8 1.x; the ones in ProDOS 8 V1.9 and 2.4.3 are identical.
- **PRODOS 2.4.3, BASIC.SYSTEM 1.7 and QUIT.SYSTEM** (built into PRODBOOT for PC): a version of ProDOS 8 maintained by the community (John Brooks and contributors, [github.com/ProDOS-8](https://github.com/ProDOS-8)), derived from Apple's ProDOS 8. **It is not an official Apple version**; Apple ended support for ProDOS more than two decades ago.
- These files are included by the author of the project, who takes responsibility for distributing them. Apple released ProDOS for non-commercial use decades ago.

## History

- **INSTBOOT v1** — single flow; bootblock copied from the source disk.
- **INSTBOOT v2** — menu with two options (bootblock / system files).
- **INSTBOOT v3** — bootblock built in or in a file; option to capture a bootblock; bootblock validation; runs from any volume/folder.
- **PRODBOOT v1** (PC) — disk image as a parameter; several formats; PRODOS 2.4.3, BASIC.SYSTEM and Bitsy Bye built in.
- **INSTBOOT v4** — options 4 and 5: create a floppy image (`.PO`/`.DSK`/`.2MG`, 140K/800K), empty or bootable.
- **PRODBOOT v2** (PC) — creates empty or bootable images of 140K, 800K and 32 MB (hard disk), in every format.
- **v4 (alignment)** — PRODBOOT goes from v2 to v4, matching INSTBOOT's numbering.
- **PRODBOOT.SYSTEM v1** (Apple II, November 29, 2026) — new name and numbering restarted; development for the Apple II only. It adds:
  - a volume and folder browser;
  - options 1, 2, 3 and 6 on a whole volume or an image file;
  - a new option 6 (information);
  - option 2 with BASIC.SYSTEM, Bitsy Bye or PRODOS only;
  - new images in any folder.

  INSTBOOT v1–v4 goes to `arquivo/`, and PRODBOOT for PC is frozen at v4.
- **PRODBOOT.SYSTEM v2** (Apple II, November 29, 2026, tested on a real IIe):
  - fast image creation, with 16 KB of zeros at a time and a track cache (140K in about 10 s);
  - image type fixed (v1 always created an 800K .2MG on a real Apple);
  - space and full root checked before creating;
  - bootblock checked after writing;
  - choice of which `.SYSTEM` boots;
  - texts and look revised, browser no longer flickers;
  - bootable program disk, with PRODOS, BASIC.SYSTEM and Bitsy Bye.
- **PRODBOOT.SYSTEM v3** (Apple II, November 29, 2026, tested on real IIe machines, Enhanced and non-Enhanced): Portuguese, English and Spanish in the same program (keys P, E, S on the menu); system files copied 512 bytes at a time; never copies a file over itself; shorter questions.

## License

Original content under **CC BY‑NC 4.0**: free to use, including in other projects, **as long as you credit the source (Tabajara Labs)** and **for non-commercial purposes**. Details in [`LICENCA_en.md`](LICENCA_en.md); legal text in `LICENSE`. Third-party material keeps its original licenses.
