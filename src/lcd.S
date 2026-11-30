#include "common.inc"

.equ SCREEN, 240
.equ MAX_PIXELS, 1920

.global lcd_init, lcd_close, lcd_rect

lcd_init:
    enter
    stp x19, x20, [sp, #-16]!
    addr x0, spi_path
    mov w1, 2
    bl open
    tbnz w0, #31, .Linit_exit
    addr x9, spi_fd
    str w0, [x9]
    mov w1, #0x6b04
    movk w1, #0x4004, lsl #16
    addr x2, spi_speed
    bl ioctl
    cbnz w0, .Linit_exit
    mov w0, 7
    mov w1, 0
    bl gpio_output
    cbnz w0, .Linit_exit
    mov w0, 20000
    bl usleep
    mov w0, 2
    mov w1, 2
    bl gpio_output
    cbnz w0, .Linit_exit
    ldr w0, =120000
    bl usleep
    addr x19, init_sequence
.Linit_command:
    ldrb w0, [x19], #1
    cbz w0, .Lbacklight
    ldrb w2, [x19], #1
    ldrb w20, [x19], #1
    mov x1, x19
    add x19, x19, w2, uxtw
    bl lcd_command
    cbnz w0, .Linit_exit
    cbz w20, .Linit_command
    mov w0, 1000
    mul w0, w20, w0
    bl usleep
    b .Linit_command
.Lbacklight:
    mov w0, 4
    mov w1, 4
    bl gpio_output
.Linit_exit:
    ldp x19, x20, [sp], #16
    leave

lcd_close:
    enter
    addr x9, spi_fd
    ldr w0, [x9]
    tbnz w0, #31, .Lclose_done
    mov w10, -1
    str w10, [x9]
    bl close
    mov w0, 4
    mov w1, 0
    bl gpio_output
.Lclose_done:
    leave

// w0=command, x1=parameters, w2=parameter count.
lcd_command:
    enter
    sub sp, sp, #32
    stp x1, x2, [sp]
    strb w0, [sp, #16]
    mov w0, 1
    mov w1, 0
    bl gpio_output
    cbnz w0, .Lcommand_done
    add x0, sp, #16
    mov w1, 1
    bl spi_write
    cbnz w0, .Lcommand_done
    ldr w9, [sp, #8]
    cbz w9, .Lcommand_done
    mov w0, 1
    mov w1, 1
    bl gpio_output
    cbnz w0, .Lcommand_done
    ldp x0, x1, [sp]
    bl spi_write
.Lcommand_done:
    add sp, sp, #32
    leave

// x0=buffer, w1=byte count. Any short transfer is a display error.
spi_write:
    enter
    stp x1, xzr, [sp, #-16]!
    mov x2, x1
    mov x1, x0
    addr x9, spi_fd
    ldr w0, [x9]
    bl write
    ldr x9, [sp], #16
    cmp x0, x9
    cset w0, ne
    neg w0, w0
    leave

// w0=x, w1=y, w2=width, w3=height, w4=RGB565.
// All callers supply positive dimensions within the 240x240 screen.
lcd_rect:
    enter
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    sub sp, sp, #16
    // Mirror the rectangle vertically in the visible 240-row area.
    add w19, w1, w3
    mov w9, SCREEN
    sub w19, w9, w19
    mov w20, w2
    mov w21, w3
    add w9, w0, w2
    sub w9, w9, #1
    rev16 w0, w0
    rev16 w9, w9
    strh w0, [sp]
    strh w9, [sp, #2]
    mov w9, MAX_PIXELS
    udiv w22, w9, w20
    rev16 w4, w4
    addr x23, pixels
    mul w9, w22, w20
    mul w11, w21, w20
    cmp w11, w9
    csel w9, w11, w9, lo
    mov x10, x23
.Lfill:
    strh w4, [x10], #2
    subs w9, w9, #1
    b.ne .Lfill
    mov w0, 0x2a
    mov x1, sp
    mov w2, 4
    bl lcd_command
    cbnz w0, .Lrect_exit
.Lstripe:
    cmp w21, w22
    csel w24, w21, w22, lo
    add w9, w19, w24
    sub w9, w9, #1
    rev16 w10, w19
    rev16 w9, w9
    strh w10, [sp]
    strh w9, [sp, #2]
    mov w0, 0x2b
    mov x1, sp
    mov w2, 4
    bl lcd_command
    cbnz w0, .Lrect_exit
    mov w0, 0x2c
    mov x1, 0
    mov w2, 0
    bl lcd_command
    cbnz w0, .Lrect_exit
    mov w0, 1
    mov w1, 1
    bl gpio_output
    cbnz w0, .Lrect_exit
    mov x0, x23
    mul w1, w20, w24
    lsl w1, w1, #1
    bl spi_write
    cbnz w0, .Lrect_exit
    add w19, w19, w24
    subs w21, w21, w24
    b.ne .Lstripe
.Lrect_exit:
    add sp, sp, #16
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    leave

.section .rodata
spi_path: .asciz "/dev/spidev0.0"
.balign 4
spi_speed: .word 16000000
// Entries are command, parameter count, delay in ms, then parameters.
init_sequence:
    .byte 0x11, 0, 120
    .byte 0x36, 1, 0, 0x00
    .byte 0x3a, 1, 0, 0x05
    // Panel power and gamma settings follow the Waveshare LCD HAT demo.
    .byte 0xb2, 5, 0, 0x0c, 0x0c, 0x00, 0x33, 0x33
    .byte 0xb7, 1, 0, 0x00
    .byte 0xbb, 1, 0, 0x3f
    .byte 0xc0, 1, 0, 0x2c
    .byte 0xc2, 1, 0, 0x01
    .byte 0xc3, 1, 0, 0x0d
    .byte 0xc6, 1, 0, 0x0f
    .byte 0xd0, 1, 0, 0xa7
    .byte 0xd0, 2, 0, 0xa4, 0xa1
    .byte 0xd6, 1, 0, 0xa1
    .byte 0xe0, 14, 0, 0xf0, 0x00, 0x02, 0x01, 0x00, 0x00, 0x27
    .byte 0x43, 0x3f, 0x33, 0x0e, 0x0e, 0x26, 0x2e
    .byte 0xe1, 14, 0, 0xf0, 0x07, 0x0d, 0x0d, 0x0b, 0x16, 0x26
    .byte 0x43, 0x3e, 0x3f, 0x19, 0x19, 0x31, 0x3a
    .byte 0x21, 0, 0

    .byte 0x29, 0, 20
    .byte 0
.data
.balign 4
spi_fd: .word -1
.bss
.balign 16
pixels: .skip MAX_PIXELS * 2
