; ============================================================
; CPU Scheduling Simulator - COAL Lab Semester Project (CEL324)
; Module 3 of 5 : input.asm - validated input, random numbers, file I/O
; ============================================================
INCLUDE Irvine32.inc
.686
INCLUDE project.inc
INCLUDE data.inc

PUBLIC ReadNumber, GetPcb, StoreProc, EnterProcesses, RandomProcesses
PUBLIC SeedLCG, LcgNext, GotoXY2, SaveProcesses, LoadProcesses

.data
msgBad1     BYTE "  Invalid! Enter a number from ",0
msgTo       BYTE " to ",0
msgColon    BYTE ": ",0
msgHowMany  BYTE "How many processes (1-6)? ",0
msgProcNo   BYTE "--- Process P",0
msgArrival  BYTE "  Arrival time (0-10): ",0
msgBurst    BYTE "  Burst time   (1-8) : ",0
msgPrio     BYTE "  Priority (1-9, 1 = highest): ",0
msgSaved    BYTE "Saved to procs.dat",0Dh,0Ah,0
msgSaveFail BYTE "Nothing to save (or file error).",0Dh,0Ah,0
msgLoaded   BYTE "Loaded from procs.dat",0Dh,0Ah,0
msgNoFile   BYTE "procs.dat not found.",0Dh,0Ah,0
msgBadFile  BYTE "procs.dat is not a valid file.",0Dh,0Ah,0

.code

; ReadNumber(loB, hiB) -> EAX : repeat until loB <= value <= hiB
ReadNumber PROC USES ebx, loB:DWORD, hiB:DWORD
rnRetry:
    call ReadInt                ; OF = 1 if not a number
    jo   rnBad
    cmp  eax, loB
    jl   rnBad
    cmp  eax, hiB
    jg   rnBad
    ret
rnBad:
    PrintStr msgBad1
    mov  eax, loB
    call WriteDec
    PrintStr msgTo
    mov  eax, hiB
    call WriteDec
    PrintStr msgColon
    jmp  rnRetry
ReadNumber ENDP

; GetPcb(baseP, indexB) -> EAX = baseP + indexB * SIZEOF PCB
GetPcb PROC USES ecx edx, baseP:DWORD, indexB:DWORD
    mov  eax, indexB
    mov  ecx, PCBSIZE
    mul  ecx
    add  eax, baseP
    ret
GetPcb ENDP

; StoreProc : fill entry idxB of procList
StoreProc PROC USES eax esi, idxB:DWORD, arrB:DWORD, burB:DWORD, priB:DWORD
    INVOKE GetPcb, OFFSET procList, idxB
    mov  esi, eax
    mov  eax, idxB
    inc  eax
    mov  (PCB PTR [esi]).pid, eax
    mov  eax, arrB
    mov  (PCB PTR [esi]).arrival, eax
    mov  eax, burB
    mov  (PCB PTR [esi]).burst, eax
    mov  (PCB PTR [esi]).remain, eax
    mov  eax, priB
    mov  (PCB PTR [esi]).prio, eax
    mov  compareDone, 0
    ret
StoreProc ENDP

; Menu option 1: manual input with validation
EnterProcesses PROC USES eax
    LOCAL idx:DWORD, vArr:DWORD, vBur:DWORD, vPri:DWORD
    PrintStr msgHowMany
    INVOKE ReadNumber, 1, MAXP
    mov  procCount, eax
    mov  idx, 0
epLoop:
    mov  eax, idx
    cmp  eax, procCount
    jge  epDone
    PrintStr msgProcNo
    mov  eax, idx
    inc  eax
    call WriteDec
    call Crlf
    PrintStr msgArrival
    INVOKE ReadNumber, 0, 10
    mov  vArr, eax
    PrintStr msgBurst
    INVOKE ReadNumber, 1, 8
    mov  vBur, eax
    PrintStr msgPrio
    INVOKE ReadNumber, 1, 9
    mov  vPri, eax
    INVOKE StoreProc, idx, vArr, vBur, vPri
    inc  idx
    jmp  epLoop
epDone:
    ret
EnterProcesses ENDP

; Menu option 2: random processes (our own LCG + Irvine RandomRange)
RandomProcesses PROC USES eax
    LOCAL idx:DWORD, vArr:DWORD, vBur:DWORD, vPri:DWORD
    PrintStr msgHowMany
    INVOKE ReadNumber, 1, MAXP
    mov  procCount, eax
    call Randomize
    call SeedLCG
    mov  idx, 0
rpLoop:
    mov  eax, idx
    cmp  eax, procCount
    jge  rpDone
    INVOKE LcgNext, 11          ; arrival 0..10
    mov  vArr, eax
    INVOKE LcgNext, 8
    inc  eax                    ; burst 1..8
    mov  vBur, eax
    mov  eax, 9
    call RandomRange
    inc  eax                    ; priority 1..9
    mov  vPri, eax
    INVOKE StoreProc, idx, vArr, vBur, vPri
    inc  idx
    jmp  rpLoop
rpDone:
    ret
RandomProcesses ENDP

; SeedLCG : seed from GetTickCount (Win32), made odd with OR
SeedLCG PROC
    INVOKE GetTickCount
    mov  seedVal.seedFull, eax
    or   seedVal.seedLo, 1
    ret
SeedLCG ENDP

; LcgNext(limitV) -> EAX in 0..limitV-1   (seed = seed*1103515245 + 12345)
LcgNext PROC USES ebx edx, limitV:DWORD
    mov  eax, seedVal.seedFull
    mov  ebx, 1103515245
    mul  ebx
    add  eax, 12345
    mov  seedVal.seedFull, eax
    shr  eax, 16
    and  eax, 7FFFh
    xor  edx, edx
    div  limitV
    mov  eax, edx
    ret
LcgNext ENDP

; GotoXY2(xB, yB) : Win32 SetConsoleCursorPosition
GotoXY2 PROC USES eax, xB:DWORD, yB:DWORD
    mov  eax, xB
    mov  cursorPos.X, ax
    mov  eax, yB
    mov  cursorPos.Y, ax
    INVOKE GetStdHandle, STD_OUTPUT_HANDLE
    INVOKE SetConsoleCursorPosition, eax, cursorPos
    ret
GotoXY2 ENDP

; SaveProcesses : file = "CPUS" + count + PCB array
SaveProcesses PROC USES eax ebx ecx edx esi edi
    LOCAL hFile:DWORD, written:DWORD, totalB:DWORD
    cmp  procCount, 0
    je   spFail
    cld
    mov  edi, OFFSET fileBuf
    mov  esi, OFFSET fileMagic
    mov  ecx, 4
    rep  movsb                  ; signature
    mov  eax, procCount
    stosd                       ; count
    mov  eax, procCount
    mov  ebx, PCBSIZE
    mul  ebx
    mov  ecx, eax
    mov  esi, OFFSET procList
    rep  movsb                  ; PCB array
    mov  eax, edi
    sub  eax, OFFSET fileBuf
    mov  totalB, eax
    INVOKE CreateFile, ADDR procFileName, MY_GENERIC_WRITE, 0, 0, MY_CREATE_ALWAYS, MY_ATTR_NORMAL, 0
    cmp  eax, BAD_HANDLE
    je   spFail
    mov  hFile, eax
    INVOKE WriteFile, hFile, OFFSET fileBuf, totalB, ADDR written, 0
    INVOKE CloseHandle, hFile
    PrintStr msgSaved
    jmp  spExit
spFail:
    PrintStr msgSaveFail
spExit:
    ret
SaveProcesses ENDP

; LoadProcesses : ReadFile + REPE CMPSB signature test
LoadProcesses PROC USES eax ebx ecx edx esi edi
    LOCAL hFile:DWORD, got:DWORD
    INVOKE CreateFile, ADDR procFileName, MY_GENERIC_READ, 0, 0, MY_OPEN_EXISTING, MY_ATTR_NORMAL, 0
    cmp  eax, BAD_HANDLE
    je   lpNoFile
    mov  hFile, eax
    INVOKE ReadFile, hFile, OFFSET fileBuf, FILEBUF_SIZE, ADDR got, 0
    INVOKE CloseHandle, hFile
    cmp  got, 8
    jl   lpBad
    cld
    mov  esi, OFFSET fileBuf
    mov  edi, OFFSET fileMagic
    mov  ecx, 4
    repe cmpsb                  ; compare the 4-byte signature
    jne  lpBad
    mov  eax, DWORD PTR fileBuf[4]
    cmp  eax, 1
    jl   lpBad
    cmp  eax, MAXP
    jg   lpBad
    mov  ebx, PCBSIZE
    mul  ebx
    add  eax, 8
    cmp  got, eax               ; file big enough?
    jl   lpBad
    mov  eax, DWORD PTR fileBuf[4]
    mov  procCount, eax
    mul  ebx
    mov  ecx, eax
    mov  esi, OFFSET fileBuf
    add  esi, 8
    mov  edi, OFFSET procList
    rep  movsb
    mov  compareDone, 0
    PrintStr msgLoaded
    jmp  lpExit
lpNoFile:
    PrintStr msgNoFile
    jmp  lpExit
lpBad:
    PrintStr msgBadFile
lpExit:
    ret
LoadProcesses ENDP

END
