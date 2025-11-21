.MODEL SMALL
.STACK 100H
.DATA
current_color DB 1      ; Start with color 1
.CODE
MAIN PROC
    MOV AX, 0013H
    INT 10H           

    MOV AX, 0
    INT 33H             ; Initialize mouse

    MOV AX, 1
    INT 33H             ; Show mouse pointer

DRAW_LOOP:
    MOV AH, 01H         ; Check if key pressed
    INT 16H             
    JZ NO_KEY           

    MOV AH, 00H        
    INT 16H             
    
    ; Check for 'Q'/'q'
    CMP AL, 'Q'
    JE EXIT
    CMP AL, 'q'
    JE EXIT
    
    ; Check for 'C'/'c'
    CMP AL, 'C'
    JE NEXT_COLOR
    CMP AL, 'c'
    JE NEXT_COLOR
    
    

NO_KEY:
    MOV AX, 3
    INT 33H             ; BX=buttons, CX=X, DX=Y

    CMP BX, 1
    JE DRAW_PIXEL

    CMP BX, 2
    JE ERASE_PIXEL

    JMP DRAW_LOOP

DRAW_PIXEL:
    MOV AH, 0Ch
    MOV AL, current_color
    MOV BH, 0
    INT 10H
    JMP DRAW_LOOP

ERASE_PIXEL:
    MOV AH, 0Ch
    MOV AL, 0           
    MOV BH, 0
    INT 10H
    JMP DRAW_LOOP

NEXT_COLOR:
    INC current_color
    CMP current_color, 16 
    JL COLOR_OK
    MOV current_color, 1
COLOR_OK:
    JMP DRAW_LOOP

EXIT:
    MOV AX, 0003H
    INT 10H
    MOV AH, 4CH
    INT 21H
MAIN ENDP
END MAIN