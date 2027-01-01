# SM-G9980-BakaSU-SuSFS
Samsung Galaxy S21 Ultra (SM-G9980)


For firmware **G9980ZCU2AUDD** only (kernel 5.4.61). Bootloader must be unlocked.

## Build
Actions → **Build kernel** → **Run workflow**. Download the artifact and unzip it once.

## Flash
Either file contains the same kernel:
- **`…-AnyKernel3.zip`**: flash it from the BakaSU manager's AnyKernel3 option,
  then reboot. Don't unzip it.
- **`….tar`**: flash it in Odin's AP slot. Use this if the phone doesn't boot.

| Input | Meaning |
|---|---|
| `bakasu_ref` | BakaSU branch, tag or commit. Last booted: `177b0144` |
| `susfs_ref` | Empty uses the bundled SuSFS v2.4.0 (booted). Otherwise a susfs4ksu ref |
| `allow_susfs_hook_changes` | Build even though upstream's kernel hooks changed |

Needs the three files in the `source` release: firmware source zip, stock
`boot.img.lz4`, and the clang r383902 archive.

## Updates
- **BakaSU:** picked up automatically (weekly, or run it by hand). A failed build
  means the new version needs porting work.
- **SuSFS:** only partly automatic. Official SuSFS doesn't support this kernel, so
  `patches/` holds a hand-made 5.4 port. The weekly `susfs-watch` job fails when
  upstream changes. If only `susfs.c` and the headers changed, `susfs_ref` may
  just work. If the kernel hooks changed, they must be ported by hand.

## Before flashing
A successful build is not a boot test. Keep a known-good `.tar` and the stock
`boot.img` at hand. Use a BakaSU manager that matches the kernel's version.
