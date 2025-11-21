.model small
.stack 100h
.data
    centisec db 0    ; Centiseconds (0-99)
    seconds  db 0    ; Seconds (0-59)
    minutes  db 0    ; Minutes (0-59)
    running  db 0    ; Flag to track if stopwatch is running
    msg1     db 'Stopwatch - Space: Start/Stop, ESC: Exit', 13, 10, '$'
    msg2     db 'Time: ', '$'
    clear    db '                    ', 13, '$'  ; Clear line

.code
main proc
    mov ax, @data
    mov ds, ax

    ; Display instructions
    mov ah, 09h
    lea dx, msg1
    int 21h
    
    ; Main loop
main_loop:
    ; Check for keyboard input
    mov ah, 01h
    int 16h
    jz no_key
    
    ; Get the key
    mov ah, 00h
    int 16h
    
    ; Check if space (32) was pressed
    cmp al, 32
    je toggle_running
    
    ; Check if ESC (27) was pressed
    cmp al, 27
    je exit_program
    
no_key:
    ; If not running, skip time update
    cmp running, 0
    je display_time
    
    ; Get system time
    mov ah, 2Ch
    int 21h 
    
    ; Compare with previous centisecond
    cmp dl, centsec
    je display_time ; no change yet
    
    ; DH = seconds, DL = centiseconds (1/100 of second)
    mov centisec, dl
    inc seconds
    cmp secomds, 60
    jb display_time
    mov seconds, 0
    inc minutes
    
update_time:
    ; Update minutes if seconds reach 60
    inc centisec
    cmp centisec, 100
    jb display_time 
    mov centisec, 0
    inc seconds 
    cmp seconds, 60
    jb display_time
    mov seconds, 0
    inc minutes

display_time:
    ; Move cursor to fixed position (after instructions)
    mov ah, 02h      ; Set cursor position
    mov bh, 0        ; Page number
    mov dh, 1        ; Row 1
    mov dl, 0        ; Column 0
    int 10h
    
    ; Clear previous time
    mov ah, 09h
    lea dx, clear
    int 21h
    
    ; Move cursor back
    mov ah, 02h
    mov bh, 0
    mov dh, 1        ; Row 1
    mov dl, 0        ; Column 0
    int 10h
    
    ; Display "Time: "
    mov ah, 09h
    lea dx, msg2
    int 21h
    
    ; Display minutes
    mov al, minutes
    call display_number
    mov dl, ':'
    mov ah, 02h
    int 21h
    
    ; Display seconds
    mov al, seconds
    call display_number
    mov dl, ':'
    mov ah, 02h
    int 21h
    
    ; Display centiseconds
    mov al, centisec
    call display_number
    
    ; Small delay
    mov cx, 1000
delay_loop:
    loop delay_loop
    
    jmp main_loop

toggle_running:
    xor running, 1 ; toggle between 0 and 1
    jmp main_loop

exit_program:
    mov ah, 4Ch
    int 21h

main endp

; Procedure to display a number (00-99)
display_number proc
    aam         ; Convert to BCD
    push ax     ; Save AX
    
    ; Display tens digit
    mov dl, ah
    add dl, '0'
    mov ah, 02h
    int 21h
    
    ; Display ones digit
    pop ax
    mov dl, al
    add dl, '0'
    mov ah, 02h
    int 21h
    
    ret
display_number endp

end main