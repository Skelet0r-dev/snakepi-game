#include "common.inc"

.equ MENU, 3
.equ SCOREBOARD, 4
.equ INITIALS, 5
.equ TICK_NS, 150000000

.global main
main:
    enter
    stp x19, x20, [sp, #-16]!
    stp x21, x22, [sp, #-16]!
    stp x23, x24, [sp, #-16]!
    stp x25, x26, [sp, #-16]!
    stp x27, x28, [sp, #-16]!
    mov w24, 0
    cmp w0, #1
    b.eq .Llaunch
    cmp w0, #2
    b.ne .Lusage
    ldr x0, [x1, #8]
    addr x1, diagnostic_option
    bl strcmp
    cbnz w0, .Lusage
    mov w24, 1
.Llaunch:
    mov w0, 2                  // SIGINT
    addr x1, request_stop
    bl signal
    mov w0, 15                 // SIGTERM
    addr x1, request_stop
    bl signal
    bl gpio_init
    cbnz w0, .Lgpio_error
    bl lcd_init
    cbnz w0, .Llcd_init_error
    mov w21, 0                 // previous GPIO sample
    mov w22, 0                 // debounced GPIO bits
    mov w20, NONE              // one queued turn
    mov x23, 0                 // next movement deadline
    cbnz w24, .Ldiagnostic
    mov x0, 0
    bl time
    bl srand
    bl scores_load
    cbz w0, .Lhome
    addr x0, scores_load_error
    bl puts
    b .Lhome
.Ldiagnostic:
    bl render_diagnostic
    cbnz w0, .Llcd_error
    addr x0, diagnostic_help
    bl puts
.Lpoll:
    addr x9, stopping
    ldr w9, [x9]
    cbnz w9, .Lsuccess
    bl gpio_input
    tbnz w0, #31, .Linput_error
    mov w25, 0
    cmp w0, w21
    b.ne .Lraw
    bic w25, w0, w22           // rising edges after two equal samples
    mov w22, w0
.Lraw:
    mov w21, w0
    cbnz w24, .Lreport
    cbz w19, .Lplaying
    cmp w19, MENU
    b.eq .Lmenu_input
    cmp w19, SCOREBOARD
    b.eq .Lscoreboard_input
    b .Linitials_input
.Lhome:
    mov w19, MENU
    mov w27, 0
.Ldraw_menu:
    mov w0, w27
    bl arcade_menu
    b .Lscreen_result
.Lmenu_input:
    tbnz w25, #4, .Lmenu_select
    tst w25, #3
    b.eq .Lsleep
    eor w27, w27, #1
    b .Ldraw_menu
.Lmenu_select:
    cbnz w27, .Lopen_scores
    bl game_reset
    bl render_reset
    cbnz w0, .Llcd_error
    mov w19, RUNNING
    mov w26, RIGHT
    mov w20, NONE
    bl now_ns
    tbnz x0, #63, .Lclock_error
    b .Lschedule
.Lplaying:
    cmp w20, NONE
    b.ne .Lcheck_tick
    and w9, w25, #15
    eor w10, w26, #1
    mov w11, 1
    lsl w10, w11, w10
    bic w9, w9, w10            // reject the direction opposite the heading
    lsl w10, w11, w26
    bic w9, w9, w10            // ignore a press in the current direction
    cbz w9, .Lcheck_tick
    rbit w9, w9
    clz w20, w9
.Lcheck_tick:
    bl now_ns
    tbnz x0, #63, .Lclock_error
    cmp x0, x23
    b.lo .Lsleep
    mov w0, w20
    cmp w20, NONE
    csel w26, w26, w20, eq
    bl game_step
    mov w19, w0
    mov w20, NONE
    bl render_board
    cbnz w0, .Llcd_error
    cbnz w19, .Lround_end
    // Keep cadence, but skip catch-up moves after a long display stall.
    ldr x9, =TICK_NS
    add x23, x23, x9
    bl now_ns
    tbnz x0, #63, .Lclock_error
    cmp x23, x0
    b.hi .Lsleep
.Lschedule:
    ldr x9, =TICK_NS
    add x23, x0, x9
    b .Lsleep
.Lround_end:
    addr x2, initials
    mov w9, #0x4141
    movk w9, #0x0041, lsl #16
    str w9, [x2]              // AAA plus a terminator.
    mov w27, 0
    cmp w19, WON
    cset w0, eq
    addr x9, score
    ldr w1, [x9]
    mov w19, INITIALS
    bl arcade_entry
    b .Lscreen_result
.Linitials_input:
    tbnz w25, #4, .Lconfirm_letter
    // The arcade panel mirrors X relative to the gameplay coordinates.
    tbnz w25, #3, .Lprevious_letter
    tbnz w25, #2, .Lnext_letter
    tst w25, #3
    b.eq .Lsleep
    addr x9, initials
    ldrb w10, [x9, w27, uxtw]
    tbz w25, #0, .Ldecrement_letter
    add w10, w10, #1
    cmp w10, #'Z' + 1
    mov w11, #'A'
    b .Lwrap_letter
.Ldecrement_letter:
    sub w10, w10, #1
    cmp w10, #'A' - 1
    mov w11, #'Z'
.Lwrap_letter:
    csel w10, w11, w10, eq
    strb w10, [x9, w27, uxtw]
    b .Ldraw_initials
.Lprevious_letter:
    cbz w27, .Lsleep
    sub w27, w27, #1
    b .Ldraw_initials
.Lconfirm_letter:
    cmp w27, #2
    b.eq .Lsave_score
.Lnext_letter:
    cmp w27, #2
    b.eq .Lsleep
    add w27, w27, #1
.Ldraw_initials:
    mov w2, 0
    b .Linitials_update
.Lsave_score:
    addr x9, score
    ldr w0, [x9]
    addr x9, initials
    ldr w1, [x9]
    bl scores_save
    cbz w0, .Lopen_scores
    addr x0, scores_write_error
    bl puts
    mov w2, 1
.Linitials_update:
    addr x0, initials
    mov w1, w27
    bl arcade_initials
    b .Lscreen_result
.Lopen_scores:
    mov w19, SCOREBOARD
    mov w27, 0
.Ldraw_scores:
    mov w0, w27
    bl arcade_scores
    b .Lscreen_result
.Lscoreboard_input:
    tbnz w25, #4, .Lhome
    tbnz w25, #0, .Lprevious_page
    tbz w25, #1, .Lsleep
    add w9, w27, SCORE_PAGE
    addr x10, scores_count
    ldr w10, [x10]
    cmp w9, w10
    b.hs .Lsleep
    mov w27, w9
    b .Ldraw_scores
.Lprevious_page:
    cbz w27, .Lsleep
    sub w27, w27, SCORE_PAGE
    b .Ldraw_scores
.Lscreen_result:
    cbnz w0, .Llcd_error
    b .Lsleep
.Lreport:
    cbz w25, .Lsleep
    adr x26, joystick_names
.Lreport_next:
    rbit w9, w25
    clz w9, w9
    mov w10, 1
    lsl w10, w10, w9
    bic w25, w25, w10
    ldr w9, [x26, w9, uxtw #2]
    add x0, x26, w9, sxtw
    bl puts
    mov x0, 0
    bl fflush
    cbnz w25, .Lreport_next
.Lsleep:
    mov w0, 5000
    bl usleep
    b .Lpoll

.Lusage:
    addr x0, usage
    bl puts
    mov w19, 2
    b .Lreturn
.Lgpio_error:
    addr x0, gpio_error
    b .Lerror
.Llcd_init_error:
    addr x0, lcd_init_error
    b .Lerror
.Linput_error:
    addr x0, input_error
    b .Lerror
.Llcd_error:
    addr x0, lcd_error
    b .Lerror
.Lclock_error:
    addr x0, clock_error
.Lerror:
    bl puts
    mov w19, 1
    b .Lcleanup
.Lsuccess:
    mov w19, 0
.Lcleanup:
    bl lcd_close
    bl gpio_close
.Lreturn:
    mov w0, w19
    ldp x27, x28, [sp], #16
    ldp x25, x26, [sp], #16
    ldp x23, x24, [sp], #16
    ldp x21, x22, [sp], #16
    ldp x19, x20, [sp], #16
    leave

now_ns:
    enter
    sub sp, sp, #16
    mov w0, 1                  // CLOCK_MONOTONIC
    mov x1, sp
    bl clock_gettime
    cbnz w0, .Ltime_error
    ldp x9, x10, [sp]
    ldr x11, =1000000000
    madd x0, x9, x11, x10
    b .Ltime_done
.Ltime_error:
    mov x0, -1
.Ltime_done:
    add sp, sp, #16
    leave

request_stop:
    addr x9, stopping
    mov w10, 1
    str w10, [x9]
    ret

.balign 4
joystick_names:
    .word joy_up - joystick_names, joy_down - joystick_names
    .word joy_left - joystick_names, joy_right - joystick_names
    .word joy_press - joystick_names

.section .rodata
diagnostic_option: .asciz "--diagnostic"
diagnostic_help: .asciz "Check the white border and RGB blocks. Press the joystick in all directions and click its center. Ctrl+C exits."
usage: .asciz "Usage: ./snake [--diagnostic]"
gpio_error: .asciz "GPIO setup failed. Check access to /dev/gpiochip0 and whether the HAT GPIO lines are available."
lcd_init_error: .asciz "LCD setup failed. Enable SPI0 and check access to /dev/spidev0.0 and the HAT connection."
input_error: .asciz "Could not read the HAT joystick."
lcd_error: .asciz "LCD transfer failed."
clock_error: .asciz "Could not read the monotonic clock."
scores_load_error: .asciz "Could not load snake-scores.bin. The original file will be preserved."
scores_write_error: .asciz "Could not save snake-scores.bin."

.text
joy_up: .asciz "Up"
joy_down: .asciz "Down"
joy_left: .asciz "Left"
joy_right: .asciz "Right"
joy_press: .asciz "Center"
.balign 4

.bss
.balign 4
stopping: .skip 4
initials: .skip 4
