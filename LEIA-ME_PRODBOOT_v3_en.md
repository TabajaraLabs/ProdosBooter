# PRODBOOT.SYSTEM — makes ProDOS disks and images bootable on the Apple II

*[Português](LEIA-ME_PRODBOOT_v3.md)*

Current program version: **v3** (November 29, 2026)

PRODBOOT is the successor of **INSTBOOT.SYSTEM v4**, whose versions v1 to v4 are in `arquivo/`. The numbering restarted at v1 along with the new name. It is a ProDOS 8 utility (6502) that runs on the Apple II+, IIe, IIc and IIgs. It works from **any volume and any folder**: a 5.25" floppy, an 800K disk or a 32 MB partition (CFFA, Floppy Emu HD, BOOTI etc.), including a partition that does not boot yet.

**The program always starts in Portuguese. Press E on the main menu for English.**

New in **v3** (tested on a real Apple IIe, through the serial port):
- **Three languages in the same program: Portuguese, English and Spanish.** The last line of the main menu shows `(P)ORTUGUES  (E)NGLISH  E(S)PANOL`, and the keys **P**, **E** and **S** change the language at once: menus, questions, messages and errors. All texts fit in 40 columns; a tool (`tela40_v1.py`) checks this in the three languages.
- **System files copied a little at a time.** PRODOS, BASIC.SYSTEM and QUIT.SYSTEM go from source to target 512 bytes at a time, without loading the whole file into memory. This freed the 20 KB that the languages take.
- **Never copies a file over itself.** If source and target are the same file, it says *IT IS THE SOURCE FILE ITSELF* and skips it.
- **Shorter (Y/N) questions**, so the line does not wrap.
- The program grew from 15 KB to 22.7 KB ($2000-$78BC).

New in v2 (tested on a real Apple IIe, through the serial port):
- **Much faster image creation.** A 140K image takes about **10 s** on a 32 MB volume, measured on the IIe. What changed:
  - the zeros go in 16 KB pieces (9 writes instead of 280);
  - the contents go through a **track cache** (4 KB) instead of block-by-block round trips;
  - ProDOS calls dropped from about 550 to about 55.
- **Fix:** in v1, the chosen image type was changed on a real Apple and the image always came out as an **800K .2MG**. Cause: the ROM's new-line routine returns $8D in the accumulator.
- **Space checked before creating.** Before creating an image, the program checks:
  - the space on the volume (data, indexes and a margin);
  - whether the volume's root has a free entry.
- **Bootblock checked after writing.** The program reads block 0 back. Devices that do not keep block 0 (such as `/RAM`) now give an error instead of a false "written".
- **Choosing which `.SYSTEM` boots** the disk:
  - in option 6, a list of the `.SYSTEM` files in the root;
  - in option 2, an offer to put the installed launcher first.
- **Look:**
  - more compact menu, with the Tabajara Labs credit;
  - bootblock shown as `PRODOS (STANDARD)`;
  - slot/drive aligned in the list of volumes;
  - the browser no longer flickers;
  - no line is longer than 40 columns.
- **Test mode through the serial port**, for debugging: it only turns on if the v2 serial loader is in memory.

New in v1, compared with INSTBOOT v4:
- **Volume and folder browser.**
- Options 1, 2, 3 and 6 work on a **whole volume** or on an **image file** (`.PO`, `.DO`, `.DSK`, `.2MG`, `.2IMG`, `.HDV`) stored in any folder.
- New images can be created **in any folder**, not only in the root.

## Main menu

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

The II+ has no lowercase letters or accents, so everything is in uppercase without accents.

1. **Install bootblock**: writes the boot code (block 0, the 2 boot sectors, 512 bytes) to the target.
2. **Add system files**: writes one of these combinations to the root of the target:
   - `PRODOS` + `BASIC.SYSTEM`;
   - `PRODOS` + **Bitsy Bye** (`QUIT.SYSTEM`);
   - `PRODOS` only.
3. **Capture bootblock**: reads block 0 of the target and saves it as the file `BOOTBLOCK` in the program's folder. From then on, that is the bootblock in use.
4. **Create empty disk image**: creates a floppy **image file** (`.PO`, `.DSK` or `.2MG`, 140K or 800K), already formatted for ProDOS, in the folder you choose.
5. **Create bootable disk image**: the same, already with the bootblock, `PRODOS` and either `BASIC.SYSTEM` or Bitsy Bye.
6. **Information**: shows the following about the target:
   - free blocks;
   - state of the bootblock;
   - whether the system files are there, and their version;
   - which `.SYSTEM` boots the disk, with the option of changing it.

## The browser

In options 1, 2, 3 and 6, it selects the **target**. In options 4 and 5, it selects the **folder** where the image will be created.

```
CHOOSE THE VOLUME OR THE IMAGE FILE
/HD/IMG
----------------------------------------
  T1.PO
> T2.DSK
  T3.2MG
----------------------------------------
ARROWS: MOVE  RETURN: SELECT  ESC: BACK
```

| Key | What it does |
|---|---|
| ↑ ← or `I` `J` | moves up the list |
| ↓ → or `M` `K` | moves down the list (all four arrows work, including on the Apple II+, which only has ← and →) |
| RETURN | opens the volume/folder, or selects the item |
| ESC | goes back one level; in the list of volumes, back to the menu |
| `R` | reads the list of volumes again (after changing a floppy) |

What appears at each level:
- **First level:** the on-line volumes, with slot and drive aligned in a column.
- **Inside a volume or folder:** the subfolders (with `/` before and after the name) and, when selecting a target, only the files with an image extension.
- **Special line `<WHOLE VOLUME>`:** at the top of a volume's root; selects the whole volume as the target.
- **Special line `<SAVE HERE>`:** in options 4 and 5, at the top of each folder; selects the current folder.

The list shows 16 lines at a time and scrolls when the cursor goes past the edge. It holds up to 190 items per folder. The screen is redrawn in place, without clearing, so it does not flicker.

```
CHOOSE THE VOLUME OR THE IMAGE FILE
ON-LINE VOLUMES
----------------------------------------
> SAN32             S7,D1
  TOTAL.REPLAY      S7,D2
  PRODBOOT          S5,D1
----------------------------------------
ARROWS: MOVE  RETURN: SELECT  ESC: BACK
```

## Targets: whole volume or image file

| Target | How the program writes |
|---|---|
| **Whole volume** | The bootblock goes through `WRITE_BLOCK`, to block 0. The files go through ProDOS itself (`CREATE`/`WRITE`), as in INSTBOOT v4. This way the bitmap ProDOS keeps in memory stays correct. |
| **Image file** | The program has its own ProDOS file system routines: root directory, bitmap and seedling/sapling files. It reads and writes the image file **one track (8 blocks, 4 KB) at a time**, in a cache. A requested block falls in the cached track, and the track only goes back to the file when another one is needed, after each file written and on closing. In DOS order, each block becomes two sectors of the same track, put together in memory. ProDOS only sees an ordinary file being changed. |

Recognized image formats. The contents decide the format, not just the extension:

| Format | How it is recognized |
|---|---|
| **2IMG** (`.2MG`, `.2IMG`) | `2IMG` header. Uses the start and length of the data given in the header. Accepts ProDOS and DOS order. |
| **140K** (`.DSK`, `.DO`, `.PO`) | A 143,360-byte file. The program tests both orders (ProDOS and DOS) and keeps the one with a valid ProDOS directory in block 2. |
| **ProDOS order** (`.PO`, `.HDV`) | Any other size that is a multiple of 512 bytes (800K, hard disk etc.), up to 16 MB (the limit of a ProDOS file). |
| **`.NIB`** (232,960 bytes) | Refused: *.NIB IMAGES NOT SUPPORTED*. |
| **Others** (DiskCopy and odd sizes) | Refused: *UNSUPPORTED FORMAT*. |

In every case, block 2 must have a valid ProDOS volume directory. For `.NIB`, DiskCopy or 32 MB images, use PRODBOOT for PC (v4, `PC/` folder, frozen).

## Where the bootblock comes from

In order of priority:

1. The **`BOOTBLOCK` file** in the program's folder (512 bytes). Option 3 saves it as BIN.
2. The **built-in copy**: Apple's standard bootblock, taken from a ProDOS 8 **V1.9** disk. It looks for the `PRODOS` file in the root and shows `*** UNABLE TO LOAD PRODOS ***` if it is not there.

Both are **validated**: the 1st byte must be `$01` and the block must contain the text `PRODOS`. The block 0 that AppleCommander writes also starts with `$01`, but only shows a message and loads nothing. An invalid `BOOTBLOCK` is ignored, with a warning.

The ProDOS bootblock is **generic**: it works for the Disk II and for any block device (SmartPort, CFFA, 3.5", hard disk).

## Where PRODOS, BASIC.SYSTEM and QUIT.SYSTEM come from

1. From the **program's folder** (current prefix);
2. if they are not there, from the **root of the program's volume**.

At startup the program **only locates** the files and notes their size and attributes. When it is time to write, it opens the file and copies it **512 bytes at a time**: there is no practical size limit and it uses almost no memory.

`QUIT.SYSTEM` (56 bytes, from ProDOS 2.4) is the launcher for **Bitsy Bye**. The program itself is inside `PRODOS` 2.4.

## The program's disk (`prodboot_v3.po`)

A **bootable** 140K floppy image (ProDOS order). It has the standard bootblock and, in this directory order:

| File | Size | What it is |
|---|---|---|
| `PRODOS` | 17,128 bytes, 35 blocks | ProDOS 2.4.3 (community version, not official Apple) |
| `PRODBOOT.SYSTEM` | 22,717 bytes | The program. It is the 1st `.SYSTEM`, so it **starts by itself at boot** |
| `BASIC.SYSTEM` | 10,240 bytes | BASIC.SYSTEM 1.7 |
| `QUIT.SYSTEM` | 56 bytes | Starts Bitsy Bye |

When you boot from it, PRODBOOT finds the three system files in the root. ESC on the menu exits to Bitsy Bye. If you prefer the disk to boot into BASIC, use option 6: *CHANGE THE BOOT PROGRAM*.

## How to use it

1. Copy `PRODBOOT.SYSTEM` to any folder, for example `/HD32/UTIL/`. Keep `PRODOS`, `BASIC.SYSTEM` and `QUIT.SYSTEM` in the same folder or in the root of that volume.
2. Run the program: from Bitsy Bye, or with `-PRODBOOT.SYSTEM` in BASIC.SYSTEM. With BASIC.SYSTEM, first set the `PREFIX` to the program's folder.
3. The first screen shows the program's folder, the bootblock in use and where each system file was found. Press a key to go to the menu, and **E** for English.

### Option 1 — install bootblock
- After writing, it reads block 0 back and compares. If the device did not keep it, it shows *BLOCK 0 IS NOT KEPT HERE* (see Limits).
- Target with no boot code, or with a formatter's block 0: asks *WRITE THE BOOTBLOCK*.
- Target with the same bootblock as the one in use: says so and writes nothing.
- Target with another ProDOS bootblock: asks whether to replace it.
- After writing, it warns you if `PRODOS` is missing from the root.
- The target can be the **program's own volume**. This is how you make the 32 MB partition where PRODBOOT lives bootable.

### Option 2 — add system files
You choose between `PRODOS + BASIC.SYSTEM`, `PRODOS + BITSY BYE (QUIT.SYSTEM)` and PRODOS only (ESC cancels).
- Only the combinations whose files were found are shown.
- If the target has no ProDOS bootblock, it offers to install it too.
- If a file already exists, it asks whether to replace it (it unlocks the file before deleting it).
- It keeps the type, aux type, permissions and dates of the originals.
- **Image:** before writing anything, the program works out the space needed. It counts the blocks of the new files, minus those of the files to be replaced, and the free root directory entries. If it does not fit, it shows how many blocks are needed and how many there are, with *NOT ENOUGH SPACE ON TARGET*, and the image is not changed.
- **Volume:** writes through ProDOS. If the disk fills up, it shows *DISK FULL* and deletes the incomplete file.
- At the end, if the `.SYSTEM` that boots the disk is not the launcher you chose, it says which one boots and asks whether to make yours the boot program. If you answer Y, the two entries swap places in the directory. At boot, ProDOS runs the **first** `SYS` file whose name ends in `.SYSTEM`.

### An old disk that asks for an "ENHANCED APPLE IIE"

ProDOS 2.0.x requires an Enhanced IIe or newer. On a **non-Enhanced IIe** (original 6502), the disk stops with `REQUIRES ENHANCED APPLE IIE OR LATER`. To replace its ProDOS with 2.4.3, which works on both:

1. Boot from the program's disk (`prodboot_v3.po`), **not** from the old disk.
2. Keep the old disk as the second volume.
3. On the menu: **2**, select the old disk, `<WHOLE VOLUME>`, **1** (PRODOS + BASIC.SYSTEM), and answer **Y** to replace both files.
4. Boot from the old disk. Its other files are still there.

The program on the disk must also run on a 6502: changing ProDOS does not fix a program that needs a 65C02.

### Option 3 — capture bootblock
- Reads block 0 of the target, which can be a volume or an image. If it is not a valid ProDOS boot block, it refuses with *BLOCK 0 IS NOT PRODOS BOOT*.
- Asks for confirmation, starts using that block and saves it as `BOOTBLOCK` in the program's folder. If the file already exists, it asks whether to replace it.

### Options 4 and 5 — create a disk image
1. In the browser, open the folder you want and select `<SAVE HERE>`.
2. **File name**, without extension:
   - up to 11 characters, starting with a letter, only letters, digits and periods;
   - lowercase becomes uppercase;
   - RETURN with no name cancels.
3. **Type:**

   | Key | File | Size | Organization |
   |---|---|---|---|
   | 1 | `.PO` | 140K (5.25") | ProDOS order |
   | 2 | `.DSK` | 140K (5.25") | DOS order |
   | 3 | `.2MG` | 140K (5.25") | 2IMG, ProDOS order, 64-byte header |
   | 4 | `.PO` | 800K (3.5") | ProDOS order |
   | 5 | `.2MG` | 800K (3.5") | 2IMG, ProDOS order |

4. **Volume name** inside the image: RETURN uses the same name as the file.
5. Option 5 only: **PRODOS + BASIC.SYSTEM** or **PRODOS + Bitsy Bye**. If only one of the launchers is available, it is used without asking.
6. Summary and **confirmation**. If the file already exists, it asks whether to replace it (it unlocks the file before deleting it).
7. **Space check, before deleting or creating anything:**
   - The volume must have room for the whole file: data, plus 1 block for the 2IMG header, plus the index blocks, plus 1 spare block for the folder. The blocks of a replaced file count as free. If it does not fit, it shows:
     ```
     NOT ENOUGH SPACE ON THE VOLUME:
     NEEDS n BLOCKS, HAS m.
     ```
   - If the folder is the volume's **root**, it must have a free entry. The root has a fixed size, usually 51 entries; a subfolder grows by itself. If the root is full, it shows *THE VOLUME ROOT IS FULL … CHOOSE A FOLDER*.

What goes inside the image:
- **Block 0:** the bootblock in use. Even an empty image gets the bootblock.
- **Blocks 2–5:** root directory, with the volume name and the date/time from the ProDOS clock.
- **Block 6:** bitmap.
- **Option 5:** `PRODOS` and the launcher, from block 7.

| Image | Free blocks — empty | With BASIC.SYSTEM | With Bitsy Bye |
|---|---|---|---|
| 140K | 273 | 217 | 237 |
| 800K | 1593 | 1537 | 1557 |

The files get these ProDOS types:
- `.PO` and `.DSK`: BIN ($06);
- `.2MG`: $E0 with aux $0130, the type registered for 2IMG.

The target volume needs room for the whole file:
- 140K: about 283 blocks;
- 800K: about 1,608 blocks.

If it still runs out of space, *DISK FULL* appears and the incomplete file is deleted. While writing, a dot appears every 64 blocks.

**Time**, measured on an Apple IIe with a 140K `.PO` image on a 32 MB volume:

| Phase | Time |
|---|---|
| Zeros | 8.8 s |
| Bootblock, directory, bitmap | 0.6 s |
| Closing | 0.3 s |
| **Total** | **9.7 s** |

A **bootable** 140K image (PRODOS + BASIC.SYSTEM), v3: zeros 8.8 s, contents 6.5 s (including reading the 56 blocks of the system files), total **15.4 s**.

Almost all the time is the device writing the 280 blocks of zeros (about 30 ms per block). The program's own part takes less than 1 s.

### Option 6 — information
For example, on a IIe:
```
TARGET: VOLUME /SAN32 (S7,D1)
VOLUME: /SAN32  (62720 BLOCKS)

FREE BLOCKS:  49535
BOOTBLOCK    : PRODOS (STANDARD)
PRODOS       : PRESENT (V2.4.2)
BASIC.SYSTEM : PRESENT
QUIT.SYSTEM  : PRESENT
BOOTS        : QUIT.SYSTEM

CHANGE THE BOOT PROGRAM (Y/N)? Y
  A) QUIT.SYSTEM
  B) ATPG.SYSTEM
  C) BASIC.SYSTEM
WHICH (ESC=NONE)? C
  DONE: NOW IT BOOTS BASIC.SYSTEM.
```
- **BOOTBLOCK:**
  - `PRODOS (STANDARD)` when block 0 is Apple's standard bootblock. ProDOS boot code has been the same since 1.x.
  - `PRODOS (VARIANT)` if it is another valid ProDOS boot block.
  - `NOT A PRODOS BOOT` or `NONE` in the other cases.
- **BOOTS:** shows which `.SYSTEM` ProDOS runs at boot. If there is more than one in the root, the program offers to change it. The change swaps the two entries in the directory: the one you choose becomes the first, and the old one takes its place.
  - This is about the **boot**. When you exit a program (QUIT), ProDOS 2.4 goes to Bitsy Bye.

The PRODOS version is read from the file itself, by looking for the text `PRODOS 8 V…` or `PRODOS V…`.

## Limits and notes

- Only volumes that `ON_LINE` recognizes as ProDOS are shown.
- The bootblock reads only the **first 4 blocks of the root directory** (51 entries) to find `PRODOS`. In a very full root, the copied file may land beyond that.
- PRODBOOT only writes files to the **root** of images. In an image's root, the files it writes are seedling or sapling, up to 128 KB. To delete a replaced file, it also understands the tree format.
- Longest ProDOS full path: 64 characters.
- **ProDOS `/RAM`:** it does not keep blocks 0 and 1. Besides, you cannot boot from `/RAM`. Option 1 shows *BLOCK 0 IS NOT KEPT HERE*.
- **Large images:** a ProDOS file has at most 16 MB, so there is no such thing as a 32 MB image inside a ProDOS volume.
- **Tested on a real Enhanced Apple IIe** (through the Super Serial Card and the serial loader), with volumes on BOOTI and CFFA.
- **Tested on a real non-Enhanced Apple IIe** (original 6502) on December 23, 2026: starting the program and option 2 on a whole volume. The program only uses 6502 instructions. Not tested on a II+ yet.

### Memory map
```
$0800-$0BFF  ProDOS I/O buffer (image file)
$0C00-$0DFF  bootblock in use
$0E00-$0FFF  block 0 of the target
$1000-$10FF  ON_LINE buffer
$1100-$11FF  program folder, root, target, pathname
$1200-$13FF  bitmap (1 block at a time)
$1400-$15FF  directory block
$1600-$17FF  index block
$1800-$1BFF  work blocks A and B
$1C00-$1FFF  ProDOS I/O buffer (source and folders)
$2000-$78BC  program (22,717 bytes, with the texts in all 3 languages;
             limit $8FFF)
$9000-$9FFF  browser items (190 x 20 bytes) / cache for 1 track
             of the image file (never both at the same time)
$A000-$AFFF  4 KB of zeros (image creation)
$B000-$B13F  names of the .SYSTEM files (choosing what boots)
(copying the system files only uses work block B, $1800)
```

### Building
```
ca65 prodboot_v3.s -o prodboot_v3.o -l prodboot_v3.lst
ld65 -C prodboot.cfg prodboot_v3.o -o PRODBOOT_v3.SYSTEM -m prodboot_v3.map
java -jar AppleCommander-ac.jar -pro140 prodboot_v3.po PRODBOOT
java -jar AppleCommander-ac.jar -p prodboot_v3.po PRODOS SYS 0x0000 < PRODOS
java -jar AppleCommander-ac.jar -p prodboot_v3.po PRODBOOT.SYSTEM SYS 0x2000 < PRODBOOT_v3.SYSTEM
java -jar AppleCommander-ac.jar -p prodboot_v3.po BASIC.SYSTEM SYS 0x2000 < BASIC.SYSTEM
java -jar AppleCommander-ac.jar -p prodboot_v3.po QUIT.SYSTEM SYS 0x2000 < QUIT.SYSTEM
```
Then copy `bootblock.bin` to block 0 of the image, the first 512 bytes of the file. AppleCommander writes a block there that only shows a message. PRODOS, BASIC.SYSTEM and QUIT.SYSTEM come from the ProDOS 2.4.3 disk (`ProDOS_2_4_3.po`, from releases.prodos8.com).
`bootblock.bin` must be in the source folder, because it is included with `.incbin`. On the Apple II, the file must be named `PRODBOOT.SYSTEM`.

### Tests
Command: `python3 testa_prodboot_v3.py`. It needs:
- `pip install py65`;
- AppleCommander;
- `prodosvol.py` and `bootblock.bin` in the same folder;
- `PC/embed_v4.h`, which provides the real PRODOS 2.4.3, BASIC.SYSTEM 1.7 and QUIT.SYSTEM.

The test runs the real binary on an emulated 6502 CPU. The simulator's volumes are **actual ProDOS images** (`prodosvol.py`), and the ROM routines imitate the Apple's: for example, CROUT returns $8D in the accumulator, which caught the image type bug. After each scenario, **AppleCommander** checks the volume and the images. The output is in `teste_prodboot_v3_saida.txt`, with all 15 scenarios OK:

- **A** — options 4 and 5 in every type (.PO/.DSK/.2MG 140K, .PO/.2MG 800K): empty, with BASIC.SYSTEM and with Bitsy Bye, in a subfolder. AppleCommander checks each image: name, size, free blocks, files byte for byte, block 0 and 2IMG header.
- **B** — options 1, 2 and 6 on `.PO`, `.DSK` (DOS order) and `.2MG` images, replacing PRODOS.
- **C** — whole volume as the target.
- **D** — bootblock capture.
- **E** — errors: `.NIB`, odd size, image without space and protected volume.
- **F** — creating 800K on a 140K disk: *NOT ENOUGH SPACE* before creating.
- **G** — browsing.
- **H** — replacing an existing, locked image.
- **I** — scrolling with 25 images.
- **J** — 2IMG in DOS order.
- **K** — choosing what boots in option 6 and in option 2. AppleCommander checks the final directory order.
- **L** — full volume root (51 files).
- **M** — a device that does not keep block 0 (such as `/RAM`).
- **N** — installing on the program's own volume (the source is the target: skipped) and copying from a subfolder to the root.
- **O** — English and Spanish: menu, browser and information.

`tela40_v1.py` runs a tour of the program in the three languages with an emulated 40x24 screen and lists the lines that filled the 40 columns. All of them should be intentional (dashes, title and the "(PRODOS + …)" line).

### Test on a real Apple IIe, through the serial port
It uses the same setup as AppleTree: a Super Serial Card in slot 1, the v2 loader at $0300 and the v7 serial bridge on the PC.
1. Start the serial bridge on the PC.
2. On the IIe, run the loader: `IN#1`, `PR#1`, `BLOAD ATLOADER`, `CALL -151`.
3. Commands go in `envio\*.txt` files. `#atpg` uses `tools\atpg_host.py`, which calls `tools\pb_host_v1.py`. Example:
   ```
   #raw
   #atpg upload PRODBOOT_v3.SYSTEM
   #atpg run
   #pause 5
   #atpg keys {RET}{WAIT}4{WAIT}{SNAP}
   ```

With the loader in memory, PRODBOOT turns on its **test mode**:
- keys also arrive through the serial port (`{UP} {DOWN} {RET} {ESC}`, letters);
- `{SNAP}` captures the 40-column screen;
- `{TIME}` measures the phases of image creation from the marks the program sends (A start, Z zeros, C contents, F end);
- `^\` and Ctrl-Reset go back to the loader.

Without the loader in memory, none of this exists.

## History
- **INSTBOOT v1–v4** (in `arquivo/`) — bootblock, system files, capture and creation of floppy images; on-line volumes only.
- **PRODBOOT v1** (November 29, 2026) — new name and numbering restarted:
  - browser;
  - options 1, 2, 3 and 6 on a whole volume or an image file (`.PO`/`.DO`/`.DSK`/`.2MG`/`.HDV`);
  - option 6 (information);
  - option 2 with a choice of BASIC.SYSTEM, Bitsy Bye or PRODOS only;
  - new images in any folder;
  - system files read when needed;
  - 13 KB program.

  (PRODBOOT for PC v1–v4 is a different program, discontinued and frozen in the `PC/` folder.)
- **PRODBOOT v2** (November 29, 2026, tested on a real Apple IIe):
  - fast image creation (16 KB of zeros at a time, track cache);
  - image type fixed (v1 always created an 800K .2MG on a real Apple);
  - space and full root checked before creating;
  - bootblock read back after writing;
  - choice of which `.SYSTEM` boots;
  - menu and texts revised, slot/drive aligned, browser no longer flickers;
  - test mode through the serial port.
- **PRODBOOT v3** (November 29, 2026, tested on a real Apple IIe):
  - Portuguese, English and Spanish in the same program, chosen on the last line of the menu (keys P, E, S);
  - system files copied 512 bytes at a time, without a 20 KB buffer;
  - never copies a file over itself;
  - shorter (Y/N) questions;
  - the idea of building in compressed PRODOS and BASIC.SYSTEM was dropped.
