// Read-only: asks the Ambarella boot ROM (USB mode) for 32-bit values at given addresses.
#include <libusb.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
int main(int argc, char **argv) {
  setvbuf(stdout, NULL, _IONBF, 0);
  libusb_context *c; libusb_init(&c);
  libusb_device_handle *h = libusb_open_device_with_vid_pid(c, 0x4255, 0x0010);
  if (!h) { printf("device 4255:0010 not found / cannot open\n"); return 1; }
  for (int i = 1; i < argc; i++) {
    uint32_t addr = strtoul(argv[i], 0, 0), v = 0;
    int r = libusb_control_transfer(h, 0xc0, 0, (addr >> 16) & 0xffff, addr & 0xffff, (unsigned char *)&v, 4, 1500);
    if (r == 4) printf("%08x: %08x\n", addr, v); else printf("%08x: error %d (%s)\n", addr, r, libusb_error_name(r));
  }
  libusb_close(h); libusb_exit(c); return 0;
}
