// Include the game so fixtures can set private state without exporting it.
#include "../src/game.S"

.macro expect register, value, failure
    cmp \register, #\value
    b.ne \failure
.endm

.text
.global main
main:
    enter
    bl game_reset
    mov w0, LEFT
    bl game_step
    expect w0, RUNNING, .Lmove_failed
    addr x9, head_cell
    ldr w9, [x9]
    expect w9, 190, .Lmove_failed

    bl game_reset
    sub sp, sp, #16
    mov w9, 10
    str w9, [sp]
.Lapproach_wall:
    mov w0, NONE
    bl game_step
    ldr w9, [sp]
    sub w9, w9, #1
    str w9, [sp]
    cbz w9, .Lwall_edge
    cbz w0, .Lapproach_wall
.Lwall_edge:
    add sp, sp, #16
    expect w0, RUNNING, .Lwall_failed
    mov w0, NONE
    bl game_step
    expect w0, LOST, .Lwall_failed

    bl game_reset
    addr x9, board
    strb wzr, [x9]             // Replace the deterministic food at cell zero.
    mov w10, FOOD
    strb w10, [x9, #190]
    mov w0, RIGHT
    bl game_step
    expect w0, RUNNING, .Lgrowth_failed
    addr x9, tail_slot
    ldp w10, w11, [x9]
    expect w10, 0, .Lgrowth_failed
    expect w11, 1, .Lgrowth_failed
    addr x9, board
    ldrb w10, [x9, #187]
    expect w10, BODY, .Lgrowth_failed

    // A four-cell square where the next head position is the current tail.
    // Change the fixture's tail index to test a body collision.
    bl square_fixture
    mov w0, LEFT
    bl game_step
    expect w0, RUNNING, .Ltail_failed
    addr x9, head_cell
    ldr w9, [x9]
    expect w9, 168, .Ltail_failed
    bl square_fixture
    addr x9, tail_slot
    mov w10, 1
    str w10, [x9]
    mov w0, LEFT
    bl game_step
    expect w0, LOST, .Lbody_failed

    bl game_reset
    addr x0, board
    mov w1, BODY
    mov w2, CELLS
    bl memset
    addr x9, board
    mov w10, FOOD
    strb w10, [x9, #190]
    addr x9, score
    mov w10, CELLS - 4
    str w10, [x9]
    mov w0, RIGHT
    bl game_step
    expect w0, WON, .Lwin_failed
    addr x9, score
    ldr w9, [x9]
    expect w9, CELLS - 3, .Lwin_failed
    mov w0, DOWN
    bl game_step
    expect w0, WON, .Lwin_failed

    addr x0, passed
    bl puts
    mov w0, 0
    leave
.Lmove_failed:
    addr x0, move_failed
    b .Lfail
.Lwall_failed:
    addr x0, wall_failed
    b .Lfail
.Lgrowth_failed:
    addr x0, growth_failed
    b .Lfail
.Ltail_failed:
    addr x0, tail_failed
    b .Lfail
.Lbody_failed:
    addr x0, body_failed
    b .Lfail
.Lwin_failed:
    addr x0, win_failed
.Lfail:
    bl puts
    mov w0, 1
    leave

square_fixture:
    enter
    addr x0, board
    mov w1, EMPTY
    mov w2, CELLS
    bl memset
    addr x9, board
    mov w10, BODY
    strb w10, [x9, #168]
    strb w10, [x9, #188]
    strb w10, [x9, #189]
    strb w10, [x9, #169]
    addr x9, snake
    mov w10, 168
    strh w10, [x9]
    mov w10, 188
    strh w10, [x9, #2]
    mov w10, 189
    strh w10, [x9, #4]
    mov w10, 169
    strh w10, [x9, #6]
    addr x9, tail_slot
    mov w11, 1
    stp wzr, w11, [x9]
    mov w11, 3
    stp w11, w10, [x9, #8]
    mov w11, UP
    stp w11, wzr, [x9, #16]
    leave

// Force reproducible food away from the tested opening moves.
.global rand
rand:
    mov w0, 0
    ret

.section .rodata
passed: .asciz "PASS: reversal, movement, wall, growth, tail, body, and full-board win"
move_failed: .asciz "FAIL: movement or reversal"
wall_failed: .asciz "FAIL: wall collision"
growth_failed: .asciz "FAIL: growth"
tail_failed: .asciz "FAIL: vacating tail"
body_failed: .asciz "FAIL: body collision"
win_failed: .asciz "FAIL: full-board win"
