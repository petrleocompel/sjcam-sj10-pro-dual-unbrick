// uvc_desc [VID PID] - print the configuration descriptor of a UVC device, class-specific descriptors
// included (defaults: 4255 00bf, the SJ10 Pro in webcam mode). Read-only: it only asks for descriptors
// and does not claim or configure the device.
#include <stdio.h>
#include <stdlib.h>
#include <libusb.h>
int main(int argc,char**argv){
  unsigned vid=argc>1?strtoul(argv[1],0,16):0x4255, pid=argc>2?strtoul(argv[2],0,16):0x00bf;
  libusb_context*c; libusb_init(&c);
  libusb_device**l; ssize_t n=libusb_get_device_list(c,&l);
  for(ssize_t i=0;i<n;i++){ struct libusb_device_descriptor d; libusb_get_device_descriptor(l[i],&d);
    if(d.idVendor!=vid||d.idProduct!=pid) continue;
    printf("dev %04x:%04x bcdUSB %04x class %02x/%02x/%02x speed %d\n",d.idVendor,d.idProduct,d.bcdUSB,d.bDeviceClass,d.bDeviceSubClass,d.bDeviceProtocol,libusb_get_device_speed(l[i]));
    struct libusb_config_descriptor*cf; if(libusb_get_config_descriptor(l[i],0,&cf)){printf("no cfg\n");continue;}
    for(int a=0;a<cf->bNumInterfaces;a++) for(int b=0;b<cf->interface[a].num_altsetting;b++){
      const struct libusb_interface_descriptor*id=&cf->interface[a].altsetting[b];
      printf("IF %d alt %d class %02x/%02x/%02x eps %d\n",id->bInterfaceNumber,id->bAlternateSetting,id->bInterfaceClass,id->bInterfaceSubClass,id->bInterfaceProtocol,id->bNumEndpoints);
      const unsigned char*e=id->extra; int len=id->extra_length;
      while(len>2&&e[0]<=len&&e[0]){ printf("  cs:"); for(int k=0;k<e[0];k++) printf(" %02x",e[k]); printf("\n"); len-=e[0]; e+=e[0]; }
      for(int k=0;k<id->bNumEndpoints;k++){ const struct libusb_endpoint_descriptor*ep=&id->endpoint[k];
        printf("  EP %02x attr %02x maxpkt %04x interval %d\n",ep->bEndpointAddress,ep->bmAttributes,ep->wMaxPacketSize,ep->bInterval);}
    }
    libusb_free_config_descriptor(cf);
  }
  libusb_free_device_list(l,1); libusb_exit(c); return 0; }
