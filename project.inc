; ============================================================
; project.inc - OUR OWN INCLUDE FILE: constants, STRUCT, UNION,
; macros, conditional assembly and PROTOs (used by every module)
; ============================================================
MAXP          EQU 6              ; max processes
MAXT          EQU 64             ; max Gantt length
IDLE          EQU 0FFFFFFFFh     ; "CPU idle" marker
FILEBUF_SIZE  EQU 256
NUM_ALGOS     EQU 4

ALGO_FCFS     EQU 0
ALGO_SJF      EQU 1
ALGO_PRIO     EQU 2
ALGO_RR       EQU 3

; byte offsets inside PCB used as the "key" (pid=0, arrival=4, burst=8, prio=12)
KEY_ARRIVAL   EQU 4
KEY_BURST     EQU 8
KEY_PRIO      EQU 12

DEBUG_MODE    EQU 0              ; 1 = show a debug line (conditional assembly)

MY_GENERIC_READ   EQU 80000000h
MY_GENERIC_WRITE  EQU 40000000h
MY_CREATE_ALWAYS  EQU 2
MY_OPEN_EXISTING  EQU 3
MY_ATTR_NORMAL    EQU 80h
BAD_HANDLE        EQU -1

; ---------- structure: Process Control Block (8 DWORDs) ----------
PCB STRUCT
    pid     DWORD ?
    arrival DWORD ?
    burst   DWORD ?
    prio    DWORD ?      ; 1 = highest priority
    remain  DWORD ?      ; remaining time (Round Robin)
    finishT DWORD ?
    waitT   DWORD ?      ; waiting    = turnaround - burst
    tatT    DWORD ?      ; turnaround = finish - arrival
PCB ENDS
PCBSIZE EQU SIZEOF PCB

; ---------- union: LCG seed as DWORD or as its low WORD ----------
SEEDU UNION
    seedFull DWORD ?
    seedLo   WORD  ?
SEEDU ENDS

; ---------- macros ----------
PrintStr MACRO txt
    push edx
    mov  edx, OFFSET txt
    call WriteString
    pop  edx
ENDM

PutTab MACRO
    push eax
    mov  al, 9
    call WriteChar
    pop  eax
ENDM

DbgMsg MACRO txt
    IF DEBUG_MODE
        PrintStr txt
        call Crlf
    ELSE
        ; debug output disabled
    ENDIF
ENDM

; ---------- PROTOs : input.asm ----------
ReadNumber      PROTO, loB:DWORD, hiB:DWORD
GetPcb          PROTO, baseP:DWORD, indexB:DWORD
StoreProc       PROTO, idxB:DWORD, arrB:DWORD, burB:DWORD, priB:DWORD
EnterProcesses  PROTO
RandomProcesses PROTO
SeedLCG         PROTO
LcgNext         PROTO, limitV:DWORD
GotoXY2         PROTO, xB:DWORD, yB:DWORD
SaveProcesses   PROTO
LoadProcesses   PROTO

; ---------- PROTOs : sched.asm ----------
CopyToWork      PROTO
SortWork        PROTO
ResetRun        PROTO
AdmitArrivals   PROTO, nowB:DWORD
RunNonPre       PROTO, keyOfs:DWORD, algoB:DWORD
RunRR           PROTO, quantumB:DWORD, algoB:DWORD
Finalize        PROTO, algoB:DWORD
CalcAvg         PROTO, sumB:DWORD, nB:DWORD
RunAlgorithm    PROTO, algoB:DWORD
RunAll          PROTO

; ---------- PROTOs : output.asm ----------
PrintLine       PROTO
PrintCenti      PROTO, centiB:DWORD
ShowTable       PROTO
ShowGantt       PROTO
ShowStats       PROTO
ShowCompare     PROTO
