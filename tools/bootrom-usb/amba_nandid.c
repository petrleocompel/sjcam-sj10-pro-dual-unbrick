// Diagnostics over the Ambarella boot ROM USB mode (4255:0010).
// Reads the strap register and NAND controller registers, then issues the harmless
// NAND RESET and READ ID commands. Nothing is written to the flash itself.
#include <libusb.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <unistd.h>
static libusb_device_handle *h;
static int rd(uint32_t addr, uint32_t *v) {
  *v = 0;
  int r = libusb_control_transfer(h, 0xc0, 0, (addr >> 16) & 0xffff, addr & 0xffff, (unsigned char *)v, 4, 1500);
  if (r == 4) { printf("R %08x = %08x\n", addr, *v); return 0; }
  printf("R %08x error %d (%s)\n", addr, r, libusb_error_name(r)); return -1;
}
static int wr(uint32_t addr, uint32_t val) {
  uint32_t cmd[3] = {0x30000000, addr, val};
  int r = libusb_control_transfer(h, 0x40, 0, 0, 0, (unsigned char *)cmd, 12, 1500);
  printf("W %08x <- %08x %s\n", addr, val, r == 12 ? "ok" : libusb_error_name(r));
  return r == 12 ? 0 : -1;
}
#define N 0xe0001100u
int main(void) {
  setvbuf(stdout, NULL, _IONBF, 0);
  libusb_context *c; libusb_init(&c);
  h = libusb_open_device_with_vid_pid(c, 0x4255, 0x0010);
  if (!h) { printf("device 4255:0010 not found\n"); return 1; }
  uint32_t v, ctr, ex, intr;
  printf("== straps / clocks\n");
  if (rd(0xec170034, &v)) return 2;
  rd(0xec170000, &v); rd(0xec1700dc, &v);
  printf("== fio\n");
  rd(0xe0001000, &v); rd(0xe0001080, &v);
  printf("== nand regs (initial)\n");
  rd(N + 0x20, &ctr); rd(N + 0x24, &v);
  for (uint32_t o = 0x28; o <= 0x3c; o += 4) rd(N + o, &v);
  rd(N + 0x40, &v); rd(N + 0x44, &v); rd(N + 0x50, &intr); rd(N + 0x5c, &ex); rd(N + 0x60, &v);
  printf("== init as the camera bootloader does (fdmc, fio reset, exit random-read)\n");
  uint32_t f, t;
  // NAND pins: same pin-mux values as the camera bootloader's board table (bank 1 = GPIO 32..63)
  rd(0xe800a02c, &t); wr(0xe800a02c, t | 1);
  wr(0xe801600c, 0xffffffff); wr(0xe8016010, 0xff000000); wr(0xe8016014, 0);
  rd(0xe80160f0, &t); wr(0xe80160f0, t | 1); wr(0xe80160f0, t & ~1u);
  rd(0xe801600c, &t); rd(0xe8016010, &t);
  if (!rd(0xe001a050, &t)) { wr(0xe001a050, t & ~0xau); rd(0xe001a050, &t); }
  wr(0xec170074, 0xd); usleep(20000); wr(0xec170074, 0); usleep(20000);
  rd(0xe0001000, &f); wr(0xe0001000, f & ~2u); rd(0xe0001000, &f);
  rd(N + 0x20, &ctr); rd(N + 0x24, &v); rd(N + 0x50, &intr); rd(N + 0x5c, &ex);
  printf("== nand reset\n");
  wr(N + 0x50, intr & ~1u);
  rd(N + 0x24, &v); wr(N + 0x24, (v & ~0xfu) | 0x2);
  for (int i = 0; i < 20; i++) { usleep(20000); rd(N + 0x50, &intr); if (intr & 1) break; }
  rd(N + 0x24, &v); rd(N + 0x40, &v);
  wr(N + 0x50, intr & ~1u);
  printf("== read id, 5 cycles\n");
  rd(N + 0x5c, &ex); wr(N + 0x5c, ex | 0x800000u);
  rd(N + 0x20, &ctr); wr(N + 0x20, ctr & ~0x800000u & 0xcfffffffu);
  rd(N + 0x24, &v); wr(N + 0x24, v & 0xfu);
  rd(N + 0x24, &v); wr(N + 0x24, (v & ~0xfu) | 0xa);
  for (int i = 0; i < 20; i++) { usleep(20000); rd(N + 0x50, &intr); if (intr & 1) break; }
  rd(N + 0x24, &v); rd(N + 0x44, &v); rd(N + 0x60, &t);
  printf("NAND ID: %02x %02x %02x %02x %02x\n", v >> 24, (v >> 16) & 0xff, (v >> 8) & 0xff, v & 0xff, t & 0xff);
  wr(N + 0x50, intr & ~1u);
  printf("== status\n");
  rd(N + 0x20, &v); rd(N + 0x5c, &v);
  printf("== done\n");
  libusb_close(h); libusb_exit(c); return 0;
}
