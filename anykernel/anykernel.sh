### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers

properties() { '
kernel.string=BakaSU + SuSFS for SM-G9980 (G9980ZCU2AUDD)
do.devicecheck=1
do.modules=0
do.systemless=1
do.cleanup=1
do.cleanuponabort=0
device.name1=p3q
supported.versions=11
'; } # end properties

# boot shell variables
BLOCK=boot;
IS_SLOT_DEVICE=0;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

. tools/ak3-core.sh;

# This kernel only matches one firmware: refuse to flash on any other.
fw=$(getprop ro.bootloader);
[ "$fw" = "G9980ZCU2AUDD" ] || abort "Firmware is '$fw', need G9980ZCU2AUDD. Aborting...";

# Replace the kernel only; the ramdisk content is left as it is.
split_boot;
flash_boot;
