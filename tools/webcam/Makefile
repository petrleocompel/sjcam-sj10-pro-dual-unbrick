# uvc_desc needs libusb-1.0 (assumption: Homebrew on Apple Silicon macOS, see ../bootrom-usb/Makefile).
# camtest needs the Swift compiler from Xcode or the Command Line Tools (macOS only).
LIBUSB_PREFIX ?= /opt/homebrew
LIBUSB_CFLAGS ?= -I$(LIBUSB_PREFIX)/include/libusb-1.0
LIBUSB_LIBS   ?= -L$(LIBUSB_PREFIX)/lib -lusb-1.0
CC     ?= cc
CFLAGS ?= -O2 -Wall

all: uvc_desc camtest

uvc_desc: uvc_desc.c
	$(CC) $(CFLAGS) $(LIBUSB_CFLAGS) -o $@ $< $(LIBUSB_LIBS)

camtest: camtest.swift
	swiftc -O -o $@ $<

clean:
	rm -f uvc_desc camtest

.PHONY: all clean
