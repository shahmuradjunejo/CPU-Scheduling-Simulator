; ============================================================
; CPU Scheduling Simulator - COAL Lab Semester Project (CEL324)
; Module 5 of 5 : output.asm - tables, Gantt chart, comparison
; ============================================================
INCLUDE Irvine32.inc
.686
INCLUDE project.inc
INCLUDE data.inc

PUBLIC PrintLine, PrintCenti, ShowTable, ShowGantt, ShowStats, ShowCompare

.data
msgTblHead  BYTE 0Dh,0Ah,"PID",9,"Arrival",9,"Burst",9,"Priority",0Dh,0Ah,0
msgNone     BYTE "No processes yet. Use option 1 or 2 first.",0Dh,0Ah,0
msgAlgo     BYTE 0Dh,0Ah,"===== ",0
msgEq       BYTE " =====",0Dh,0Ah,0
msgStrip    BYTE "Gantt chart : ",0
msgRuler    BYTE "Time (t)   : ",0
msgStatHead BYTE 0Dh,0Ah,"PID",9,"Arrival",9,"Burst",9,"Finish",9,"Wait",9,"TAT",0Dh,0Ah,0
msgAvgW     BYTE "Average waiting time    : ",0
msgAvgT     BYTE "Average turnaround time : ",0
msgCmpHead  BYTE 0Dh,0Ah,"Algorithm",9,9,"AvgWait",9,"AvgTAT",0Dh,0Ah,0
msgNeedRun  BYTE "Use option 8 (Compare) to run all algorithms first.",0Dh,0Ah,0

.code

; PrintLine : prints 50 '-' ; uses ENTER / LEAVE for its own stack frame
PrintLine PROC
    enter 4, 0                  ; local counter at [ebp-4]
    mov  DWORD PTR [ebp-4], 50
plLoop:
    cmp  DWORD PTR [ebp-4], 0
    jle  plDone
    mov  al, '-'
    call WriteChar
    dec  DWORD PTR [ebp-4]
    jmp  plLoop
plDone:
    call Crlf
    leave
    ret
PrintLine ENDP

; PrintCenti(centiB) : prints 1234 as 12.34
PrintCenti PROC USES eax ebx edx, centiB:DWORD
    mov  eax, centiB
    xor  edx, edx
    mov  ebx, 100
    div  ebx                    ; EAX = whole part, EDX = hundredths
    call WriteDec
    push edx
    mov  al, '.'
    call WriteChar
    pop  eax
    cmp  eax, 10
    jge  pcTwo
    push eax
    mov  al, '0'
    call WriteChar
    pop  eax
pcTwo:
    call WriteDec
    ret
PrintCenti ENDP

; ShowTable : the processes entered
ShowTable PROC USES eax ecx esi
    cmp  procCount, 0
    jne  stHave
    PrintStr msgNone
    jmp  stExit
stHave:
    PrintStr msgTblHead
    call PrintLine
    mov  esi, OFFSET procList
    mov  ecx, procCount
stLoop:
    mov  eax, (PCB PTR [esi]).pid
    call WriteDec
    PutTab
    mov  eax, (PCB PTR [esi]).arrival
    call WriteDec
    PutTab
    mov  eax, (PCB PTR [esi]).burst
    call WriteDec
    PutTab
    mov  eax, (PCB PTR [esi]).prio
    call WriteDec
    call Crlf
    add  esi, PCBSIZE
    loop stLoop
stExit:
    ret
ShowTable ENDP

; ShowGantt : one character per time unit (digit = PID, '.' = idle)
ShowGantt PROC USES eax ebx edx
    LOCAL tIdx:DWORD
    PrintStr msgAlgo
    mov  eax, lastAlgo
    shl  eax, 4                 ; row * 16 bytes
    lea  edx, [algoNames + eax] ; LEA: address of the name
    call WriteString
    PrintStr msgEq
    PrintStr msgStrip
    mov  tIdx, 0
sgStrip:
    mov  eax, tIdx
    cmp  eax, ganttLen
    jge  sgStripEnd
    mov  eax, ganttArr[eax*4]
    cmp  eax, IDLE
    je   sgIdle
    add  al, '0'
    jmp  sgPut
sgIdle:
    mov  al, '.'
sgPut:
    call WriteChar
    mov  eax, 100
    call Delay                  ; small animation: 100 ms per time unit
    inc  tIdx
    jmp  sgStrip
sgStripEnd:
    call Crlf
    PrintStr msgRuler
    mov  tIdx, 0
sgRuler:
    mov  eax, tIdx
    cmp  eax, ganttLen
    jge  sgDone
    xor  edx, edx
    mov  ebx, 10
    div  ebx
    mov  al, dl                 ; t mod 10
    add  al, '0'
    call WriteChar
    inc  tIdx
    jmp  sgRuler
sgDone:
    call Crlf
    ret
ShowGantt ENDP

; ShowStats : per-process results and the two averages
ShowStats PROC USES eax ecx esi
    PrintStr msgStatHead
    call PrintLine
    mov  esi, OFFSET workList
    mov  ecx, procCount
ssLoop:
    mov  eax, (PCB PTR [esi]).pid
    call WriteDec
    PutTab
    mov  eax, (PCB PTR [esi]).arrival
    call WriteDec
    PutTab
    mov  eax, (PCB PTR [esi]).burst
    call WriteDec
    PutTab
    mov  eax, (PCB PTR [esi]).finishT
    call WriteDec
    PutTab
    mov  eax, (PCB PTR [esi]).waitT
    call WriteDec
    PutTab
    mov  eax, (PCB PTR [esi]).tatT
    call WriteDec
    call Crlf
    add  esi, PCBSIZE
    loop ssLoop
    call Crlf
    mov  esi, lastAlgo
    shl  esi, 3
    add  esi, OFFSET resultMat
    PrintStr msgAvgW
    INVOKE PrintCenti, DWORD PTR [esi]
    call Crlf
    PrintStr msgAvgT
    INVOKE PrintCenti, DWORD PTR [esi + 4]
    call Crlf
    ret
ShowStats ENDP

; ShowCompare : 2-D results table; names come from the 2-D string array
ShowCompare PROC USES eax ebx ecx edx esi
    LOCAL row:DWORD
    cmp  compareDone, 0
    jne  scHave
    PrintStr msgNeedRun
    jmp  scExit
scHave:
    PrintStr msgCmpHead
    call PrintLine
    mov  row, 0
scLoop:
    cmp  row, NUM_ALGOS
    jge  scExit
    mov  eax, row
    shl  eax, 4
    lea  edx, [algoNames + eax]
    call WriteString
    PutTab
    cmp  row, 1                 ; short names need a second TAB
    jg   scNoPad
    PutTab
scNoPad:
    mov  esi, row
    shl  esi, 3
    add  esi, OFFSET resultMat  ; esi = row start
    mov  ecx, 0
    mov  ebx, [esi + ecx*4]     ; [base + index*scale]
    INVOKE PrintCenti, ebx
    PutTab
    mov  ecx, 1
    mov  ebx, [esi + ecx*4]
    INVOKE PrintCenti, ebx
    call Crlf
    inc  row
    jmp  scLoop
scExit:
    ret
ShowCompare ENDP

END
