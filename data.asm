; ============================================================
; CPU Scheduling Simulator - COAL Lab Semester Project (CEL324)
; Module 2 of 5 : data.asm - all shared data
; ============================================================
INCLUDE Irvine32.inc
.686
INCLUDE project.inc

PUBLIC procList, workList, procCount, quantumV, doneBits, addedBits
PUBLIC ganttArr, ganttLen, totalWait, totalTat
PUBLIC resultMat, algoNames, lastAlgo, compareDone
PUBLIC rqueue, qHead, qTail, qCount
PUBLIC seedVal, cursorPos, fileBuf, fileMagic, procFileName, avgReal, hundred

.data
procList    PCB MAXP DUP(<>)       ; array of structures: user data
workList    PCB MAXP DUP(<>)       ; working copy used by the algorithms
procCount   DWORD 0
quantumV    DWORD 2

doneBits    DWORD 0                ; one bit per process (BT / BTS / TEST)
addedBits   DWORD 0

ganttArr    DWORD MAXT DUP(IDLE)   ; process running at each time unit
ganttLen    DWORD 0
totalWait   DWORD 0
totalTat    DWORD 0

; 2-D array of numbers: 4 algorithms x 2 columns (avg wait x100, avg TAT x100)
resultMat   DWORD 8 DUP(0)
lastAlgo    DWORD 0
compareDone DWORD 0

; 2-D array of strings: 4 rows x 16 bytes
algoNames   BYTE "FCFS",0,11 DUP(0)
            BYTE "SJF",0,12 DUP(0)
            BYTE "Priority",0,7 DUP(0)
            BYTE "Round Robin",0,4 DUP(0)

rqueue      DWORD 8 DUP(0)         ; circular ready queue (Round Robin)
qHead       DWORD 0
qTail       DWORD 0
qCount      DWORD 0

seedVal     SEEDU <12345>          ; LCG seed (union)
cursorPos   COORD <0,0>
fileBuf     BYTE FILEBUF_SIZE DUP(0)
fileMagic   BYTE "CPUS"
procFileName BYTE "procs.dat",0

avgReal     REAL4 0.0
hundred     REAL4 100.0

END
