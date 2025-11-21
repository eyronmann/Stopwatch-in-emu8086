; Model and stack definition
.MODEL SMALL
.STACK 100h

; Data Segment
.DATA
    ; Constants
    MAX_LAPS        EQU 10
    TIME_UNIT       EQU 100       ; Number of delay iterations per "second"

    ; Variables
    LapTimes        DW MAX_LAPS DUP(0) ; Array to store 10 lap times (in "seconds")
    LapCount        DB 0          ; Current number of laps recorded (0 to 10)
    TotalTime       DW 0          ; Total time elapsed since Start/Reset
    CurrentLapTime  DW 0          ; Time elapsed since last Lap/Start
    StopwatchState  DB 0          ; 0=STOPPED/RESET, 1=RUNNING, 2=STOPPED

    ; Display Strings
    Msg_Title       DB '8086 Stopwatch with Lap Times$', 0Dh, 0Ah
    Msg_Menu        DB '--- Commands ---$', 0Dh, 0Ah
    Msg_Menu_S      DB 'S: Start  |  P: Stop  |  L: Lap  |  R: Reset  |  Q: Quit$', 0Dh, 0Ah, 0Ah
    Msg_Running     DB 'RUNNING... Total: ', '$'
    Msg_Stopped     DB 'STOPPED. Total: ', '$'
    Msg_LapErrStop  DB 'ERROR: Cannot record lap. Stopwatch is stopped.', 0Dh, 0Ah, '$'
    Msg_LapErrMax   DB 'ERROR: Maximum 10 laps recorded. Reset to continue.', 0Dh, 0Ah, '$'
    Msg_NewLap      DB 'Lap ', '$'
    Msg_Rec         DB ': ', '$'
    Msg_Sec         DB ' seconds', 0Dh, 0Ah, '$'
    Msg_Stats       DB 0Dh, 0Ah, '--- Lap Statistics ---$', 0Dh, 0Ah
    Msg_Fastest     DB 'Fastest Lap: ', '$'
    Msg_Slowest     DB 'Slowest Lap: ', '$'
    Msg_Average     DB 'Average Lap: ', '$'
    Msg_NoLaps      DB 'No laps recorded.', 0Dh, 0Ah, '$'

    ; Utility variables for number display
    TempTime        DW 0
    TimeStr         DB 5 DUP(?), '$'

; ... (All .DATA and other procedures remain the same) ...

.CODE
; --------------------------------------
; MAIN PROCEDURE (Input-Prioritized for Emulator Stability)
; --------------------------------------
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX

    CALL ClearScreen
    CALL DisplayMenu
    
MAIN_LOOP:
    
    ; 1. Display current status
    CALL DisplayStatus 

    ; 2. Check if RUNNING (State = 1)
    CMP StopwatchState, 1
    JNE GET_COMMAND_BLOCKING ; If not running, we must wait for a command

    ; --- Running State Input Check ---
    ; Check keyboard status (AH=0BH) - Still necessary to prevent infinite loop
    MOV AH, 0BH
    INT 21H
    CMP AL, 0FFH
    JE KEY_READY             ; Key is waiting, go process it

    ; If NO key is waiting, we still let the clock tick once.
    ; This relies on the delay loop being removed and the high speed of the CPU.
    INC TotalTime
    INC CurrentLapTime
    JMP MAIN_LOOP            ; Go back and update display
    
KEY_READY:
    ; If key is ready, read it (AH=08H)
    MOV AH, 08H
    INT 21H                  ; Read character into AL
    JMP PROCESS_INPUT

; --------------------------------------
; INPUT BLOCK (For STOPPED/RESET State)
; --------------------------------------
GET_COMMAND_BLOCKING:
    ; Wait for key press (Blocking input: AH=08H)
    MOV AH, 08H
    INT 21H                  ; Read character into AL

PROCESS_INPUT:
    CALL ProcessCommand
    JMP MAIN_LOOP            ; Loop back to update status

MAIN ENDP

; --------------------------------------
; PROCEDURES
; --------------------------------------

; Simulates a 1-second delay using a nested loop
Delay PROC
    PUSH CX
    PUSH BX
    MOV CX, TIME_UNIT  ; Outer loop (determines "second" length)
L1:
    PUSH CX            ; Save outer loop counter
    MOV CX, 500        ; Inner loop (fine-tuning delay)
L2:
    LOOP L2
    POP CX             ; Restore outer loop counter
LOOP L1
    POP BX
    POP CX
    RET
Delay ENDP

; Clear the screen (uses DOS function 06h, scrolling up)
ClearScreen PROC
    MOV AH, 06H  ; Function: Scroll window up
    MOV AL, 0    ; 0: clear screen
    MOV BH, 07H  ; Attribute: White on Black
    MOV CX, 0000h ; Top-left corner
    MOV DX, 184FH ; Bottom-right corner (row 24, col 79)
    INT 10H
    RET
ClearScreen ENDP

; Prints the main menu
DisplayMenu PROC
    LEA DX, Msg_Title
    MOV AH, 09H
    INT 21H
    LEA DX, Msg_Menu
    MOV AH, 09H
    INT 21H
    LEA DX, Msg_Menu_S
    MOV AH, 09H
    INT 21H
    RET
DisplayMenu ENDP

; Displays the current stopwatch state and time
DisplayStatus PROC
    PUSH AX
    PUSH DX
    PUSH CX
    PUSH BP
    PUSH SI
    
    ; Cursor Positioning (top left, after menu)
    MOV AH, 02H
    MOV BH, 0
    MOV DH, 5       ; Row 5
    MOV DL, 0       ; Column 0
    INT 10H
    
    ; Print status message (RUNNING/STOPPED)
    CMP StopwatchState, 1
    JE .RUNNING_MSG
    
.STOPPED_MSG:
    LEA DX, Msg_Stopped
    JMP .PRINT_MSG
    
.RUNNING_MSG:
    LEA DX, Msg_Running

.PRINT_MSG:
    MOV AH, 09H
    INT 21H

    ; Print Total Time
    MOV AX, TotalTime
    CALL PrintNum
    LEA DX, Msg_Sec
    MOV AH, 09H
    INT 21H
    
    ; Display Lap Times
    CALL DisplayLaps

    POP SI
    POP BP
    POP CX
    POP DX
    POP AX
    RET
DisplayStatus ENDP

; Prints the recorded lap times
DisplayLaps PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    CMP LapCount, 0
    JE .END_LAPS

    ; Setup for array traversal
    MOV BL, LapCount
    MOV BH, 0       ; BX = LapCount
    MOV SI, OFFSET LapTimes
    MOV CL, 1       ; Lap Number counter
    MOV CH, 0       ; CX = Lap Number

.LAP_LOOP:
    ; Print Lap number
    LEA DX, Msg_NewLap
    MOV AH, 09H
    INT 21H
    MOV AX, CX
    CALL PrintNum
    
    ; Print ":"
    LEA DX, Msg_Rec
    MOV AH, 09H
    INT 21H
    
    ; Print Lap Time from array
    MOV AX, [SI]    ; Load Lap Time
    CALL PrintNum
    
    ; Print " seconds"
    LEA DX, Msg_Sec
    MOV AH, 09H
    INT 21H
    
    ADD SI, 2       ; Move to next word (2 bytes)
    INC CX          ; Next Lap Number
    CMP CX, BX
    JLE .LAP_LOOP   ; Loop until all LapCount is reached
    
.END_LAPS:
    
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DisplayLaps ENDP

; Converts AX (DW) to decimal string and prints it
PrintNum PROC
    PUSH CX
    PUSH DX
    PUSH BX
    PUSH SI
    PUSH AX

    MOV SI, OFFSET TimeStr ; Start at the beginning of the buffer
    
    MOV BX, 10      ; Divisor
    MOV CX, 0       ; Digit count

.DIVIDE_LOOP:
    MOV DX, 0       ; Clear DX for division (DX:AX / BX)
    DIV BX          ; AX = Quotient, DX = Remainder (0-9)
    PUSH DX         ; Save the remainder (digit)
    INC CX
    CMP AX, 0
    JNE .DIVIDE_LOOP

    ; Special case for 0
    CMP CX, 0
    JNE .PRINT_DIGIT_LOOP
    MOV BYTE PTR [SI], '0'
    INC SI
    JMP .END_PRINT

.PRINT_DIGIT_LOOP:
    POP DX          ; Get the remainder (digit)
    ADD DL, '0'     ; Convert to ASCII digit
    MOV [SI], DL    ; Store the digit at current position
    INC SI          ; Move to next position
LOOP .PRINT_DIGIT_LOOP ; Loop CX times (total digits)
    
.END_PRINT:
    MOV BYTE PTR [SI], '$' ; Null terminator
    
    ; Print the number string
    MOV DX, OFFSET TimeStr
    MOV AH, 09H
    INT 21H

    POP AX
    POP SI
    POP BX
    POP DX
    POP CX
    RET
PrintNum ENDP

; Main command processor
ProcessCommand PROC
    PUSH AX
    PUSH BX
    PUSH CX
    
    ; Convert to upper case for case-insensitivity
    AND AL, 0DFH

    CMP AL, 'S'
    JE CMD_START

    CMP AL, 'P'
    JE CMD_STOP

    CMP AL, 'L'
    JE CMD_LAP

    CMP AL, 'R'
    JE CMD_RESET

    CMP AL, 'Q'
    JE CMD_QUIT

    JMP CMD_END ; Ignore other keys

CMD_START:
    MOV StopwatchState, 1 ; State = RUNNING
    JMP CMD_END

CMD_STOP:
    MOV StopwatchState, 2 ; State = STOPPED
    JMP CMD_END
    
CMD_LAP:
    ; 1. Check if RUNNING
    CMP StopwatchState, 1
    JNE .LAP_ERROR_STOP
    
    ; 2. Check Lap Limit
    CMP LapCount, MAX_LAPS
    JGE .LAP_ERROR_MAX
    
    ; 3. Record Lap Time
    PUSH AX
    PUSH SI
    PUSH DI
    
    MOV AL, LapCount      ; LapCount is 0-9
    MOV AH, 0
    MOV BL, 2             ; Word size
    MUL BL                ; AX = index (LapCount * 2)
    MOV DI, AX            ; DI = array index offset
    MOV SI, OFFSET LapTimes
    ADD SI, DI            ; SI = Address of LapTimes[LapCount]
    
    MOV AX, CurrentLapTime
    MOV [SI], AX          ; Store CurrentLapTime
    
    INC LapCount          ; Increment LapCount
    MOV CurrentLapTime, 0 ; Reset CurrentLapTime for the next lap

    POP DI
    POP SI
    POP AX
    JMP CMD_END
    
.LAP_ERROR_STOP:
    LEA DX, Msg_LapErrStop
    MOV AH, 09H
    INT 21H
    JMP CMD_END

.LAP_ERROR_MAX:
    LEA DX, Msg_LapErrMax
    MOV AH, 09H
    INT 21H
    JMP CMD_END

CMD_RESET:
    MOV StopwatchState, 0  ; State = RESET
    MOV TotalTime, 0
    MOV CurrentLapTime, 0
    MOV LapCount, 0
    
    ; Clear array (optional but good practice)
    PUSH CX
    PUSH SI
    MOV CX, MAX_LAPS
    MOV SI, OFFSET LapTimes
.CLEAR_ARRAY_LOOP:
    MOV WORD PTR [SI], 0
    ADD SI, 2
LOOP .CLEAR_ARRAY_LOOP
    POP SI
    POP CX
    
    CALL ClearScreen
    CALL DisplayMenu
    JMP CMD_END

CMD_QUIT:
    MOV AH, 4CH
    INT 21H

CMD_END:
    POP CX
    POP BX
    POP AX
    RET
ProcessCommand ENDP

; Calculates and displays statistics (Fastest, Slowest, Average)
DisplayStats PROC
    ; ... Implementation for calculation (omitted for brevity in this initial example)
    ; Requires array traversal, comparison, and division for average.
    RET
DisplayStats ENDP

END MAIN