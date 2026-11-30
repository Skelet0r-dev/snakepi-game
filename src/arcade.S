#include "common.inc"

.equ DARK, 0x0863
.equ WHITE, 0xffff
.equ GREEN, 0xafe5
.equ MUTED, 0xae1a
.equ RED, 0xfa49

.global arcade_menu, arcade_scores, arcade_entry, arcade_initials

// Draw a label and propagate any LCD error to the calling screen.
.macro label x, y, message, color
    mov w0, \x
    mov w1, \y
    addr x2, \message
    mov w3, \color
    bl text_draw
    cbnz w0, .Lscreen_done
.endm

// All screen routines use the same stack frame and error return.
.macro screen_enter
    enter
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    sub sp, sp, #32              // Space for one formatted zero-terminated line.
.endm

arcade_menu:
    screen_enter
    mov w19, w0                 // 0 = Start, 1 = Scoreboard
    bl clear_screen
    cbnz w0, .Lscreen_done
    mov w0, 25
    mov w1, 26
    addr x2, title
    mov w3, GREEN
    mov w4, 10
    bl text_draw_scaled
    cbnz w0, .Lscreen_done
    cmp w19, #0
    mov w20, RED
    mov w21, WHITE
    csel w3, w20, w21, eq
    mov w0, 82
    mov w1, 105
    addr x2, start
    bl text_draw
    cbnz w0, .Lscreen_done
    cmp w19, #1
    csel w3, w20, w21, eq
    mov w0, 42
    mov w1, 153
    addr x2, scoreboard
    bl text_draw
    b .Lscreen_done

// w0 is the zero-based index of the first displayed score.
arcade_scores:
    screen_enter
    mov w19, w0
    bl clear_screen
    cbnz w0, .Lscreen_done
    label 42, 12, scoreboard, GREEN
    addr x9, scores_head
    ldr x20, [x9]
    cbz x20, .Lempty
    mov w9, w19
.Lseek:
    cbz w9, .Lfirst_row
    ldr x20, [x20]
    sub w9, w9, #1
    b .Lseek
.Lfirst_row:
    mov w21, 44
.Lrow:
    mov x0, sp
    mov w1, 32
    addr x2, score_format
    add x3, x20, #12
    ldr w4, [x20, #8]
    bl snprintf
    mov w0, 50
    mov w1, w21
    mov x2, sp
    mov w3, WHITE
    bl text_draw
    cbnz w0, .Lscreen_done
    ldr x20, [x20]
    cbz x20, .Lboard_help
    add w21, w21, #24
    cmp w21, #(44 + SCORE_PAGE * 24)
    b.lo .Lrow
    b .Lboard_help
.Lempty:
    label 50, 96, empty, WHITE
.Lboard_help:
    label 18, 190, page_help, MUTED
    label 42, 216, board_help, MUTED
    b .Lscreen_done

// w0 = won flag, w1 = final numeric score, x2 = initials.
arcade_entry:
    screen_enter
    mov w19, w0
    mov w20, w1
    mov x21, x2
    bl clear_screen
    cbnz w0, .Lscreen_done
    cbnz w19, .Lwon
    label 50, 16, game_over, RED
    b .Lprint_score
.Lwon:
    label 66, 16, you_win, GREEN
.Lprint_score:
    mov x0, sp
    mov w1, 32
    addr x2, final_format
    mov w3, w20
    bl snprintf
    mov w0, 50
    mov w1, 49
    mov x2, sp
    mov w3, WHITE
    bl text_draw
    cbnz w0, .Lscreen_done
    label 10, 81, enter_name, GREEN
    mov x0, x21
    mov w1, 0
    mov w2, 0
    bl arcade_initials
    b .Lscreen_done

// x0 = initials, w1 = selected letter, w2 = show a save error.
arcade_initials:
    screen_enter
    mov x19, x0
    mov w20, w1
    mov w22, w2
    mov w0, 0
    mov w1, 110
    mov w2, 240
    mov w3, 46
    mov w4, DARK
    bl panel_rect
    cbnz w0, .Lscreen_done
    mov w21, 0
.Linitial:
    ldrb w9, [x19, w21, uxtw]
    strh w9, [sp]               // One character followed by NUL.
    mov w9, 32
    mov w10, 82
    madd w0, w21, w9, w10
    mov w1, 116
    mov x2, sp
    cmp w20, w21
    mov w9, RED
    mov w10, WHITE
    csel w3, w9, w10, eq
    bl text_draw
    cbnz w0, .Lscreen_done
    add w21, w21, #1
    cmp w21, #3
    b.lo .Linitial
    mov w9, 32
    mov w10, 82
    madd w0, w20, w9, w10
    mov w1, 139
    mov w2, 12
    mov w3, 3
    mov w4, RED
    bl panel_rect
    cbnz w0, .Lscreen_done
    mov w0, 0
    mov w1, 216
    mov w2, 240
    mov w3, 24
    mov w4, DARK
    bl panel_rect
    cbnz w0, .Lscreen_done
    cbz w22, .Lscreen_done
    label 34, 216, save_failed, RED
.Lscreen_done:
    add sp, sp, #32
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    leave

clear_screen:
    mov w0, 0
    mov w1, 0
    mov w2, 240
    mov w3, 240
    mov w4, DARK
    b panel_rect

// Match the score's horizontal mirror and the LCD's vertical mirror.
panel_rect:
    add w9, w0, w2
    mov w0, 240
    sub w0, w0, w9
    b lcd_rect

// Draw 3x5 glyphs. w0=x, w1=y, x2=ASCII, w3=color, w4=scale.
text_draw:
    mov w4, 4
text_draw_scaled:
    enter
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    str x25, [sp, #-16]!
    mov w19, w0
    mov w20, w1
    mov x21, x2
    mov w22, w3
    mov w25, w4
.Lchar:
    ldrb w9, [x21], #1
    cbz w9, .Ltext_ok
    sub w10, w9, #'A'
    cmp w10, #25
    b.ls .Lletter
    sub w10, w9, #'0'
    cmp w10, #9
    b.hi .Lnext_char
    addr x9, digits
    b .Lglyph
.Lletter:
    adr x9, letters
.Lglyph:
    ldrh w23, [x9, w10, uxtw #1]
    mov w24, 0
.Lpixel:
    tbz w23, #0, .Lnext_pixel
    mov w9, 3
    udiv w10, w24, w9
    msub w11, w10, w9, w24
    madd w0, w11, w25, w19
    madd w1, w10, w25, w20
    mov w2, w25
    mov w3, w25
    mov w4, w22
    bl panel_rect
    cbnz w0, .Ltext_done
.Lnext_pixel:
    lsr w23, w23, #1
    add w24, w24, #1
    cbnz w23, .Lpixel
.Lnext_char:
    add w19, w19, w25, lsl #2
    b .Lchar
.Ltext_ok:
    mov w0, 0
.Ltext_done:
    ldr x25, [sp], #16
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    leave

.balign 2
letters: .hword 23530, 15083, 25166, 15211, 29391, 4815, 27470, 23533, 29847, 11044, 23277, 29257, 23549, 24573, 11114, 4843, 26474, 23275, 14478, 9367, 31597, 11117, 24557, 23213, 9389, 29351

.section .rodata
title: .asciz "SNAKE"
start: .asciz "START"
scoreboard: .asciz "SCOREBOARD"
empty: .asciz "NO SCORES"
page_help: .asciz "UP DOWN PAGES"
board_help: .asciz "CLICK BACK"
score_format: .asciz "%s   %03u"
game_over: .asciz "GAME OVER"
you_win: .asciz "YOU WIN"
final_format: .asciz "SCORE %03u"
enter_name: .asciz "ENTER INITIALS"
save_failed: .asciz "SAVE FAILED"
