// Diagnostic stub for the SJ10 Pro (Ambarella H22) boot ROM USB mode.
// Loaded at 0x10900000. Saves the boot ROM's context, runs parts of the camera's own
// bootloader (loaded at 0x10000000 with a few entry points redirected here), and returns
// to the boot ROM so the results can be read back over USB. Nothing here writes NAND.
.set STATE,     0x109f8000
.set STACK_TOP, 0x109f0000
.set LOG,       0x10a00000
.set LOGMAX,    0x10000
.set NANDC,     0xe0001100
.set WAITN,     0x1000000

.macro li reg, val
    movz \reg, #((\val) & 0xffff)
    movk \reg, #(((\val) >> 16) & 0xffff), lsl #16
.endm
.macro callabs addr
    li   x16, \addr
    blr  x16
.endm
.macro progress n
    li   x9, STATE
    mov  x10, #\n
    str  x10, [x9, #0x10]
.endm

.text
.align 4
_start:
    b   Lentry          // +0x00
    b   Luart_write     // +0x04  replaces bootloader 0x36f0
    b   Lwait_int       // +0x08  replaces 0x830
    b   Lwait_360       // +0x0c  replaces 0x360
    b   Lstatus         // +0x10  replaces 0x798
    b   Lhook_shell     // +0x14  from 0x8544
    b   Lhook_key       // +0x18  from 0x8538
    b   Lhook_atf       // +0x1c  from 0x9d84
    b   Lhook_kernel    // +0x20  from 0x9f9c

Lentry:
    msr  TPIDR_EL3, x9
    li   x9, STATE
    stp  x0,  x1,  [x9, #0x100]
    stp  x2,  x3,  [x9, #0x110]
    stp  x4,  x5,  [x9, #0x120]
    stp  x6,  x7,  [x9, #0x130]
    str  x8,       [x9, #0x140]
    mrs  x0, TPIDR_EL3
    str  x0,       [x9, #0x148]
    stp  x10, x11, [x9, #0x150]
    stp  x12, x13, [x9, #0x160]
    stp  x14, x15, [x9, #0x170]
    stp  x16, x17, [x9, #0x180]
    stp  x18, x19, [x9, #0x190]
    stp  x20, x21, [x9, #0x1a0]
    stp  x22, x23, [x9, #0x1b0]
    stp  x24, x25, [x9, #0x1c0]
    stp  x26, x27, [x9, #0x1d0]
    stp  x28, x29, [x9, #0x1e0]
    str  x30,      [x9, #0x1f0]
    mrs  x0, DAIF
    str  x0, [x9, #0x238]
    msr  DAIFSet, #0xf
    mrs  x0, SPSel
    str  x0, [x9, #0x240]
    mov  x0, #1
    msr  SPSel, x0
    mov  x0, sp
    str  x0, [x9, #0x1f8]
    mrs  x0, SP_EL0
    str  x0, [x9, #0x250]
    mrs  x0, SCTLR_EL3
    str  x0, [x9, #0x200]
    mrs  x0, SCR_EL3
    str  x0, [x9, #0x208]
    mrs  x0, CPTR_EL3
    str  x0, [x9, #0x210]
    mrs  x0, VBAR_EL3
    str  x0, [x9, #0x218]
    mrs  x0, TCR_EL3
    str  x0, [x9, #0x220]
    mrs  x0, TTBR0_EL3
    str  x0, [x9, #0x228]
    mrs  x0, MAIR_EL3
    str  x0, [x9, #0x230]
    li   x1, 0xec170000         // the boot ROM's delay loop needs this timer running
    ldr  w0, [x1, #0x258]
    str  x0, [x9, #0x258]
    // own environment
    li   x0, STACK_TOP
    mov  sp, x0
    msr  CPTR_EL3, xzr
    adr  x0, Lvectors
    msr  VBAR_EL3, x0
    isb
    // clear outputs (keep the stage word at +0)
    add  x1, x9, #8
    add  x2, x9, #0x100
1:  str  xzr, [x1], #8
    cmp  x1, x2
    b.lo 1b
    // clear the bootloader's BSS
    li   x1, 0x10879200
    li   x2, 0x1087a4a8
2:  str  wzr, [x1], #4
    cmp  x1, x2
    b.lo 2b
    ldr  x0, [x9, #0]
    cmp  x0, #1
    b.eq Lstage1
    cmp  x0, #2
    b.eq Lstage2
    cmp  x0, #3
    b.eq Lstage3
    cmp  x0, #4
    b.eq Lstage4
    cmp  x0, #5
    b.eq Lstage5
    cmp  x0, #6
    b.eq Lstage6
    mov  x0, #0x99
    b    Lexit

// stage 1: pin setup, NAND controller init, READ ID
Lstage1:
    li   x0, 0x10025270
    callabs 0x10001234
    progress 1
    callabs 0x100013ac
    progress 2
    mov  w0, #5
    li   x1, STATE + 0x68
    callabs 0x100013d8
    li   x9, STATE
    str  x0, [x9, #0x60]
    progress 3
    mov  w0, #4
    li   x1, STATE + 0x78
    callabs 0x100013d8
    li   x9, STATE
    str  x0, [x9, #0x70]
    progress 4
    mov  x0, #1
    b    Lexit

// stage 6: start the bootloader from its entry point (normal boot from RAM)
Lstage6:
    li   x16, 0x10000000
    br   x16

// stage 2: the bootloader's main()
Lstage2:
    callabs 0x1000a030
    mov  x0, #2
    b    Lexit

// stage 3: read NAND pages into RAM (read only): params at STATE+0x300 (first page), +0x308 (count)
// stage 4: like 3, but first fill the bootloader's clock tables (needed for NAND timing)
Lstage4:
    callabs 0x10004374          // DRAM controller client setup, as the bootloader does
    li   x0, 24000000
    callabs 0x1000659c          // clock frequency tables
    callabs 0x10007250          // delay calibration
    b    Lstage3
// stage 5: like 3, but with the bootloader's complete clock setup
Lstage5:
    li   x0, 24000000
    mov  x1, #0
    callabs 0x100047e4
Lstage3:
    li   x0, 0x10025270
    callabs 0x10001234
    progress 1
    callabs 0x100013ac
    progress 2
    li   x0, 0x100214c0
    callabs 0x100016a8
    li   x9, STATE
    str  x0, [x9, #0xb0]
    ldr  x19, [x9, #0x300]
    ldr  x20, [x9, #0x308]
    li   x21, 0x11000000
    li   x22, 0x11800000
    li   x23, 0x11900000
    cbz  x20, 2f
1:  li   x9, STATE
    str  x19, [x9, #0x10]
    mov  w0, w19
    mov  w1, #1
    mov  x2, x21
    mov  x3, x22
    callabs 0x10001aec
    strb w0, [x23], #1
    add  x21, x21, #0x800
    add  x22, x22, #0x80
    add  w19, w19, #1
    subs x20, x20, #1
    b.ne 1b
2:  li   x9, STATE
    str  x19, [x9, #0xb8]
    mov  x0, #3
    b    Lexit

// ---- replacements / hooks ----
Luart_write:                    // (w0 port, w1 len, x2 buf) -> w0 = len
    li   x9, STATE
    ldr  x10, [x9, #0x18]
    li   x11, LOG
    mov  w12, w1
    cmp  w12, #0
    b.le 3f
1:  ldrb w13, [x2], #1
    cmp  x10, #LOGMAX
    b.hs 2f
    strb w13, [x11, x10]
    add  x10, x10, #1
2:  subs w12, w12, #1
    b.ne 1b
3:  str  x10, [x9, #0x18]
    mov  w0, w1
    ret

Lwait_int:                      // wait for NAND interrupt flag, then clear it
    li   x2, NANDC
    li   x3, WAITN
1:  ldr  w1, [x2, #0x50]
    tbnz w1, #0, 2f
    subs x3, x3, #1
    b.ne 1b
    mov  x0, #0x21
    b    Lexit
2:  and  w1, w1, #0xfffffffe
    str  w1, [x2, #0x50]
    ret

Lwait_360:
    li   x2, 0xe0012000
    li   x3, WAITN
1:  ldr  w1, [x2, #0x3f0]
    tbnz w1, #0, 2f
    subs x3, x3, #1
    b.ne 1b
    mov  x0, #0x22
    b    Lexit
2:  and  w1, w1, #0xfffffffe
    str  w1, [x2, #0x3f0]
    ret

Lstatus:                        // (x0 buf): wait for command done, store status word
    li   x2, NANDC
    li   x3, WAITN
1:  ldr  w1, [x2, #0x24]
    and  w1, w1, #0xf
    cbz  w1, 2f
    subs x3, x3, #1
    b.ne 1b
    mov  x0, #0x23
    b    Lexit
2:  ldr  w1, [x2, #0x40]
    strb w1, [x0]
    lsr  w3, w1, #8
    strb w3, [x0, #1]
    lsr  w3, w1, #16
    strb w3, [x0, #2]
    lsr  w3, w1, #24
    strb w3, [x0, #3]
    ret

Lhook_shell:
    mov  x0, #0x41
    b    Lexit
Lhook_key:
    mov  x0, #0x42
    b    Lexit
Lhook_atf:
    li   x9, STATE
    str  x21, [x9, #0x58]
    mov  x0, #0x50
    b    Lexit
Lhook_kernel:
    li   x9, STATE
    str  x0, [x9, #0x58]
    mov  x0, #0x51
    b    Lexit

Lexc:
    li   x9, STATE
    str  x17, [x9, #0x20]
    mrs  x0, ESR_EL3
    str  x0, [x9, #0x28]
    mrs  x0, ELR_EL3
    str  x0, [x9, #0x30]
    mrs  x0, FAR_EL3
    str  x0, [x9, #0x38]
    mrs  x0, SPSR_EL3
    str  x0, [x9, #0x40]
    str  x30, [x9, #0x48]
    mov  x0, sp
    str  x0, [x9, #0x50]
    mov  x0, #0xe0
    b    Lexit

// ---- leave: x0 = exit code ----
Lexit:
    msr  DAIFSet, #0xf
    mov  x1, #1
    msr  SPSel, x1
    li   x9, STATE
    str  x0, [x9, #0x08]
    // snapshot of NAND controller registers
    li   x2, NANDC
    ldr  w1, [x2, #0x20]
    str  w1, [x9, #0x80]
    ldr  w1, [x2, #0x24]
    str  w1, [x9, #0x84]
    ldr  w1, [x2, #0x40]
    str  w1, [x9, #0x88]
    ldr  w1, [x2, #0x44]
    str  w1, [x9, #0x8c]
    ldr  w1, [x2, #0x50]
    str  w1, [x9, #0x90]
    ldr  w1, [x2, #0x5c]
    str  w1, [x9, #0x94]
    ldr  w1, [x2, #0x60]
    str  w1, [x9, #0x98]
    li   x2, 0xe0001000
    ldr  w1, [x2]
    str  w1, [x9, #0x9c]
    li   x2, 0xe0012300         // stop any unfinished DMA transfer
    ldr  w1, [x2]
    str  w1, [x9, #0xa8]
    str  wzr, [x2]
    mrs  x1, SCTLR_EL3
    str  x1, [x9, #0xa0]
    tbz  x1, #2, 5f
    // data cache is on: push everything out to RAM before switching it off
    li   x2, STACK_TOP
    mov  sp, x2
    callabs 0x100041b4
    callabs 0x100041d4
    li   x1, STATE
    add  x2, x1, #0x1000
3:  dc   cvac, x1
    add  x1, x1, #0x40
    cmp  x1, x2
    b.lo 3b
    li   x1, LOG
    add  x2, x1, #LOGMAX
4:  dc   cvac, x1
    add  x1, x1, #0x40
    cmp  x1, x2
    b.lo 4b
    dsb  sy
5:  li   x9, STATE
    ldr  x0, [x9, #0x200]
    msr  SCTLR_EL3, x0
    isb
    ldr  x0, [x9, #0x220]
    msr  TCR_EL3, x0
    ldr  x0, [x9, #0x228]
    msr  TTBR0_EL3, x0
    ldr  x0, [x9, #0x230]
    msr  MAIR_EL3, x0
    ldr  x0, [x9, #0x218]
    msr  VBAR_EL3, x0
    ldr  x0, [x9, #0x208]
    msr  SCR_EL3, x0
    ldr  x0, [x9, #0x210]
    msr  CPTR_EL3, x0
    isb
    tlbi alle3
    dsb  sy
    ic   iallu
    dsb  sy
    isb
    ldr  x0, [x9, #0x1f8]
    mov  sp, x0
    ldr  x0, [x9, #0x250]
    msr  SP_EL0, x0
    ldr  x0, [x9, #0x240]
    msr  SPSel, x0
    li   x1, 0xec170000         // timer back to the state the boot ROM left it in
    ldr  x0, [x9, #0x258]
    str  w0, [x1, #0x258]
    li   x1, 0xf0041000         // interrupt controller off: the boot ROM has no handlers
    str  wzr, [x1]
    li   x1, 0xf0042000
    str  wzr, [x1]
    mov  x0, #0x3c0             // return with all interrupts masked
    msr  DAIF, x0
    ldp  x0,  x1,  [x9, #0x100]
    ldp  x2,  x3,  [x9, #0x110]
    ldp  x4,  x5,  [x9, #0x120]
    ldp  x6,  x7,  [x9, #0x130]
    ldr  x8,       [x9, #0x140]
    ldp  x10, x11, [x9, #0x150]
    ldp  x12, x13, [x9, #0x160]
    ldp  x14, x15, [x9, #0x170]
    ldp  x16, x17, [x9, #0x180]
    ldp  x18, x19, [x9, #0x190]
    ldp  x20, x21, [x9, #0x1a0]
    ldp  x22, x23, [x9, #0x1b0]
    ldp  x24, x25, [x9, #0x1c0]
    ldp  x26, x27, [x9, #0x1d0]
    ldp  x28, x29, [x9, #0x1e0]
    ldr  x30,      [x9, #0x1f0]
    ldr  x9,       [x9, #0x148]
    ret

.macro vec n
    .align 7
    mov  x17, #\n
    b    Lexc
.endm
.align 11
Lvectors:
    vec 0
    vec 1
    vec 2
    vec 3
    vec 4
    vec 5
    vec 6
    vec 7
    vec 8
    vec 9
    vec 10
    vec 11
    vec 12
    vec 13
    vec 14
    vec 15
    .align 7
