#include <libusb.h>
#include <stdio.h>
int main(void){libusb_context*c;libusb_init(&c);libusb_device_handle*h=libusb_open_device_with_vid_pid(c,0x4255,0x0010);if(!h){printf("no device\n");return 1;}
 unsigned char b[64];int r=libusb_control_transfer(h,0x80,6,0x0100,0,b,18,1000);printf("get device descriptor: %d (%s)\n",r,r<0?libusb_error_name(r):"ok");
 r=libusb_control_transfer(h,0x80,0,0,0,b,2,1000);printf("get status: %d (%s)\n",r,r<0?libusb_error_name(r):"ok");return 0;}
