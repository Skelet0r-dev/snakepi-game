.macro addr reg, symbol
    adrp \reg, \symbol
    add \reg, \reg, :lo12:\symbol
.endm
.macro enter
    stp x29, x30, [sp, #-16]!
    mov x29, sp
.endm
.macro leave
    ldp x29, x30, [sp], #16
    ret
.endm
.equ COLS, 20
.equ ROWS, 18
.equ CELLS, COLS * ROWS
.equ UP, 0
.equ DOWN, 1
.equ LEFT, 2
.equ RIGHT, 3
.equ NONE, 4
.equ RUNNING, 0
.equ LOST, 1
.equ WON, 2
.equ SCORE_PAGE, 6
.section .note.GNU-stack,"",%progbits
.text
