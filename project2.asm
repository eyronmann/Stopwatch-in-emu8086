.model small
.stack 100h

; --- CONSTANTS ---
MAX_LAPS    equ 5
DELAY_COUNT equ 50000 

.data
    ; Stopwatch time and state
    seconds     dw 0         
    running     db 0         

    ; Lap Storage and tracking
    lap_times   dw MAX_LAPS dup(0) 
    lap_count   db 0             
    prev_lap_sec dw 0            

    ; Analytics (16-bit storage)
    fastest_lap dw 0FFFFh        
    slowest_lap dw 0             
    total_time  dw 0             

    ; Messages and Display
    msg_instruct db 'Stopwatch - Space: Start/Stop, L: Lap, R: Reset, ESC: Exit', 13,10,'$'
    msg_time     db 'Time: ', '$'
    
    ; Lap Display Formatting
    lap_prefix  db 'LAP #', '$'
    lap_time_txt db ' Lap: ', '$'
    sec_suffix   db ' sec', 13,10,'$'
    
    ; Error Messages
    msg_lap_full db 'Error: Max 5 laps recorded.', 13,10,'$'
    msg_lap_stop db 'Error: Cannot record lap while stopped.', 13,10,'$'
    
    ; Statistics Messages
    msg_stats_head db 13,10,'--- Lap Statistics (5 Laps Max) ---', 13,10,'$'
    msg_fastest  db 'Fastest Lap: ', '$'
    msg_slowest  db 'Slowest Lap: ', '$'
    msg_average  db 'Average Lap: ', '$'
    
    ; Clearing string 
    clear_line   db '                                                                ', '$'

.code
main proc
    mov ax, @data
    mov ds, ax

    ; Display instructions
    mov ah, 09h
    lea dx, msg_instruct
    int 21h

main_loop:
    
    ; --------------------------------------
    ; 1. CHECK FOR KEY
    ; --------------------------------------
    mov ah, 01h     
    int 16h
    jz delay_and_update

    mov ah, 00h     
    int 16h

    cmp al, 32           ; SPACE
    je toggle_run

    cmp al, 'L'
    je record_lap
    cmp al, 'l'
    je record_lap

    cmp al, 'R'
    je reset_all
    cmp al, 'r'
    je reset_all

    cmp al, 27           ; ESC
    je exit_program

delay_and_update:
    ; --------------------------------------
    ; 2. LOOP-BASED DELAY AND TIME UPDATE
    ; --------------------------------------
    cmp running, 0
    je display_time ; Skip update if stopped

    ; Delay loop 
    mov cx, DELAY_COUNT 
delay_loop:
    loop delay_loop

    ; Time update (increment by 1 second)
    inc seconds
    
    jmp display_time

toggle_run:
    xor running, 1
    jmp display_time

record_lap:
    ; 1. ERROR CHECK: Not running
    cmp running, 0
    je lap_error_stopped

    ; 2. ERROR CHECK: Lap capacity
    mov al, lap_count
    cmp al, MAX_LAPS
    jae lap_error_full

    ; --- CALCULATE LAP TIME ---
    mov ax, seconds         
    sub ax, prev_lap_sec    
    mov bx, ax              

    ; 3. STORE LAP TIME
    mov al, lap_count       
    mov ah, 0
    shl ax, 1               
    mov si, ax              
    
    mov lap_times[si], bx   

    ; 4. UPDATE ANALYTICS
    call update_analytics

    ; 5. UPDATE TRACKERS
    mov ax, seconds             
    mov prev_lap_sec, ax        
    inc lap_count               

    jmp display_time

lap_error_stopped:
    ; Display Error Message: Cannot record lap while stopped
    call set_cursor_status
    mov ah, 09h
    lea dx, msg_lap_stop
    int 21h
    jmp display_time

lap_error_full:
    ; Display Error Message: Max 5 laps recorded
    call set_cursor_status
    mov ah, 09h
    lea dx, msg_lap_full
    int 21h
    jmp display_time

; --------------------------------------
; 3. DISPLAY ROUTINE
; --------------------------------------
display_time:
    ; Move cursor to Row 2, Col 0 for time
    mov ah, 02h
    xor bh, bh
    mov dh, 2
    xor dl, dl
    int 10h
    
    ; Clear line
    mov ah, 09h
    lea dx, clear_line
    int 21h
    
    ; Move cursor back to Row 2, Col 0
    mov ah, 02h
    xor bh, bh
    mov dh, 2
    xor dl, dl
    int 10h

    ; Print "Time: "
    mov ah, 09h
    lea dx, msg_time
    int 21h

    ; Convert total seconds (DW) to HH:MM:SS and display
    mov ax, seconds
    call display_hms

    ; Display Laps and Statistics
    call display_laps
    call display_stats

    ; Reset status message cursor
    call set_cursor_status
    mov ah, 09h
    lea dx, clear_line
    int 21h
    
    jmp main_loop

; --------------------------------------
; 4. LAP STATISTICS & RESET
; --------------------------------------

update_analytics proc
    ; Input: BX = Current Lap Time
    push ax
    push cx
    
    ; 1. SLOWEST (MAX) CHECK
    cmp bx, slowest_lap
    ja update_slowest 
    jmp check_fastest
update_slowest:
    mov slowest_lap, bx

check_fastest:
    ; 2. FASTEST (MIN) CHECK
    cmp bx, fastest_lap
    jbe update_fastest 
    jmp update_total

update_fastest:
    mov fastest_lap, bx

update_total:
    ; 3. TOTAL TIME
    mov ax, total_time
    add ax, bx              
    mov total_time, ax

    pop cx
    pop ax
    ret
update_analytics endp

reset_all:
    ; Clear all variables
    mov seconds, 0
    mov running, 0
    mov lap_count, 0
    mov prev_lap_sec, 0
    
    ; Clear Analytics
    mov fastest_lap, 0FFFFh 
    mov slowest_lap, 0
    mov total_time, 0

    ; Clear Lap Array to 0
    mov cx, MAX_LAPS
    mov si, offset lap_times
    mov di, si
reset_lap_array_loop:
    mov word ptr [di], 0
    add di, 2
    loop reset_lap_array_loop

    jmp display_time

exit_program:
    mov ah, 4Ch
    int 21h

; --------------------------------------
; 5. DISPLAY HELPERS 
; --------------------------------------

display_hms proc
    push ax
    push bx
    push cx
    push dx
    push si
    
    ; Display Hours
    mov bx, 3600            
    call div_and_display
    
    ; Display Minutes
    mov bx, 60              
    call div_and_display
    
    ; Display Seconds
    mov bx, 1               
    call div_and_display
    
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
display_hms endp

div_and_display proc
    push cx
    
    mov dx, 0               
    div bx                  
    
    ; Display Quotient (in AX)
    push ax
    call display_2_digits   
    pop ax
    
    ; Display Separator (:) unless it's the last time (Seconds, where BX=1)
    cmp bx, 1               
    je no_separator
    
    mov dl, ':'
    mov ah, 02h
    int 21h
    
no_separator:
    mov ax, dx              
    pop cx
    ret
div_and_display endp

display_2_digits proc
    pushf 
    aam                     
    push ax
    
    ; Display Tens digit
    mov dl, ah
    add dl, '0'
    mov ah, 02h
    int 21h
    
    ; Display Ones digit
    pop ax
    mov dl, al
    add dl, '0'
    mov ah, 02h
    int 21h
    popf
    ret
display_2_digits endp

display_number_16bit proc
    push bx
    push cx
    push dx
    
    mov cx, 0               
    mov bx, 10              
conversion_loop:
    mov dx, 0               
    div bx                  
    
    push dx                 
    inc cx                  
    
    cmp ax, 0
    jnz conversion_loop
    
display_loop:
    pop dx                  
    add dl, '0'             
    mov ah, 02h
    int 21h
    loop display_loop
    
    pop dx
    pop cx
    pop bx
    ret
display_number_16bit endp

set_cursor_lap_start proc
    mov ah, 02h
    xor bh, bh
    mov dh, 3
    xor dl, dl
    int 10h
    ret
set_cursor_lap_start endp

set_cursor_status proc
    mov ah, 02h
    xor bh, bh
    mov dh, 4
    xor dl, dl
    int 10h
    ret
set_cursor_status endp

display_laps proc
    push ax
    push bx
    push cx
    push si
    push dx
    
    call set_cursor_lap_start
    
    mov cx, 0               
    
lap_display_loop:
    ; 1. Check if we've displayed all recorded laps
    mov al, lap_count
    cmp cl, al
    jae end_lap_display
    
    ; 2. Set cursor position (Row 3 + CL, Col 0)
    mov ah, 02h
    xor bh, bh
    mov dh, 3
    add dh, cl
    xor dl, dl
    int 10h
    
    ; Clear line
    mov ah, 09h
    lea dx, clear_line
    int 21h
    
    ; Set cursor back
    mov ah, 02h
    xor bh, bh
    mov dh, 3
    add dh, cl
    xor dl, dl
    int 10h
    
    ; 3. Print "LAP #"
    mov ah, 09h
    lea dx, lap_prefix
    int 21h
    
    ; 4. Print Lap Number (CL + 1)
    push cx
    mov al, cl
    inc al
    mov ah, 0
    call display_number_16bit 
    pop cx
    
    ; 5. Print " Lap: "
    mov ah, 09h
    lea dx, lap_time_txt
    int 21h

    ; 6. Get Lap Time from array
    mov al, cl
    mov ah, 0
    shl ax, 1               
    mov si, ax              
    mov ax, lap_times[si]   
    
    ; 7. Print Lap Time (in seconds)
    call display_number_16bit
    
    mov ah, 09h
    lea dx, sec_suffix
    int 21h

    inc cx                  
    jmp lap_display_loop

end_lap_display:
    pop dx
    pop si
    pop cx
    pop bx
    pop ax
    ret
display_laps endp

display_stats proc
    push ax
    push bx
    push cx
    push dx
    push si
    
    ; FIX: Check if lap_count is zero before starting stats display to prevent DIVIDE-BY-ZERO error (INT 0).
    cmp lap_count, 0
    je skip_stats_display 
    
    ; Start stats display after lap list (MAX_LAPS rows later)
    mov ah, 02h
    xor bh, bh
    mov dh, 3 + MAX_LAPS
    xor dl, dl
    int 10h
    
    ; Clear line
    mov ah, 09h
    lea dx, clear_line
    int 21h
    
    ; Display Header
    mov ah, 09h
    lea dx, msg_stats_head
    int 21h

    ; ---------------------------
    ; 1. FASTEST
    ; ---------------------------
    mov ah, 02h
    xor bh, bh
    mov dh, 3 + MAX_LAPS + 2 
    xor dl, dl
    int 10h
    
    mov ah, 09h
    lea dx, msg_fastest
    int 21h
    
    mov ax, fastest_lap
    cmp ax, 0FFFFh           
    jnz display_fastest_val
    mov ax, 0
display_fastest_val:
    call display_number_16bit
    
    mov ah, 09h
    lea dx, sec_suffix
    int 21h

    ; ---------------------------
    ; 2. SLOWEST
    ; ---------------------------
    mov ah, 02h
    xor bh, bh
    mov dh, 3 + MAX_LAPS + 3 
    xor dl, dl
    int 10h
    
    mov ah, 09h
    lea dx, msg_slowest
    int 21h
    
    mov ax, slowest_lap
    call display_number_16bit
    
    mov ah, 09h
    lea dx, sec_suffix
    int 21h

    ; ---------------------------
    ; 3. AVERAGE
    ; ---------------------------
    mov ah, 02h
    xor bh, bh
    mov dh, 3 + MAX_LAPS + 4 
    xor dl, dl
    int 10h
    
    mov ah, 09h
    lea dx, msg_average
    int 21h
    
    ; Calculate Average: total_time / lap_count (Integer Arithmetic)
    mov ax, total_time       
    mov bl, lap_count        
    mov bh, 0                
    mov dx, 0                
    div bx                   
    
    call display_number_16bit
    
    mov ah, 09h
    lea dx, sec_suffix
    int 21h

skip_stats_display: ; Jump target if lap_count was 0
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
display_stats endp
       

end main.model small
.stack 100h

; --- CONSTANTS ---
MAX_LAPS    equ 5
DELAY_COUNT equ 50000 

.data
    ; Stopwatch time and state
    seconds     dw 0         
    running     db 0         

    ; Lap Storage and tracking
    lap_times   dw MAX_LAPS dup(0) 
    lap_count   db 0             
    prev_lap_sec dw 0            

    ; Analytics (16-bit storage)
    fastest_lap dw 0FFFFh        
    slowest_lap dw 0             
    total_time  dw 0             

    ; Messages and Display
    msg_instruct db 'Stopwatch - Space: Start/Stop, L: Lap, R: Reset, ESC: Exit', 13,10,'$'
    msg_time     db 'Time: ', '$'
    
    ; Lap Display Formatting
    lap_prefix  db 'LAP #', '$'
    lap_time_txt db ' Lap: ', '$'
    sec_suffix   db ' sec', 13,10,'$'
    
    ; Error Messages
    msg_lap_full db 'Error: Max 5 laps recorded.', 13,10,'$'
    msg_lap_stop db 'Error: Cannot record lap while stopped.', 13,10,'$'
    
    ; Statistics Messages
    msg_stats_head db 13,10,'--- Lap Statistics (5 Laps Max) ---', 13,10,'$'
    msg_fastest  db 'Fastest Lap: ', '$'
    msg_slowest  db 'Slowest Lap: ', '$'
    msg_average  db 'Average Lap: ', '$'
    
    ; Clearing string 
    clear_line   db '                                                                ', '$'

.code
main proc
    mov ax, @data
    mov ds, ax

    ; Display instructions
    mov ah, 09h
    lea dx, msg_instruct
    int 21h

main_loop:
    
    ; --------------------------------------
    ; 1. CHECK FOR KEY
    ; --------------------------------------
    mov ah, 01h     
    int 16h
    jz delay_and_update

    mov ah, 00h     
    int 16h

    cmp al, 32           ; SPACE
    je toggle_run

    cmp al, 'L'
    je record_lap
    cmp al, 'l'
    je record_lap

    cmp al, 'R'
    je reset_all
    cmp al, 'r'
    je reset_all

    cmp al, 27           ; ESC
    je exit_program

delay_and_update:
    ; --------------------------------------
    ; 2. LOOP-BASED DELAY AND TIME UPDATE
    ; --------------------------------------
    cmp running, 0
    je display_time ; Skip update if stopped

    ; Delay loop 
    mov cx, DELAY_COUNT 
delay_loop:
    loop delay_loop

    ; Time update (increment by 1 second)
    inc seconds
    
    jmp display_time

toggle_run:
    xor running, 1
    jmp display_time

record_lap:
    ; 1. ERROR CHECK: Not running
    cmp running, 0
    je lap_error_stopped

    ; 2. ERROR CHECK: Lap capacity
    mov al, lap_count
    cmp al, MAX_LAPS
    jae lap_error_full

    ; --- CALCULATE LAP TIME ---
    mov ax, seconds         
    sub ax, prev_lap_sec    
    mov bx, ax              

    ; 3. STORE LAP TIME
    mov al, lap_count       
    mov ah, 0
    shl ax, 1               
    mov si, ax              
    
    mov lap_times[si], bx   

    ; 4. UPDATE ANALYTICS
    call update_analytics

    ; 5. UPDATE TRACKERS
    mov ax, seconds             
    mov prev_lap_sec, ax        
    inc lap_count               

    jmp display_time

lap_error_stopped:
    ; Display Error Message: Cannot record lap while stopped
    call set_cursor_status
    mov ah, 09h
    lea dx, msg_lap_stop
    int 21h
    jmp display_time

lap_error_full:
    ; Display Error Message: Max 5 laps recorded
    call set_cursor_status
    mov ah, 09h
    lea dx, msg_lap_full
    int 21h
    jmp display_time

; --------------------------------------
; 3. DISPLAY ROUTINE
; --------------------------------------
display_time:
    ; Move cursor to Row 2, Col 0 for time
    mov ah, 02h
    xor bh, bh
    mov dh, 2
    xor dl, dl
    int 10h
    
    ; Clear line
    mov ah, 09h
    lea dx, clear_line
    int 21h
    
    ; Move cursor back to Row 2, Col 0
    mov ah, 02h
    xor bh, bh
    mov dh, 2
    xor dl, dl
    int 10h

    ; Print "Time: "
    mov ah, 09h
    lea dx, msg_time
    int 21h

    ; Convert total seconds (DW) to HH:MM:SS and display
    mov ax, seconds
    call display_hms

    ; Display Laps and Statistics
    call display_laps
    call display_stats

    ; Reset status message cursor
    call set_cursor_status
    mov ah, 09h
    lea dx, clear_line
    int 21h
    
    jmp main_loop

; --------------------------------------
; 4. LAP STATISTICS & RESET
; --------------------------------------

update_analytics proc
    ; Input: BX = Current Lap Time
    push ax
    push cx
    
    ; 1. SLOWEST (MAX) CHECK
    cmp bx, slowest_lap
    ja update_slowest 
    jmp check_fastest
update_slowest:
    mov slowest_lap, bx

check_fastest:
    ; 2. FASTEST (MIN) CHECK
    cmp bx, fastest_lap
    jbe update_fastest 
    jmp update_total

update_fastest:
    mov fastest_lap, bx

update_total:
    ; 3. TOTAL TIME
    mov ax, total_time
    add ax, bx              
    mov total_time, ax

    pop cx
    pop ax
    ret
update_analytics endp

reset_all:
    ; Clear all variables
    mov seconds, 0
    mov running, 0
    mov lap_count, 0
    mov prev_lap_sec, 0
    
    ; Clear Analytics
    mov fastest_lap, 0FFFFh 
    mov slowest_lap, 0
    mov total_time, 0

    ; Clear Lap Array to 0
    mov cx, MAX_LAPS
    mov si, offset lap_times
    mov di, si
reset_lap_array_loop:
    mov word ptr [di], 0
    add di, 2
    loop reset_lap_array_loop

    jmp display_time

exit_program:
    mov ah, 4Ch
    int 21h

; --------------------------------------
; 5. DISPLAY HELPERS 
; --------------------------------------

display_hms proc
    push ax
    push bx
    push cx
    push dx
    push si
    
    ; Display Hours
    mov bx, 3600            
    call div_and_display
    
    ; Display Minutes
    mov bx, 60              
    call div_and_display
    
    ; Display Seconds
    mov bx, 1               
    call div_and_display
    
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
display_hms endp

div_and_display proc
    push cx
    
    mov dx, 0               
    div bx                  
    
    ; Display Quotient (in AX)
    push ax
    call display_2_digits   
    pop ax
    
    ; Display Separator (:) unless it's the last time (Seconds, where BX=1)
    cmp bx, 1               
    je no_separator
    
    mov dl, ':'
    mov ah, 02h
    int 21h
    
no_separator:
    mov ax, dx              
    pop cx
    ret
div_and_display endp

display_2_digits proc
    pushf 
    aam                     
    push ax
    
    ; Display Tens digit
    mov dl, ah
    add dl, '0'
    mov ah, 02h
    int 21h
    
    ; Display Ones digit
    pop ax
    mov dl, al
    add dl, '0'
    mov ah, 02h
    int 21h
    popf
    ret
display_2_digits endp

display_number_16bit proc
    push bx
    push cx
    push dx
    
    mov cx, 0               
    mov bx, 10              
conversion_loop:
    mov dx, 0               
    div bx                  
    
    push dx                 
    inc cx                  
    
    cmp ax, 0
    jnz conversion_loop
    
display_loop:
    pop dx                  
    add dl, '0'             
    mov ah, 02h
    int 21h
    loop display_loop
    
    pop dx
    pop cx
    pop bx
    ret
display_number_16bit endp

set_cursor_lap_start proc
    mov ah, 02h
    xor bh, bh
    mov dh, 3
    xor dl, dl
    int 10h
    ret
set_cursor_lap_start endp

set_cursor_status proc
    mov ah, 02h
    xor bh, bh
    mov dh, 4
    xor dl, dl
    int 10h
    ret
set_cursor_status endp

display_laps proc
    push ax
    push bx
    push cx
    push si
    push dx
    
    call set_cursor_lap_start
    
    mov cx, 0               
    
lap_display_loop:
    ; 1. Check if we've displayed all recorded laps
    mov al, lap_count
    cmp cl, al
    jae end_lap_display
    
    ; 2. Set cursor position (Row 3 + CL, Col 0)
    mov ah, 02h
    xor bh, bh
    mov dh, 3
    add dh, cl
    xor dl, dl
    int 10h
    
    ; Clear line
    mov ah, 09h
    lea dx, clear_line
    int 21h
    
    ; Set cursor back
    mov ah, 02h
    xor bh, bh
    mov dh, 3
    add dh, cl
    xor dl, dl
    int 10h
    
    ; 3. Print "LAP #"
    mov ah, 09h
    lea dx, lap_prefix
    int 21h
    
    ; 4. Print Lap Number (CL + 1)
    push cx
    mov al, cl
    inc al
    mov ah, 0
    call display_number_16bit 
    pop cx
    
    ; 5. Print " Lap: "
    mov ah, 09h
    lea dx, lap_time_txt
    int 21h

    ; 6. Get Lap Time from array
    mov al, cl
    mov ah, 0
    shl ax, 1               
    mov si, ax              
    mov ax, lap_times[si]   
    
    ; 7. Print Lap Time (in seconds)
    call display_number_16bit
    
    mov ah, 09h
    lea dx, sec_suffix
    int 21h

    inc cx                  
    jmp lap_display_loop

end_lap_display:
    pop dx
    pop si
    pop cx
    pop bx
    pop ax
    ret
display_laps endp

display_stats proc
    push ax
    push bx
    push cx
    push dx
    push si
    
    ; FIX: Check if lap_count is zero before starting stats display to prevent DIVIDE-BY-ZERO error (INT 0).
    cmp lap_count, 0
    je skip_stats_display 
    
    ; Start stats display after lap list (MAX_LAPS rows later)
    mov ah, 02h
    xor bh, bh
    mov dh, 3 + MAX_LAPS
    xor dl, dl
    int 10h
    
    ; Clear line
    mov ah, 09h
    lea dx, clear_line
    int 21h
    
    ; Display Header
    mov ah, 09h
    lea dx, msg_stats_head
    int 21h

    ; ---------------------------
    ; 1. FASTEST
    ; ---------------------------
    mov ah, 02h
    xor bh, bh
    mov dh, 3 + MAX_LAPS + 2 
    xor dl, dl
    int 10h
    
    mov ah, 09h
    lea dx, msg_fastest
    int 21h
    
    mov ax, fastest_lap
    cmp ax, 0FFFFh           
    jnz display_fastest_val
    mov ax, 0
display_fastest_val:
    call display_number_16bit
    
    mov ah, 09h
    lea dx, sec_suffix
    int 21h

    ; ---------------------------
    ; 2. SLOWEST
    ; ---------------------------
    mov ah, 02h
    xor bh, bh
    mov dh, 3 + MAX_LAPS + 3 
    xor dl, dl
    int 10h
    
    mov ah, 09h
    lea dx, msg_slowest
    int 21h
    
    mov ax, slowest_lap
    call display_number_16bit
    
    mov ah, 09h
    lea dx, sec_suffix
    int 21h

    ; ---------------------------
    ; 3. AVERAGE
    ; ---------------------------
    mov ah, 02h
    xor bh, bh
    mov dh, 3 + MAX_LAPS + 4 
    xor dl, dl
    int 10h
    
    mov ah, 09h
    lea dx, msg_average
    int 21h
    
    ; Calculate Average: total_time / lap_count (Integer Arithmetic)
    mov ax, total_time       
    mov bl, lap_count        
    mov bh, 0                
    mov dx, 0                
    div bx                   
    
    call display_number_16bit
    
    mov ah, 09h
    lea dx, sec_suffix
    int 21h

skip_stats_display: ; Jump target if lap_count was 0
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
display_stats endp

main endp       

end main