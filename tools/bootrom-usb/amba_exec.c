// Small command tool for the Ambarella boot ROM USB mode (4255:0010).
// Commands (processed in order):
//   ads FILE            replay a DRAM init script (write/usleep/poll)
//   r ADDR [N]          read N 32-bit words
//   w ADDR VAL          write one 32-bit word
//   load ADDR FILE      write a binary file to memory (word by word)
//   dump ADDR LEN FILE  read memory into a file
//   jump ADDR           start execution at ADDR
//   sleep MS
#include <libusb.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <unistd.h>
static libusb_device_handle *h;
static int rd(uint32_t a, uint32_t *v) {
  *v = 0;
  int r = libusb_control_transfer(h, 0xc0, 0, (a >> 16) & 0xffff, a & 0xffff, (unsigned char *)v, 4, 1500);
  if (r != 4) { fprintf(stderr, "read %08x failed: %s\n", a, libusb_error_name(r)); return -1; }
  return 0;
}
static int cmd3(uint32_t c, uint32_t a, uint32_t d) {
  uint32_t m[3] = {c, a, d};
  int r = libusb_control_transfer(h, 0x40, 0, 0, 0, (unsigned char *)m, 12, 1500);
  if (r != 12) { fprintf(stderr, "cmd %08x %08x %08x failed: %s\n", c, a, d, libusb_error_name(r)); return -1; }
  return 0;
}
static int wr(uint32_t a, uint32_t d) { return cmd3(0x30000000, a, d); }
static uint32_t num(const char *s) { return (uint32_t)strtoul(s, NULL, 0); }
int main(int argc, char **argv) {
  setvbuf(stdout, NULL, _IONBF, 0);
  libusb_context *c; libusb_init(&c);
  h = libusb_open_device_with_vid_pid(c, 0x4255, 0x0010);
  if (!h) { fprintf(stderr, "device 4255:0010 not found\n"); return 1; }
  for (int i = 1; i < argc; i++) {
    const char *k = argv[i];
    if (!strcmp(k, "ads")) {
      FILE *f = fopen(argv[++i], "r"); if (!f) { perror("ads"); return 2; }
      char line[256]; int n = 0;
      while (fgets(line, sizeof line, f)) {
        unsigned a, b, m;
        if (sscanf(line, "write %i,%i", &a, &b) == 2) { if (wr(a, b)) return 3; n++; }
        else if (sscanf(line, "usleep %i", &a) == 1) usleep(a);
        else if (sscanf(line, "poll %i,%i,%i", &a, &m, &b) == 3) {
          uint32_t v; int t = 0;
          for (;;) { if (rd(a, &v)) return 3; if ((v & m) == b) break; if (++t > 2000) { fprintf(stderr, "poll %08x timeout (%08x)\n", a, v); return 3; } usleep(500); }
        }
      }
      fclose(f); printf("ads: %d writes done\n", n);
    } else if (!strcmp(k, "r")) {
      uint32_t a = num(argv[++i]); int n = 1;
      if (i + 1 < argc && argv[i + 1][0] >= '0' && argv[i + 1][0] <= '9') n = num(argv[++i]);
      for (int j = 0; j < n; j++) { uint32_t v; if (rd(a + 4 * j, &v)) return 4; printf("%08x: %08x\n", a + 4 * j, v); }
    } else if (!strcmp(k, "w")) {
      uint32_t a = num(argv[++i]), v = num(argv[++i]); if (wr(a, v)) return 5; printf("w %08x <- %08x\n", a, v);
    } else if (!strcmp(k, "load")) {
      uint32_t a = num(argv[++i]); FILE *f = fopen(argv[++i], "rb"); if (!f) { perror("load"); return 6; }
      uint32_t v; size_t n, tot = 0;
      for (v = 0; (n = fread(&v, 1, 4, f)) > 0; v = 0, tot += 4) if (wr(a + tot, v)) return 6;
      fclose(f); printf("load: %zu bytes at %08x\n", tot, a);
    } else if (!strcmp(k, "dump")) {
      uint32_t a = num(argv[++i]), len = num(argv[++i]); FILE *f = fopen(argv[++i], "wb"); if (!f) { perror("dump"); return 7; }
      for (uint32_t o = 0; o < len; o += 4) { uint32_t v; if (rd(a + o, &v)) { fclose(f); return 7; } fwrite(&v, 1, 4, f); }
      fclose(f); printf("dump: %u bytes from %08x\n", len, a);
    } else if (!strcmp(k, "jump")) {
      uint32_t a = num(argv[++i]); int r = cmd3(0x00010000, a, 0); printf("jump %08x: %s\n", a, r ? "failed" : "sent");
    } else if (!strcmp(k, "sleep")) usleep(1000 * num(argv[++i]));
    else { fprintf(stderr, "unknown command %s\n", k); return 9; }
  }
  libusb_close(h); libusb_exit(c); return 0;
}
