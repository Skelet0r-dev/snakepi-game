#include "common.inc"

// Each node has a next pointer followed by the eight-byte disk record.
// The record is a little-endian score and three uppercase letters plus NUL.
.equ NEXT, 0
.equ VALUE, 8
.equ NAME, 12
.equ RECORD, 8
.equ NODE, 16

.global scores_load, scores_save, scores_head, scores_count

scores_load:
    enter
    stp x19, x20, [sp, #-16]!
    sub sp, sp, #16
    addr x0, score_path
    addr x1, read_mode
    bl fopen
    cbz x0, .Lopen_failed
    mov x19, x0
    addr x20, scores_head
    mov w9, CELLS - 3
    str w9, [sp, #8]             // Previous score, for order validation.
.Lread:
    mov x0, sp
    mov w1, 1
    mov w2, RECORD
    mov x3, x19
    bl fread
    cbz x0, .Lread_end
    cmp x0, RECORD
    b.ne .Lbad_file
    ldr w9, [sp]
    ldr w10, [sp, #8]
    cmp w9, w10
    b.hi .Lbad_file
    str w9, [sp, #8]
    ldrb w9, [sp, #7]
    cbnz w9, .Lbad_file
    mov w10, 4
.Lvalidate:
    ldrb w9, [sp, w10, uxtw]
    sub w9, w9, #'A'
    cmp w9, #25
    b.hi .Lbad_file
    add w10, w10, #1
    cmp w10, #7
    b.lo .Lvalidate
    mov w0, NODE
    bl malloc
    cbz x0, .Lbad_file
    ldr x9, [sp]
    stp xzr, x9, [x0]
    str x0, [x20]
    mov x20, x0
    addr x9, scores_count
    ldr w10, [x9]
    add w10, w10, #1
    str w10, [x9]
    b .Lread
.Lread_end:
    mov x0, x19
    bl ferror
    cbnz w0, .Lbad_file
    mov x0, x19
    bl fclose
    cbnz w0, .Ldisable_saving
    b .Lloaded
.Lbad_file:
    mov x0, x19
    bl fclose
    b .Ldisable_saving
.Lopen_failed:
    bl __errno_location
    ldr w9, [x0]
    cmp w9, #2                   // ENOENT means a new scoreboard.
    b.eq .Lloaded
.Ldisable_saving:
    addr x9, load_failed
    mov w10, 1
    str w10, [x9]
    mov w0, -1
    b .Lload_done
.Lloaded:
    mov w0, 0
.Lload_done:
    add sp, sp, #16
    ldp x19, x20, [sp], #16
    leave

// w0 = score, w1 = packed initials with a trailing zero.
// Ties are inserted after earlier entries with the same score.
scores_save:
    enter
    stp x19, x20, [sp, #-16]!
    sub sp, sp, #16
    stp w0, w1, [sp]
    addr x9, load_failed
    ldr w9, [x9]
    cbnz w9, .Lsave_error
    mov w0, NODE
    bl malloc
    cbz x0, .Lsave_error
    mov x19, x0
    ldp w9, w10, [sp]
    stp w9, w10, [x19, #VALUE]
    addr x20, scores_head
.Lfind:
    ldr x10, [x20]
    cbz x10, .Linsert
    ldr w11, [x10, #VALUE]
    cmp w9, w11
    b.hi .Linsert
    mov x20, x10
    b .Lfind
.Linsert:
    str x10, [x19, #NEXT]
    str x19, [x20]
    bl write_scores
    cbnz w0, .Lundo
    addr x9, scores_count
    ldr w10, [x9]
    add w10, w10, #1
    str w10, [x9]
    b .Lsave_done
.Lundo:
    ldr x9, [x19, #NEXT]
    str x9, [x20]
    mov x0, x19
    bl free
.Lsave_error:
    mov w0, -1
.Lsave_done:
    add sp, sp, #16
    ldp x19, x20, [sp], #16
    leave

// Write a same-directory temporary file and replace the table only on success.
write_scores:
    enter
    stp x19, x20, [sp, #-16]!
    sub sp, sp, #32
    mov x0, sp
    addr x1, temp_path
    mov w2, temp_end - temp_path
    bl memcpy
    mov x0, sp
    bl mkstemp
    tbnz w0, #31, .Lwrite_error
    mov w19, w0
    addr x9, scores_head
    ldr x20, [x9]
.Lwrite:
    cbz x20, .Lflush
    mov w0, w19
    add x1, x20, #VALUE
    mov w2, RECORD
    bl write
    cmp x0, RECORD
    b.ne .Lclose_bad
    ldr x20, [x20, #NEXT]
    b .Lwrite
.Lflush:
    mov w0, w19
    bl fsync
    cbnz w0, .Lclose_bad
    mov w0, w19
    bl close
    cbnz w0, .Lunlink
    mov x0, sp
    addr x1, score_path
    bl rename
    cbz w0, .Lwrite_done
    b .Lunlink
.Lclose_bad:
    mov w0, w19
    bl close
.Lunlink:
    mov x0, sp
    bl unlink
.Lwrite_error:
    mov w0, -1
.Lwrite_done:
    add sp, sp, #32
    ldp x19, x20, [sp], #16
    leave

.section .rodata
score_path: .asciz "snake-scores.bin"
temp_path: .asciz "snake-scores.tmp.XXXXXX"
temp_end:
read_mode: .asciz "rb"

.bss
.balign 8
scores_head: .skip 8
scores_count: .skip 4
load_failed: .skip 4
