; ==========================================
; SIMPLE STOPWATCH (Emu8086)
; Keys:
; S - Start / Stop toggle
; R - Reset
; Q - Quit
; ==========================================

.MODEL SMALL
.STACK 100H
.DATA

elapsed_time db 0       ; elapsed seconds
running db 0            ; 0 = stopped, 1 = running
msg_prompt db 0Dh,0Ah,'Command (S=Start/Stop, R=Reset, Q=Quit): $'
msg_running db 0Dh,0Ah,'Stopwatch started.$'
msg_stopped db 0Dh,0Ah,'Stopwatch stopped.$'
msg_reset db 0Dh,0Ah,'Stopwatch reset.$'
msg_time db 0Dh,0Ah,'Elapsed Time: $'
msg_quit db 0Dh,0Ah,'Exiting...$'

.CODE
start:
    mov ax, @DATA
    mov ds, ax

main_loop:
    mov dx, offset msg_prompt
    call print_string
    call get_char         ; get user input

    cmp al, 'S'
    je toggle_start_stop
    cmp al, 's'
    je toggle_start_stop
    cmp al, 'R'
    je reset_stopwatch
    cmp al, 'r'
    je reset_stopwatch
    cmp al, 'Q'
    je exit_program
    cmp al, 'q'
    je exit_program
    jmp main_loop

; -----------------------------
toggle_start_stop:
    cmp running, 0
    je do_start
do_stop:
    mov running, 0
    mov dx, offset msg_stopped
    call print_string
    jmp main_loop

do_start:
    mov running, 1
    mov dx, offset msg_running
    call print_string

timer_loop:
    cmp running, 1
    jne main_loop

    call delay_one_second

    inc elapsed_time
    call show_time

    ; check for user input
    mov ah, 01h
    int 16h
    jz timer_loop ; no key, keep looping

    mov ah, 00h
    int 16h        ; read key
    cmp al, 'S'
    je toggle_start_stop
    cmp al, 's'
    je toggle_start_stop
    cmp al, 'R'
    je reset_stopwatch
    cmp al, 'r'
    je reset_stopwatch
    cmp al, 'Q'
    je exit_program
    cmp al, 'q'
    je exit_program
    jmp timer_loop

; -----------------------------
reset_stopwatch:
    mov elapsed_time, 0
    mov dx, offset msg_reset
    call print_string
    jmp main_loop

; -----------------------------
show_time:
    mov dx, offset msg_time
    call print_string

    mov al, elapsed_time
    call print_number
    mov ah, 02h
    mov dl, 's'
    int 21h
    ret

; -----------------------------
delay_one_second:
    mov cx, 0FFFFh
d1: loop d1
    mov cx, 0FFFFh
d2: loop d2
    ret

; -----------------------------
print_string:
    mov ah, 09h
    int 21h
    ret

; -----------------------------
get_char:
    mov ah, 08h
    int 21h
    ret

; -----------------------------
print_number:
    mov ah, 0
    mov bl, 10
    div bl          ; AL = tens, AH = ones
    add al, '0'
    mov dl, al
    mov ah, 02h
    int 21h
    mov al, ah
    add al, '0'
    mov dl, al
    mov ah, 02h
    int 21h
    ret

; -----------------------------
exit_program:
    mov dx, offset msg_quit
    call print_string
    mov ah, 4Ch
    int 21h
