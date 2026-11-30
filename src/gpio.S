#include "common.inc"

.equ REQUEST_SIZE, 592
.equ REQUEST_FLAGS, 288
.equ REQUEST_LINES, 560
.equ REQUEST_FD, 588
.equ INPUT_PULLUP_ACTIVE_LOW, 0x106
.equ OUTPUT, 8

.global gpio_init, gpio_close, gpio_output, gpio_input

gpio_init:
    enter
    addr x0, gpio_path
    mov w1, 0
    bl open
    tbnz w0, #31, .Linit_done
    addr x9, chip_fd
    str w0, [x9]
    addr x0, output_pins
    mov w1, 3
    mov w2, OUTPUT
    bl request_lines
    tbnz w0, #31, .Linit_done
    addr x9, output_fd
    str w0, [x9]
    addr x0, input_pins
    mov w1, 5
    mov w2, INPUT_PULLUP_ACTIVE_LOW
    bl request_lines
    tbnz w0, #31, .Linit_done
    addr x9, input_fd
    str w0, [x9]
    mov w0, 0
.Linit_done:
    leave

// Request a group of lines with identical configuration.
request_lines:
    enter
    sub sp, sp, #REQUEST_SIZE
    mov x9, sp
    mov w10, REQUEST_SIZE / 16
.Lzero:
    stp xzr, xzr, [x9], #16
    subs w10, w10, #1
    b.ne .Lzero
    str w1, [sp, #REQUEST_LINES]
    str x2, [sp, #REQUEST_FLAGS]
    mov x9, sp
.Lpin:
    ldr w10, [x0], #4
    str w10, [x9], #4
    subs w1, w1, #1
    b.ne .Lpin
    addr x9, chip_fd
    ldr w0, [x9]
    mov w1, #0xb407
    movk w1, #0xc250, lsl #16
    mov x2, sp
    bl ioctl
    tbnz w0, #31, .Lrequest_done
    ldr w0, [sp, #REQUEST_FD]
.Lrequest_done:
    add sp, sp, #REQUEST_SIZE
    leave

// w0 = line mask (DC=1, RST=2, BL=4), w1 = logical value bits.
gpio_output:
    enter
    stp x1, x0, [sp, #-16]!
    addr x9, output_fd
    ldr w0, [x9]
    mov w1, #0xb40f
    movk w1, #0xc010, lsl #16
    mov x2, sp
    bl ioctl
    add sp, sp, #16
    leave

// Returns an active-high bitmask in joystick direction order, or -1.
gpio_input:
    enter
    mov x9, #31
    stp xzr, x9, [sp, #-16]!
    addr x9, input_fd
    ldr w0, [x9]
    mov w1, #0xb40e
    movk w1, #0xc010, lsl #16
    mov x2, sp
    bl ioctl
    tbnz w0, #31, .Linput_done
    ldr w0, [sp]
.Linput_done:
    add sp, sp, #16
    leave

gpio_close:
    enter
    addr x0, input_fd
    bl close_line
    addr x0, output_fd
    bl close_line
    addr x0, chip_fd
    bl close_line
    leave

close_line:
    ldr w9, [x0]
    mov w10, -1
    str w10, [x0]
    mov w0, w9
    tbnz w0, #31, .Lclosed
    b close
.Lclosed:
    ret

.section .rodata
gpio_path: .asciz "/dev/gpiochip0"
.balign 4
output_pins: .word 25, 27, 24
// Order by physical direction in the game's display orientation.
// Up, down, left, right, center.
input_pins: .word 26, 5, 19, 6, 13
.data
.balign 4
chip_fd: .word -1
output_fd: .word -1
input_fd: .word -1
