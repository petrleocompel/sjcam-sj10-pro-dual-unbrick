#!/bin/bash
# run_cam.sh OUTDIR [log|boot]
#
# Waits for a fresh boot-ROM USB connection (4255:0010, product name "H2"), then, using RAM only
# (the flash is only read):
#   1. initialises DRAM, uploads the test copy of the bootloader and the stub
#   2. stub stage 4 (falls back to stage 5): reads NAND pages 0..1279 - the first 2.5 MB with spare
#      areas - into RAM and downloads them to OUTDIR (data.bin, spare.bin, status.bin)
#   3. with "log":  runs the bootloader's main() with the console captured and downloads the log
#      with "boot": tries to start the bootloader from RAM (stage 6)
#
# Needs in this directory: stub.bin (./asm.sh stub), bld_test.bin and, for "boot", bld_boot.bin
# (patch_bld.py), and ../bootrom-usb/amba_exec (make -C ../bootrom-usb).
# ADS is the DRAM init script that ships with the vendor's AmbaUSB; override it with ADS=/path/file.ads.
#
# THIS SCRIPT TALKS TO THE CAMERA. Close every other program that may touch USB devices first.
# macOS only (ioreg, say). Unplug the camera, start the script, then connect it in boot-ROM mode.
D="$(cd "$(dirname "$0")" && pwd)"; OUT="$1"; MODE="$2"
[ -n "$OUT" ] || { echo "usage: run_cam.sh OUTDIR [log|boot]" >&2; exit 2; }
X="${AMBA_EXEC:-$D/../bootrom-usb/amba_exec}"
ADS="${ADS:-/Applications/AmbaUSB.app/Contents/Resources/ambausb-4.0.8/platform/S5L/ads/h22_lpddr3_456MHz.ads}"
for f in "$X" "$ADS" "$D/stub.bin" "$D/bld_test.bin"; do [ -e "$f" ] || { echo "missing: $f" >&2; exit 2; }; done
[ "$MODE" != "boot" ] || [ -e "$D/bld_boot.bin" ] || { echo "missing: $D/bld_boot.bin" >&2; exit 2; }
mkdir -p "$OUT"; L="$OUT/run.log"; : > "$L"
speak() { [ -n "$QUIET" ] || say "$1" 2>/dev/null; }
present() { ioreg -r -c IOUSBHostDevice -l -w0 | grep -q '"USB Product Name" = "H2"'; }
log() { echo "$(date +%T) $*" >> "$L"; }
fail() { log "FAIL: $*"; speak "The read failed"; exit 1; }
end=$(( $(date +%s) + 2400 ))
while present; do [ "$(date +%s)" -gt "$end" ] && fail "timeout waiting for unplug"; /bin/sleep 0.5; done
log "unplugged, waiting for reconnect"
until present; do [ "$(date +%s)" -gt "$end" ] && fail "timeout waiting for plug"; /bin/sleep 0.3; done
log "connected"; /bin/sleep 4
pgrep -lf "MacOS/AmbaUSB|Wattson|platform-tools/adb" >> "$L"
cd "$D"
"$X" r 0xec170034 1 >> "$L" 2>&1 || fail "boot ROM does not answer"
"$X" ads "$ADS" w 0x10000000 0x12345678 r 0x10000000 1 >> "$L" 2>&1 || fail "dram init"
speak "Camera connected, reading. Please leave it alone."
"$X" load 0x10000000 bld_test.bin load 0x10900000 stub.bin >> "$L" 2>&1 || fail "upload"
ok=0
for ST in 4 5; do
  log "nand read, stage $ST"
  "$X" w 0x109f8000 $ST w 0x109f8004 0 w 0x109f8300 0 w 0x109f8304 0 w 0x109f8308 1280 w 0x109f830c 0 jump 0x10900000 >> "$L" 2>&1 || fail "jump stage $ST"
  /bin/sleep 30
  "$X" dump 0x109f8000 0x310 "$OUT/st$ST.bin" >> "$L" 2>&1 || { /bin/sleep 40; "$X" dump 0x109f8000 0x310 "$OUT/st$ST.bin" >> "$L" 2>&1 || fail "no answer after stage $ST"; }
  python3 -I st.py "$OUT/st$ST.bin" >> "$L" 2>&1
  code=$(python3 -I -c "import struct,sys;print(struct.unpack_from('<Q',open(sys.argv[1],'rb').read(),8)[0])" "$OUT/st$ST.bin")
  if [ "$code" = "3" ]; then ok=1; break; fi
  log "stage $ST did not finish (code $code), reloading bootloader copy"
  "$X" load 0x10000000 bld_test.bin >> "$L" 2>&1 || fail "reload"
done
[ "$ok" = 1 ] || fail "nand read did not work"
"$X" dump 0x11900000 0x500 "$OUT/status.bin" dump 0x11800000 0x28000 "$OUT/spare.bin" >> "$L" 2>&1 || fail "dump status/spare"
"$X" dump 0x11000000 0x280000 "$OUT/data.bin" >> "$L" 2>&1 || fail "dump data"
log "nand dump done"
python3 -I - "$OUT" >> "$L" 2>&1 <<'PY'
import sys,collections
o=sys.argv[1]; st=open(o+'/status.bin','rb').read(); d=open(o+'/data.bin','rb').read()
print('page status counts:',dict(collections.Counter(st)))
print('first bytes:',d[:16].hex(),' page2:',d[0x1000:0x1010].hex())
PY
if [ "$MODE" = "log" ]; then
  log "stage 2 (bootloader main, console captured)"
  "$X" load 0x10000000 bld_test.bin w 0x109f8000 2 w 0x109f8004 0 jump 0x10900000 >> "$L" 2>&1 || fail "jump2"
  /bin/sleep 25
  "$X" dump 0x109f8000 0x310 "$OUT/st2.bin" >> "$L" 2>&1 || { /bin/sleep 40; "$X" dump 0x109f8000 0x310 "$OUT/st2.bin" >> "$L" 2>&1 || fail "no answer after stage 2"; }
  "$X" dump 0x10a00000 0x4000 "$OUT/log2.bin" >> "$L" 2>&1
  python3 -I st.py "$OUT/st2.bin" "$OUT/log2.bin" >> "$L" 2>&1
  "$X" dump 0x10020000 0x6000 "$OUT/bld_data_after.bin" dump 0x10879000 0x1800 "$OUT/bld_bss_after.bin" >> "$L" 2>&1
elif [ "$MODE" = "boot" ]; then
  bad=$(python3 -I -c "import sys;print(sum(1 for b in open(sys.argv[1],'rb').read() if b))" "$OUT/status.bin")
  [ "$bad" = "0" ] || fail "page read errors, boot test skipped"
  log "stage 6 (boot from RAM, write-protected bootloader copy)"
  speak "Read finished, trying to start the camera"
  "$X" load 0x10000000 bld_boot.bin w 0x109f8000 6 w 0x109f8004 0 jump 0x10900000 >> "$L" 2>&1 || fail "jump6"
  /bin/sleep 30
  if "$X" dump 0x109f8000 0x310 "$OUT/st6.bin" >> "$L" 2>&1; then
    "$X" dump 0x10a00000 0x4000 "$OUT/log6.bin" >> "$L" 2>&1
    python3 -I st.py "$OUT/st6.bin" "$OUT/log6.bin" >> "$L" 2>&1
  else
    log "no answer from boot ROM after start (expected when the firmware took over)"
  fi
  ioreg -r -c IOUSBHostDevice -l -w0 | grep -E '"USB Product Name"|"idVendor"|"idProduct"' >> "$L"
fi
log "all done"
speak "Done, the read has finished"
