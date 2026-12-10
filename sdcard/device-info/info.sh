#!/bin/sh
# Collects the device tree and a few facts about the running system onto the SD card.
# Runs on the camera's Linux side. Read-only for the camera.
[ -e /tmp/info.lock ] && exit 0
touch /tmp/info.lock
D=/tmp/SD0/info
mkdir -p $D
L=$D/log.txt
echo "== start" > $L; date >> $L
cp /sys/firmware/fdt $D/fdt.dtb >> $L 2>&1
{
  echo "== iomem"; cat /proc/iomem
  echo "== chosen"; ls -l /proc/device-tree/chosen 2>&1; cat /proc/device-tree/chosen/bootargs 2>&1; echo
  echo "== nand node"; ls -R /proc/device-tree/ahb@e0000000/nand@e0001000 2>&1
  echo "== ambarella"; ls -R /proc/ambarella 2>&1
  echo "== bld words"
  for a in 0x10000000 0x10000004 0x10000008 0x1000000c 0x10021a30 0x10021a50 0x10021a54 0x10021a58 0x10021a5c 0x10021a60 0x10021a64; do echo "$a $(devmem $a 32 2>&1)"; done
} >> $L 2>&1
sync
echo DONE > $D/DONE.txt
sync
