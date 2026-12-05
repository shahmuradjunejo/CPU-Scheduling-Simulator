; ============================================================
; CPU Scheduling Simulator - COAL Lab Semester Project (CEL324)
; Bahria University Islamabad - BSCS (S) - Fall 2026
; Module 1 of 5 : main.asm - entry point, menu, handlers
; ============================================================
INCLUDE Irvine32.inc
.686
INCLUDE project.inc
INCLUDE data.inc

PUBLIC main

DoRandom    PROTO
DoFCFS      PROTO
DoSJF       PROTO
DoPrio      PROTO
DoRR        PROTO
DoCompare   PROTO
HaveProcs   PROTO
RunAndShow  PROTO, algoB:DWORD

.data
msgMenu     BYTE "  ===== CPU SCHEDULING SIMULATOR =====",0Dh,0Ah,0Dh,0Ah
            BYTE "  1. Enter processes",0Dh,0Ah
            BYTE "  2. Random processes",0Dh,0Ah
            BYTE "  3. Show process table",0Dh,0Ah
            BYTE "  4. FCFS",0Dh,0Ah
            BYTE "  5. SJF (non-preemptive)",0Dh,0Ah
            BYTE "  6. Priority (non-preemptive)",0Dh,0Ah
            BYTE "  7. Round Robin",0Dh,0Ah
            BYTE "  8. Compare all algorithms",0Dh,0Ah
            BYTE "  9. Save processes to file",0Dh,0Ah
            BYTE "  10. Load processes from file",0Dh,0Ah
            BYTE "  0. Exit",0Dh,0Ah,0Dh,0Ah
            BYTE "  Your choice (0-10): ",0
msgNoProc   BYTE "No processes yet. Use option 1, 2 or 10 first.",0Dh,0Ah,0
msgQuantum  BYTE "Time quantum (1-8): ",0

; jump table of menu handlers, choice 1..10
handlerTable DWORD OFFSET EnterProcesses, OFFSET DoRandom, OFFSET ShowTable
             DWORD OFFSET DoFCFS, OFFSET DoSJF, OFFSET DoPrio
             DWORD OFFSET DoRR, OFFSET DoCompare
             DWORD OFFSET SaveProcesses, OFFSET LoadProcesses

.code
main PROC
    finit                       ; reset the FPU
    call SeedLCG
mnLoop:
    call Clrscr
    INVOKE GotoXY2, 0, 1        ; Win32 SetConsoleCursorPosition
    PrintStr msgMenu
    INVOKE ReadNumber, 0, 10
    cmp  eax, 0
    je   mnQuit
    dec  eax
    call handlerTable[eax*4]    ; [base + index*scale] indirect call
    call Crlf
    call WaitMsg                ; "Press any key to continue..."
    jmp  mnLoop
mnQuit:
    exit
main ENDP

; EAX = 1 if at least one process exists (SETcc)
HaveProcs PROC
    cmp  procCount, 0
    setg al
    movzx eax, al
    ret
HaveProcs ENDP

DoRandom PROC
    call RandomProcesses
    call ShowTable
    ret
DoRandom ENDP

; run one algorithm, then show chart + statistics
RunAndShow PROC USES eax, algoB:DWORD
    call HaveProcs
    test eax, eax
    jz   rsNone
    INVOKE RunAlgorithm, algoB
    call ShowGantt
    call ShowStats
    jmp  rsExit
rsNone:
    PrintStr msgNoProc
rsExit:
    ret
RunAndShow ENDP

DoFCFS PROC
    INVOKE RunAndShow, ALGO_FCFS
    ret
DoFCFS ENDP

DoSJF PROC
    INVOKE RunAndShow, ALGO_SJF
    ret
DoSJF ENDP

DoPrio PROC
    INVOKE RunAndShow, ALGO_PRIO
    ret
DoPrio ENDP

DoRR PROC USES eax
    call HaveProcs
    test eax, eax
    jz   drNone
    PrintStr msgQuantum
    INVOKE ReadNumber, 1, 8
    mov  quantumV, eax
    INVOKE RunAndShow, ALGO_RR
    jmp  drExit
drNone:
    PrintStr msgNoProc
drExit:
    ret
DoRR ENDP

DoCompare PROC USES eax
    call HaveProcs
    test eax, eax
    jz   dcNone
    call RunAll
    call ShowCompare
    jmp  dcExit
dcNone:
    PrintStr msgNoProc
dcExit:
    ret
DoCompare ENDP

END main
