#!/bin/sh
# Backs up the firmware of a working camera to the SD card. Runs on the camera's Linux side.
# Read-only for the camera: it reads the MTD partitions and writes only to the card.
[ -e /tmp/dump.lock ] && exit 0
touch /tmp/dump.lock
D=/tmp/SD0/backup
mkdir -p $D
L=$D/log.txt
{
  echo "== start"; date; uname -a
  echo "== cmdline"; cat /proc/cmdline
  echo "== mtd"; cat /proc/mtd
  echo "== partitions"; cat /proc/partitions
  echo "== mounts"; cat /proc/mounts
  echo "== dev"; ls -l /dev/mtd* /dev/mmc* 2>&1
  echo "== df"; df
  echo "== modules"; lsmod
  echo "== wifi"; ls /sys/class/net; ls /usr/lib/modules/*/extra 2>&1
} > $L 2>&1
dmesg > $D/dmesg.txt 2>&1
sync
for m in /dev/mtd[0-9] /dev/mtd[0-9][0-9]; do
  [ -c $m ] || continue
  n=${m#/dev/}
  echo "== $n" >> $L
  dd if=$m of=$D/$n.bin bs=131072 >> $L 2>&1
  md5sum $D/$n.bin >> $L 2>&1
  sync
done
echo "== end" >> $L; date >> $L
echo DONE > $D/DONE.txt
sync
