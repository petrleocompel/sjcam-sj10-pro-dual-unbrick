// Test payload: record the environment the boot ROM gives us, then return.
.text
.align 4
_start:
    adr   x9, Ldata
    mrs   x10, CurrentEL
    str   x10, [x9, #0]
    mov   x10, sp
    str   x10, [x9, #8]
    str   x30, [x9, #16]
    str   x0,  [x9, #24]
    str   x29, [x9, #32]
    mrs   x10, DAIF
    str   x10, [x9, #40]
    mov   x10, #0x600d
    movk  x10, #0xc0de, lsl #16
    str   x10, [x9, #48]
    ret
.align 8
Ldata:
    .space 64
