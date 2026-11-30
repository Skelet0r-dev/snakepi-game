#include "common.inc"

.global render_reset, render_board, render_diagnostic, digits

.equ BACKGROUND, 0x0863
.equ HUD, 0x18c6
.equ BODY_COLOR, 0x3dc8
.equ HEAD_COLOR, 0xafe5
.equ FOOD_COLOR, 0xfac4
.equ WHITE, 0xffff

render_reset:
    enter
    addr x0, drawn_board
    mov w1, 0
    mov w2, CELLS
    bl memset
    addr x9, drawn_score
    mov w10, -1
    str w10, [x9]
    mov w0, 0
    mov w1, 24
    mov w2, 240
    mov w3, 216
    mov w4, BACKGROUND
    bl lcd_rect
    cbnz w0, .Lreset_done
    bl render_board
.Lreset_done:
    leave

render_board:
    enter
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    addr x19, drawn_board
    addr x20, board
    mov w21, 0
.Lcell:
    ldrb w22, [x20, w21, uxtw]
    addr x9, head_cell
    ldr w9, [x9]
    cmp w21, w9
    mov w10, 3                 // Distinct palette entry for the head.
    csel w22, w10, w22, eq
    ldrb w9, [x19, w21, uxtw]
    cmp w9, w22
    b.eq .Lnext
    mov w9, COLS
    udiv w10, w21, w9
    msub w11, w10, w9, w21
    mov w9, 12
    mul w0, w11, w9
    mul w1, w10, w9
    add w1, w1, #24
    mov w2, 12
    mov w3, 12
    adr x9, palette
    ldrh w4, [x9, w22, uxtw #1]
    bl lcd_rect
    cbnz w0, .Lboard_done
    strb w22, [x19, w21, uxtw]
.Lnext:
    add w21, w21, #1
    cmp w21, CELLS
    b.lo .Lcell
    addr x9, score
    ldr w22, [x9]
    addr x9, drawn_score
    ldr w10, [x9]
    mov w0, 0
    cmp w22, w10
    b.eq .Lboard_done
    mov w0, w22
    mov w1, HUD
    bl render_score
    cbnz w0, .Lboard_done
    addr x9, drawn_score
    str w22, [x9]
.Lboard_done:
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    leave

// w0=score, w1=background color. Draw three digits centered in the bar.
render_score:
    enter
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    mov w19, w0
    mov w4, w1
    mov w0, 0
    mov w1, 0
    mov w2, 240
    mov w3, 24
    bl lcd_rect
    cbnz w0, .Lscore_done
    mov w20, 100
    mov w21, 98
.Ldigit:
    udiv w9, w19, w20
    msub w19, w9, w20, w19
    adr x10, digits
    ldrh w22, [x10, w9, uxtw #1]
    mov w0, w21
    mov w1, w22
    bl draw_digit
    cbnz w0, .Lscore_done
    add w21, w21, #16
    mov w9, 10
    udiv w20, w20, w9
    cbnz w20, .Ldigit
.Lscore_done:
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    leave

draw_digit:
    enter
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    mov w19, w0
    mov w20, w1
    mov w21, w0
    // Draw rows top-first so the LCD mirrors the glyphs vertically.
    mov w22, 2
.Ldot:
    tbz w20, #0, .Lskip_dot
    // Mirror each four-pixel dot across the 240-pixel score bar.
    mov w0, 236
    sub w0, w0, w21
    mov w1, w22
    mov w2, 4
    mov w3, 4
    mov w4, WHITE
    bl lcd_rect
    cbnz w0, .Ldigit_done
.Lskip_dot:
    lsr w20, w20, #1
    add w21, w21, #4
    sub w9, w21, w19
    cmp w9, #12
    b.ne .Ldot
    mov w21, w19
    add w22, w22, #4
    cmp w22, #22
    b.lo .Ldot
    mov w0, 0
.Ldigit_done:
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    leave

render_diagnostic:
    enter
    stp x19, x20, [sp, #-16]!
    adr x19, test_rectangles
    mov w20, 8
.Ltest_rect:
    ldp w0, w1, [x19], #8
    ldp w2, w3, [x19], #8
    ldr w4, [x19], #4
    bl lcd_rect
    cbnz w0, .Ltest_done
    subs w20, w20, #1
    b.ne .Ltest_rect
.Ltest_done:
    ldp x19, x20, [sp], #16
    leave

.balign 4
palette: .hword BACKGROUND, BODY_COLOR, FOOD_COLOR, HEAD_COLOR
digits: .hword 31599, 29850, 29671, 31207, 18925, 31183, 31695, 18727, 31727, 31215
.balign 4
test_rectangles:
    .word 0, 0, 240, 240, BACKGROUND
    .word 0, 0, 240, 2, WHITE
    .word 0, 238, 240, 2, WHITE
    .word 0, 2, 2, 236, WHITE
    .word 238, 2, 2, 236, WHITE
    .word 12, 80, 64, 80, 0xf800
    .word 88, 80, 64, 80, 0x07e0
    .word 164, 80, 64, 80, 0x001f

.bss
.balign 4
drawn_score: .skip 4
drawn_board: .skip CELLS
