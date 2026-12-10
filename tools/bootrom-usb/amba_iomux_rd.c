// Read-only: dump IOMUX and GPIO registers through the boot ROM.
#include <libusb.h>
#include <stdio.h>
#include <stdint.h>
static libusb_device_handle *h;
static int rd(uint32_t a, uint32_t *v){*v=0;int r=libusb_control_transfer(h,0xc0,0,(a>>16)&0xffff,a&0xffff,(unsigned char*)v,4,1500);return r==4?0:-1;}
int main(void){libusb_context*c;libusb_init(&c);h=libusb_open_device_with_vid_pid(c,0x4255,0x0010);if(!h){printf("no device\n");return 1;}
 uint32_t v;printf("iomux:");for(int i=0;i<21;i++){if(i%3==0)printf("\n bank%d:",i/3);if(rd(0xe8016000+i*4,&v)){printf(" ERR\n");return 2;}printf(" %08x",v);}
 uint32_t gb[5]={0xe8009000,0xe800a000,0xe800e000,0xe8010000,0xe8011000};
 printf("\ngpio (data dir afsel mask enable):");
 for(int b=0;b<5;b++){printf("\n bank%d:",b);uint32_t o[5]={0,4,0x18,0x28,0x2c};for(int i=0;i<5;i++){rd(gb[b]+o[i],&v);printf(" %08x",v);}}
 printf("\n");return 0;}
