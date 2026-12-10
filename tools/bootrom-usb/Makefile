# Builds the boot-ROM USB tools against libusb-1.0.
# Assumption: libusb installed with Homebrew on Apple Silicon macOS (brew install libusb).
# On an Intel Mac use LIBUSB_PREFIX=/usr/local; elsewhere set LIBUSB_CFLAGS / LIBUSB_LIBS yourself,
# for example from `pkg-config --cflags --libs libusb-1.0`.
LIBUSB_PREFIX ?= /opt/homebrew
LIBUSB_CFLAGS ?= -I$(LIBUSB_PREFIX)/include/libusb-1.0
LIBUSB_LIBS   ?= -L$(LIBUSB_PREFIX)/lib -lusb-1.0
CC     ?= cc
CFLAGS ?= -O2 -Wall

TOOLS = amba_alive amba_rd amba_iomux_rd amba_exec amba_nandid

all: $(TOOLS)

%: %.c
	$(CC) $(CFLAGS) $(LIBUSB_CFLAGS) -o $@ $< $(LIBUSB_LIBS)

clean:
	rm -f $(TOOLS)

.PHONY: all clean
