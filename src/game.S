#include "common.inc"

// Cell values used by both the game and renderer.
.equ EMPTY, 0
.equ BODY, 1
.equ FOOD, 2

.global game_reset, game_step, board, head_cell, score, game_status
game_reset:
    enter
    addr x0, board
    mov w1, EMPTY
    mov w2, CELLS
    bl memset
    addr x9, snake
    mov w10, 187
    strh w10, [x9]
    mov w10, 188
    strh w10, [x9, #2]
    mov w10, 189
    strh w10, [x9, #4]
    addr x9, board
    mov w11, BODY
    strb w11, [x9, #187]
    strb w11, [x9, #188]
    strb w11, [x9, #189]
    addr x9, tail_slot
    stp wzr, wzr, [x9]           // tail slot and score
    mov w11, 2
    str w11, [x9, #8]            // head slot
    str w10, [x9, #12]           // head cell
    mov w11, RIGHT
    str w11, [x9, #16]
    str wzr, [x9, #20]           // status
    bl place_food
    leave

// w0 is the requested direction (or NONE). Returns the current status.
game_step:
    enter
    mov w12, w0
    addr x9, tail_slot
    ldr w0, [x9, #20]
    cbnz w0, .Ldone
    // w12 holds the request while w0 holds the return status.
.Lmove:
    ldr w10, [x9, #16]
    cmp w12, #NONE
    b.hs .Ldirection
    eor w11, w10, #1
    cmp w11, w12
    csel w10, w10, w12, eq
.Ldirection:
    str w10, [x9, #16]
    ldr w11, [x9, #12]
    mov w13, COLS
    udiv w14, w11, w13
    msub w15, w14, w13, w11
    adr x16, .Ldx
    ldrsb w17, [x16, w10, uxtw]
    add w15, w15, w17
    adr x16, .Ldy
    ldrsb w17, [x16, w10, uxtw]
    add w14, w14, w17
    cmp w15, COLS
    b.hs .Lcollision
    cmp w14, ROWS
    b.hs .Lcollision
    madd w11, w14, w13, w15

    addr x13, board
    addr x14, snake
    ldrb w15, [x13, w11, uxtw]
    cmp w15, FOOD
    b.eq .Lgrow
    ldr w16, [x9]
    ldrh w17, [x14, w16, uxtw #1]
    cmp w15, BODY
    b.ne .Lvacate
    cmp w11, w17
    b.ne .Lcollision
.Lvacate:
    strb wzr, [x13, w17, uxtw]
    add w16, w16, #1
    cmp w16, CELLS
    csel w16, wzr, w16, eq
    str w16, [x9]
    b .Ladvance
.Lgrow:
    ldr w16, [x9, #4]
    add w16, w16, #1
    str w16, [x9, #4]
.Ladvance:
    ldr w16, [x9, #8]
    add w16, w16, #1
    cmp w16, CELLS
    csel w16, wzr, w16, eq
    str w16, [x9, #8]
    str w11, [x9, #12]
    strh w11, [x14, w16, uxtw #1]
    mov w17, BODY
    strb w17, [x13, w11, uxtw]
    cmp w15, FOOD
    b.ne .Ldone
    ldr w16, [x9, #4]
    cmp w16, CELLS - 3
    b.eq .Lwin
    bl place_food
    mov w0, RUNNING
    leave
.Ldone:
    leave
.Lcollision:
    mov w0, LOST
    b .Lstatus
.Lwin:
    mov w0, WON
.Lstatus:
    str w0, [x9, #20]
    leave

// Select an index among free cells, then scan once to locate it.
place_food:
    enter
    bl rand
    addr x9, score
    ldr w10, [x9]
    mov w11, CELLS - 3
    sub w11, w11, w10
    udiv w12, w0, w11
    msub w0, w12, w11, w0
    addr x9, board
.Lfind_free:
    ldrb w10, [x9], #1
    cbnz w10, .Lfind_free
    subs w0, w0, #1
    b.pl .Lfind_free
    mov w10, FOOD
    sturb w10, [x9, #-1]
    leave

.Ldx: .byte 0, 0, -1, 1
.Ldy: .byte -1, 1, 0, 0

.bss
.balign 4
tail_slot: .skip 4
score: .skip 4
head_slot: .skip 4
head_cell: .skip 4
direction: .skip 4
game_status: .skip 4
snake: .skip CELLS * 2
board: .skip CELLS
