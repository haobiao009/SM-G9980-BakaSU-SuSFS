#!/usr/bin/env bash
# Builds the BakaSU + SuSFS kernel for SM-G9980 (G9980ZCU2AUDD).
#   BAKASU_REF  branch, tag or commit of Baka-SU/BakaSU        (default: main)
#   SUSFS_REF   ref of simonpunk/susfs4ksu; empty = bundled copy
#   ALLOW_SUSFS_HOOK_CHANGES=true  build even if upstream's kernel hooks changed
#   INPUTS      folder with the three input files (downloaded if missing)
set -euo pipefail
REPO=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$REPO/work}
INPUTS=${INPUTS:-$WORK/inputs}
BAKASU_REF=${BAKASU_REF:-main}
SUSFS_REF=${SUSFS_REF:-}
ASSETS=${ASSETS:-https://github.com/${GITHUB_REPOSITORY:-haobiao009/SM-G9980-BakaSU-SuSFS}/releases/download/source}
SOURCE_ZIP=G9980ZCU2AUDD.zip
BOOT_LZ4=boot.img.lz4
AK3_REF=41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1   # osm0sis/AnyKernel3
CLANG_TGZ=linux-x86-refs_tags_android-11.0.0_r3-clang-r383902.tar.gz
step() { echo; echo "=== $* ==="; }

mkdir -p "$WORK" "$INPUTS" "$WORK/dist"
rm -rf "$WORK/kernel" "$WORK/nest" "$WORK/bakasu" "$WORK/susfs" "$WORK/ak3" "$WORK/dist"/*

step "Inputs"
for f in $SOURCE_ZIP $BOOT_LZ4 $CLANG_TGZ; do
  [ -f "$INPUTS/$f" ] || curl -fL --retry 3 -o "$INPUTS/$f" "$ASSETS/$f"
done
lz4 -dqf "$INPUTS/$BOOT_LZ4" "$WORK/stock-boot.img"
if [ ! -x "$WORK/clang/bin/clang" ]; then
  mkdir -p "$WORK/clang"; tar -xzf "$INPUTS/$CLANG_TGZ" -C "$WORK/clang"
fi

step "Samsung kernel source"
mkdir -p "$WORK/nest" "$WORK/kernel"
unzip -q "$INPUTS/$SOURCE_ZIP" -d "$WORK/nest"
unzip -q "$(find "$WORK/nest" -name '*Opensource.zip' | head -1)" -d "$WORK/nest/os"
tar -xzf "$WORK/nest/os/Kernel.tar.gz" -C "$WORK/kernel"
overlay=$(find "$WORK/nest" -type d -name Kernel -not -path '*/os/*' | head -1)
cp -rf --remove-destination "$overlay/." "$WORK/kernel/"

step "BakaSU ($BAKASU_REF)"
git clone -q https://github.com/Baka-SU/BakaSU "$WORK/bakasu"   # full history: used for the version number
git -C "$WORK/bakasu" checkout -q "$BAKASU_REF"
BAKASU_SHA=$(git -C "$WORK/bakasu" rev-parse --short=8 HEAD)

step "Patches"
cd "$WORK/kernel"
patch -p1 --no-backup-if-mismatch < "$REPO/patches/kernel-bakasu-susfs.patch"
ln -s ../../bakasu/kernel drivers/kernelsu

UP="$REPO/susfs/upstream"
if [ -n "$SUSFS_REF" ]; then
  git clone -q https://gitlab.com/simonpunk/susfs4ksu.git "$WORK/susfs"
  git -C "$WORK/susfs" checkout -q "$SUSFS_REF"
  P="$WORK/susfs/kernel_patches"
  if ! diff -u "$UP"/50_*.patch "$P"/50_add_susfs_in_gki-android12-5.10.patch > "$WORK/dist/susfs-hook-changes.diff"; then
    echo "::warning::SuSFS kernel hooks changed upstream and are NOT ported automatically."
    if [ "${ALLOW_SUSFS_HOOK_CHANGES:-false}" != true ]; then
      cat "$WORK/dist/susfs-hook-changes.diff"
      echo "Stopping. Port the changes above, or set ALLOW_SUSFS_HOOK_CHANGES=true (may bootloop)."
      exit 1
    fi
  fi
  UP="$WORK/susfs/up"; mkdir -p "$UP"
  cp "$P"/fs/susfs.c "$P"/include/linux/susfs.h "$P"/include/linux/susfs_def.h "$UP/"
fi
cp "$UP/susfs.c" fs/
cp "$UP/susfs.h" "$UP/susfs_def.h" include/linux/
patch -p1 --no-backup-if-mismatch < "$REPO/patches/susfs-files-5.4.patch"
SUSFS_VER=$(sed -n 's/^#define SUSFS_VERSION "\(.*\)"/\1/p' include/linux/susfs.h)

step "Build"
export PATH="$WORK/clang/bin:$PATH"
MAKE=(make O=out ARCH=arm64 CC=clang REAL_CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm
      OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip
      CROSS_COMPILE=aarch64-linux-gnu- CLANG_TRIPLE=aarch64-linux-gnu- LOCALVERSION=)
mkdir -p out; cp "$REPO/config/p3q.config" out/.config
"${MAKE[@]}" olddefconfig
for o in KSU KSU_SUSFS; do grep -q "^CONFIG_$o=y" out/.config || { echo "CONFIG_$o was dropped"; exit 1; }; done
"${MAKE[@]}" -j"$(nproc)" Image

step "Module compatibility check"
python3 -I - "$REPO/config/stock-abi.symvers" out/Module.symvers <<'PY'
import sys
def load(p): return {l.split()[1]: l.split()[0] for l in open(p) if l.split()[2] == 'vmlinux'}
old, new = load(sys.argv[1]), load(sys.argv[2])
bad = [n for n in old if new.get(n) != old[n]]
print(f'{len(old)} reference symbols, {len(bad)} changed or missing')
if bad: print('::warning::Module ABI differs from the tested build:', ' '.join(bad[:30]))
PY

step "Package"
cd "$WORK/dist"
python3 -I "$REPO/tools/repack.py" "$WORK/stock-boot.img" "$WORK/kernel/out/arch/arm64/boot/Image" boot.img
NAME="G9980_BakaSU-${BAKASU_SHA}_SuSFS-${SUSFS_VER}"
tar -H ustar -cf "$NAME.tar" boot.img; rm boot.img

# AnyKernel3 zip, for flashing from the BakaSU manager
git clone -q https://github.com/osm0sis/AnyKernel3 "$WORK/ak3"
git -C "$WORK/ak3" checkout -q "$AK3_REF"
cp "$REPO/anykernel/anykernel.sh" "$WORK/ak3/anykernel.sh"
cp "$WORK/kernel/out/arch/arm64/boot/Image" "$WORK/ak3/Image"
(cd "$WORK/ak3" && zip -qr9 "$WORK/dist/$NAME-AnyKernel3.zip" META-INF tools anykernel.sh Image LICENSE)

printf 'BakaSU %s\nSuSFS %s (%s)\n' "$BAKASU_SHA" "$SUSFS_VER" "${SUSFS_REF:-bundled}" > versions.txt
sha256sum "$NAME.tar" "$NAME-AnyKernel3.zip" >> versions.txt
cat versions.txt
