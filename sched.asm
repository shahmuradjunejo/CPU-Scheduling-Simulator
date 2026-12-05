; ============================================================
; CPU Scheduling Simulator - COAL Lab Semester Project (CEL324)
; Module 4 of 5 : sched.asm - FCFS, SJF, Priority, Round Robin
; ============================================================
INCLUDE Irvine32.inc
.686
INCLUDE project.inc
INCLUDE data.inc

PUBLIC CopyToWork, SortWork, ResetRun, AdmitArrivals, RunNonPre, RunRR
PUBLIC Finalize, CalcAvg, RunAlgorithm, RunAll

.data
msgDbgRun   BYTE "[debug] algorithm started",0

.code

; CopyToWork : procList -> workList (REP MOVSB). Algorithms change only the copy.
CopyToWork PROC USES eax ecx edx esi edi
    cld
    mov  esi, OFFSET procList
    mov  edi, OFFSET workList
    mov  eax, procCount
    mov  ecx, PCBSIZE
    mul  ecx
    mov  ecx, eax
    rep  movsb
    ret
CopyToWork ENDP

; SortWork : bubble sort of workList by arrival (swaps with XCHG)
SortWork PROC USES eax ebx ecx esi edi
    mov  ecx, procCount
    dec  ecx
    jecxz swDone
swOuter:
    push ecx
    mov  esi, OFFSET workList
swInner:
    mov  eax, (PCB PTR [esi]).arrival
    cmp  eax, (PCB PTR [esi + PCBSIZE]).arrival
    jle  swNoSwap
    mov  edi, esi
    add  edi, PCBSIZE
    xor  ebx, ebx
swSwap:
    mov  eax, [esi + ebx*4]
    xchg eax, [edi + ebx*4]
    mov  [esi + ebx*4], eax
    inc  ebx
    cmp  ebx, PCBSIZE / 4
    jl   swSwap
swNoSwap:
    add  esi, PCBSIZE
    loop swInner
    pop  ecx
    loop swOuter
swDone:
    ret
SortWork ENDP

; ResetRun : fresh copy, empty Gantt chart, cleared results
ResetRun PROC USES eax ecx edx esi edi
    call CopyToWork
    mov  doneBits, 0
    mov  addedBits, 0
    mov  ganttLen, 0
    cld
    mov  edi, OFFSET ganttArr
    mov  ecx, MAXT * 4
    mov  al, 0FFh
    rep  stosb                  ; every DWORD becomes IDLE (0FFFFFFFFh)
    mov  esi, OFFSET workList
    mov  ecx, procCount
rrsLoop:
    mov  eax, (PCB PTR [esi]).burst
    mov  (PCB PTR [esi]).remain, eax
    mov  (PCB PTR [esi]).finishT, 0
    add  esi, PCBSIZE
    loop rrsLoop
    ret
ResetRun ENDP

; RunNonPre(keyOfs, algoB)  : FCFS / SJF / Priority in ONE procedure.
; The arrived, unfinished process with the smallest key field runs to the end.
RunNonPre PROC USES ebx ecx edx esi edi, keyOfs:DWORD, algoB:DWORD
    LOCAL t:DWORD, best:DWORD, bestKey:DWORD, idx:DWORD, fullMask:DWORD
    DbgMsg msgDbgRun
    call ResetRun
    call SortWork
    mov  t, 0
    mov  ecx, procCount
    mov  eax, 1
    shl  eax, cl
    dec  eax                    ; 4 processes -> 1111b
    mov  fullMask, eax
rnMain:
    mov  eax, doneBits
    cmp  eax, fullMask
    je   rnFinished
    mov  best, -1
    mov  bestKey, 7FFFFFFFh
    mov  idx, 0
    mov  esi, OFFSET workList
rnScan:                         ; linear search for the smallest key
    mov  eax, idx
    cmp  eax, procCount
    jge  rnPicked
    bt   doneBits, eax
    jc   rnNext
    mov  ebx, (PCB PTR [esi]).arrival
    cmp  ebx, t
    jg   rnNext
    mov  edx, keyOfs
    mov  ebx, [esi + edx]       ; base + index addressing
    cmp  ebx, bestKey
    jge  rnNext
    mov  bestKey, ebx
    mov  best, eax
rnNext:
    add  esi, PCBSIZE
    inc  idx
    jmp  rnScan
rnPicked:
    cmp  best, -1
    jne  rnRun
    inc  t                      ; nobody ready: CPU idle
    jmp  rnMain
rnRun:
    INVOKE GetPcb, OFFSET workList, best
    mov  esi, eax
    mov  ecx, (PCB PTR [esi]).burst
rnFill:
    mov  eax, t
    mov  ebx, (PCB PTR [esi]).pid
    mov  ganttArr[eax*4], ebx
    inc  t
    loop rnFill
    mov  eax, t
    mov  (PCB PTR [esi]).finishT, eax
    mov  eax, best
    bts  doneBits, eax
    jmp  rnMain
rnFinished:
    mov  eax, t
    mov  ganttLen, eax
    INVOKE Finalize, algoB
    ret
RunNonPre ENDP

; AdmitArrivals(nowB) : queue every process with arrival <= nowB not queued yet
AdmitArrivals PROC USES eax ebx ecx esi, nowB:DWORD
    mov  esi, OFFSET workList
    xor  ecx, ecx
aaLoop:
    cmp  ecx, procCount
    jge  aaDone
    bt   addedBits, ecx
    jc   aaNext
    mov  eax, (PCB PTR [esi]).arrival
    cmp  eax, nowB
    jg   aaNext
    mov  ebx, qTail
    mov  rqueue[ebx*4], ecx
    inc  ebx
    and  ebx, 7                 ; circular queue of 8 entries
    mov  qTail, ebx
    inc  qCount
    bts  addedBits, ecx
aaNext:
    add  esi, PCBSIZE
    inc  ecx
    jmp  aaLoop
aaDone:
    ret
AdmitArrivals ENDP

; RunRR(quantumB, algoB) : Round Robin with a circular ready queue
RunRR PROC USES ebx ecx edx esi edi, quantumB:DWORD, algoB:DWORD
    LOCAL t:DWORD, cur:DWORD, runLen:DWORD, fullMask:DWORD
    DbgMsg msgDbgRun
    call ResetRun
    call SortWork
    mov  qHead, 0
    mov  qTail, 0
    mov  qCount, 0
    mov  t, 0
    mov  ecx, procCount
    mov  eax, 1
    shl  eax, cl
    dec  eax
    mov  fullMask, eax
rrLoop:
    mov  eax, doneBits
    cmp  eax, fullMask
    je   rrFinished
    INVOKE AdmitArrivals, t
    cmp  qCount, 0
    jne  rrHaveJob
    inc  t                      ; idle
    jmp  rrLoop
rrHaveJob:
    mov  ebx, qHead             ; dequeue
    mov  eax, rqueue[ebx*4]
    mov  cur, eax
    inc  ebx
    and  ebx, 7
    mov  qHead, ebx
    dec  qCount
    INVOKE GetPcb, OFFSET workList, cur
    mov  esi, eax
    mov  eax, quantumB          ; run = MIN(quantum, remaining)
    mov  ebx, (PCB PTR [esi]).remain
    cmp  eax, ebx
    cmovg eax, ebx
    mov  runLen, eax
    mov  ecx, eax
rrFill:
    mov  eax, t
    mov  ebx, (PCB PTR [esi]).pid
    mov  ganttArr[eax*4], ebx
    inc  t
    loop rrFill
    mov  eax, runLen
    sub  (PCB PTR [esi]).remain, eax
    INVOKE AdmitArrivals, t     ; newcomers go before the preempted process
    cmp  (PCB PTR [esi]).remain, 0
    jne  rrRequeue
    mov  eax, t
    mov  (PCB PTR [esi]).finishT, eax
    mov  eax, cur
    bts  doneBits, eax
    jmp  rrLoop
rrRequeue:
    mov  ebx, qTail
    mov  eax, cur
    mov  rqueue[ebx*4], eax
    inc  ebx
    and  ebx, 7
    mov  qTail, ebx
    inc  qCount
    jmp  rrLoop
rrFinished:
    mov  eax, t
    mov  ganttLen, eax
    INVOKE Finalize, algoB
    ret
RunRR ENDP

; Finalize(algoB) : turnaround, waiting, averages -> row algoB of resultMat
Finalize PROC USES eax ebx ecx edx esi, algoB:DWORD
    mov  esi, OFFSET workList
    mov  ecx, procCount
    xor  ebx, ebx               ; total waiting
    xor  edx, edx               ; total turnaround
fnLoop:
    mov  eax, (PCB PTR [esi]).finishT
    sub  eax, (PCB PTR [esi]).arrival
    mov  (PCB PTR [esi]).tatT, eax
    add  edx, eax
    sub  eax, (PCB PTR [esi]).burst
    mov  (PCB PTR [esi]).waitT, eax
    add  ebx, eax
    add  esi, PCBSIZE
    loop fnLoop
    mov  totalWait, ebx
    mov  totalTat, edx
    mov  ebx, algoB
    shl  ebx, 3                 ; row * 8 bytes (2 columns)
    mov  esi, OFFSET resultMat
    add  esi, ebx               ; esi = start of this algorithm's row
    INVOKE CalcAvg, totalWait, procCount
    mov  [esi], eax             ; column 0 = average waiting x100
    INVOKE CalcAvg, totalTat, procCount
    mov  [esi + 4], eax         ; column 1 = average turnaround x100
    ret
Finalize ENDP

; CalcAvg(sumB, nB) -> EAX = (sum / n) * 100   using the FPU
CalcAvg PROC, sumB:DWORD, nB:DWORD
    LOCAL ci:DWORD
    fild sumB
    fild nB
    fdivp st(1), st(0)          ; sum / n
    fmul hundred                ; x 100 (keep 2 decimals as an integer)
    fstp avgReal
    fld  avgReal
    fistp ci
    mov  eax, ci
    ret
CalcAvg ENDP

; RunAlgorithm(algoB) : choose the algorithm
RunAlgorithm PROC USES eax, algoB:DWORD
    mov  eax, algoB
    mov  lastAlgo, eax
    cmp  eax, ALGO_FCFS
    jne  raNotFcfs
    INVOKE RunNonPre, KEY_ARRIVAL, ALGO_FCFS
    jmp  raDone
raNotFcfs:
    cmp  eax, ALGO_SJF
    jne  raNotSjf
    INVOKE RunNonPre, KEY_BURST, ALGO_SJF
    jmp  raDone
raNotSjf:
    cmp  eax, ALGO_PRIO
    jne  raIsRR
    INVOKE RunNonPre, KEY_PRIO, ALGO_PRIO
    jmp  raDone
raIsRR:
    INVOKE RunRR, quantumV, ALGO_RR
raDone:
    ret
RunAlgorithm ENDP

; RunAll : run the four algorithms on the same data (menu option 8)
RunAll PROC
    LOCAL i:DWORD
    mov  i, 0
raLoop:
    INVOKE RunAlgorithm, i
    inc  i
    cmp  i, NUM_ALGOS
    jl   raLoop
    mov  compareDone, 1
    ret
RunAll ENDP

END
