#!/usr/bin/env bash
# =============================================================================
#  OS Lab Toolkit - Benchmark Verification Suite
#  Checks every module's core algorithm against the hand-computed reference
#  results in the project report (Chapter 4) plus extra textbook cases,
#  then runs end-to-end menu sessions and input-sanitisation checks.
#  Usage: bash tests/run_tests.sh      (or ./main.sh --test)
# =============================================================================

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export OSLAB_COLOR=${OSLAB_COLOR:-1}
TMP_LOG_DIR="$(mktemp -d)"
HISTORY_FILE="$TMP_LOG_DIR/history.log"; REPORT_DIR="$TMP_LOG_DIR/reports"
source "$BASE_DIR/lib/utils.sh"
source "$BASE_DIR/lib/history.sh"
for m in cpu_scheduling memory_allocation page_replacement mft_mvt deadlock semaphore disk_scheduling; do
    source "$BASE_DIR/modules/$m.sh"
done

PASS=0; FAIL=0
check() { # check "description" expected actual
    if [[ "$2" == "$3" ]]; then PASS=$((PASS+1)); printf '  %s[PASS]%s %s\n' "$C_GREEN" "$C_RESET" "$1"
    else FAIL=$((FAIL+1)); printf '  %s[FAIL]%s %s\n         expected: %s\n         actual  : %s\n' "$C_RED" "$C_RESET" "$1" "$2" "$3"; fi
}

banner "OS Lab Toolkit - Benchmark Verification"

section "Test Case 1: CPU Scheduling (FCFS vs Round Robin, Q=3)"
cpu_load_sample
cpu_run_algo 0
check "FCFS completion times"   "5 8 16 22"  "${CPU_CT[*]}"
check "FCFS waiting times"      "0 5 8 16"   "${CPU_WT[*]}"
check "FCFS avg TAT / avg WT"   "12.75 7.25" "$CPU_AVG_TAT $CPU_AVG_WT"
cpu_run_algo 3
check "RR completion times"     "14 6 22 20" "${CPU_CT[*]}"
check "RR turnaround times"     "14 6 22 20" "${CPU_TAT[*]}"
check "RR waiting times"        "9 3 14 14"  "${CPU_WT[*]}"
check "RR avg TAT / avg WT"     "15.50 10.00" "$CPU_AVG_TAT $CPU_AVG_WT"

section "Extra CPU cases (arrivals, idle gaps, preemption)"
CPU_N=4; CPU_PID=(P1 P2 P3 P4); CPU_AT=(0 1 2 3); CPU_BT=(8 4 9 5); CPU_PR=(3 1 4 2); CPU_Q=2
cpu_run_algo 1; check "SJF-NP CT (Silberschatz 0/8,1/4,2/9,3/5)" "8 12 26 17" "${CPU_CT[*]}"
cpu_run_algo 4; check "SRTF avg WT = 6.50"                       "6.50" "$CPU_AVG_WT"
cpu_run_algo 2; check "Priority-NP CT"                           "8 12 26 17" "${CPU_CT[*]}"
cpu_run_algo 5; check "Priority-P CT"                            "17 5 26 10" "${CPU_CT[*]}"
CPU_N=2; CPU_PID=(P1 P2); CPU_AT=(2 10); CPU_BT=(3 2); CPU_PR=(1 1); CPU_Q=2
cpu_run_algo 0; check "FCFS with idle gaps: Gantt labels" "IDLE P1 IDLE P2" "${G_LABEL[*]}"
check "FCFS with idle gaps: CT" "5 12" "${CPU_CT[*]}"

section "Test Case 2: Memory Allocation (blocks 100 500 200 300 600)"
mem_load_sample
mem_allocate 0; check "First Fit blocks (B2,B5,B2,--)" "1 4 1 -1" "${MEM_ALLOC[*]}"
check "First Fit: P3 placed in B2 with 288 KB available" "288" "${MEM_REM_BEFORE[2]}"
mem_allocate 1; check "Best Fit blocks (B4,B2,B3,B5)"   "3 1 2 4" "${MEM_ALLOC[*]}"
mem_allocate 2; check "Worst Fit blocks (B5,B2,B5,--)"  "4 1 4 -1" "${MEM_ALLOC[*]}"
check "Worst Fit: P3 placed in B5 with 388 KB available" "388" "${MEM_REM_BEFORE[2]}"
check "Worst Fit total free memory" "959" "$MEM_FREE_TOTAL"

section "Test Case 3: Page Replacement (f=3, 7 0 1 2 0 3 0 4 2 3 0 3 2)"
pg_load_sample
pg_simulate 0 3 q; check "FIFO faults/hits = 10/3"  "10 3" "$PG_FAULTS $PG_HITS"
check "FIFO fault ratio 0.77, hit ratio 0.23" "0.77 0.23" "$(calc_ratio $PG_FAULTS 13) $(calc_ratio $PG_HITS 13)"
pg_simulate 1 3 q; check "LRU faults/hits = 9/4"    "9 4" "$PG_FAULTS $PG_HITS"
check "LRU fault ratio 0.69" "0.69" "$(calc_ratio $PG_FAULTS 13)"
pg_simulate 2 3 q; check "Optimal faults/hits = 7/6" "7 6" "$PG_FAULTS $PG_HITS"
check "Optimal hit ratio 0.46" "0.46" "$(calc_ratio $PG_HITS 13)"
PG_REFS=(1 2 3 4 1 2 5 1 2 3 4 5)
pg_simulate 0 3 q; a=$PG_FAULTS; pg_simulate 0 4 q
check "Belady's anomaly: FIFO 3 frames=9, 4 frames=10" "9 10" "$a $PG_FAULTS"

section "Module 4: MFT / MVT"
MFT_TOTAL=1000; MFT_OS=200; MFT_PART=200; MFT_PROCS=(150 200 250 100 180 50)
mft_simulate
check "MFT partitions = 4, leftover = 0" "4 0" "$MFT_NPART $MFT_EXT"
check "MFT allocation (P3 too large, P6 no free partition)" "0 1 -1 2 3 -1" "${MFT_ALLOC[*]}"
check "MFT internal fragmentation = 170 KB" "170" "$MFT_IF"
mvt_init 1000 200; MVT_STRATEGY=0
mvt_allocate P1 300; mvt_allocate P2 200; mvt_allocate P3 250; mvt_release P2; mvt_release P1 >/dev/null
mvt_free_stats; check "MVT: release P1,P2 coalesces into one 500 KB hole" "550 500 2" "$MVT_FREE $MVT_LARGEST $MVT_HOLES"
mvt_init 1000 200; mvt_allocate P1 300; mvt_allocate P2 200; mvt_allocate P3 250; mvt_release P2
rc=0; mvt_allocate P4 230 || rc=$?
check "MVT external fragmentation detected (250 free but holes 200+50)" "2 250 200" "$rc $MVT_FREE $MVT_LARGEST"
mvt_compact; rc=0; mvt_allocate P4 230 || rc=$?
check "MVT after compaction the request fits" "0" "$rc"

section "Test Case 4: Deadlock Detection (RAG)"
rag_load_sample; rag_detect
check "Deadlock scenario -> cycle found" "1" "${#RAG_CYCLES[@]}"
check "Cycle path" "P1 -> R2 -> P2 -> R1 -> P1" "${RAG_CYCLES[0]}"
check "Deadlocked processes" "P1 P2" "${RAG_DEADLOCKED[*]}"
rag_load_sample safe; rag_detect
check "Safe scenario (P2 -> R1 removed) -> no cycle" "0" "${#RAG_CYCLES[@]}"
bk_load_sample; _bk_need; _bk_safety "${BK_NEED[@]}"
check "Banker's safe sequence (Silberschatz)" "P1 P3 P4 P0 P2" "${BK_SEQ[*]}"

section "Module 6: Semaphores"
sem_run binary 1 "P1:P P2:P P3:P P1:V P2:V P3:V"
check "Binary: final S=1, nobody blocked" "1 0 0" "$SEM_FINAL ${#SEM_QUEUE[@]} $SEM_VIOLATIONS"
IFS='|' read -r _ _ _ _ _ q _ _ <<< "${SEM_ROWS[2]}"; check "Binary: queue after 3rd wait" "P2 P3" "$q"
sem_run counting 2 "A:P B:P C:P D:P A:V"
check "Counting S=2: C,D block, A's V wakes C" "0 D" "$SEM_FINAL ${SEM_QUEUE[*]}"
pc_run 2 "P P P C C C C P"
check "Producer-Consumer final state" "mutex=1 empty=2 full=0 buffer=[]" "$PC_FINAL"

section "Module 7 (advanced): Disk scheduling (head 53, 98 183 37 122 14 124 65 67)"
disk_load_sample
disk_run 0; check "FCFS movement 640"   640 "$DISK_MOVE"
disk_run 1; check "SSTF movement 236"   236 "$DISK_MOVE"
disk_run 2; check "SCAN (up) movement 331"   331 "$DISK_MOVE"
disk_run 4; check "LOOK (up) movement 299"   299 "$DISK_MOVE"
disk_run 5; check "C-LOOK (up) movement 322" 322 "$DISK_MOVE"

section "End-to-end menu sessions and input sanitisation"
run_main() { OSLAB_NO_PAUSE=1 HISTORY_FILE="$HISTORY_FILE" REPORT_DIR="$REPORT_DIR" OSLAB_COLOR=0 timeout 20 bash "$BASE_DIR/main.sh" --no-color 2>&1; }
out=$(printf 'abc\n-5\n0\n1\n3\n1\n8\n9\n' | run_main)
check "Invalid menu input re-prompts (abc, -5, 0)" "3" "$(grep -c 'Invalid choice' <<< "$out")"
check "FCFS run through menu shows avg TAT 12.75" "1" "$(grep -c 'Average Turnaround Time : 12.75' <<< "$out")"
out=$(printf '1\n1\nx\n2\n0\n-1\n0\n1\n0\n3\n1\n9\n2\n1\n8\n9\n' | run_main)
check "Manual CPU entry rejects 'x' and negative/zero burst" "3" "$(grep -cE 'Invalid input' <<< "$out")"
out=$(printf '%s\n' 2 2 5 6  3 2 6 7 8  5 2 3 4 2 1 4 5  6 4 3 5  4 1000 200 3 '300 200 250' 3 300 1 4 4  10 2 7 8  7 5  8  9 | run_main)
check "All modules reachable end-to-end" "1" "$(grep -c 'Goodbye' <<< "$out")"
check "Deadlock reported via menu" "1" "$(grep -c 'DEADLOCK DETECTED' <<< "$out")"
out=$(printf '1\n3\n' | run_main); rc=$?
check "Exhausted input ends the program cleanly (exit 0, no hang)" "0" "$rc"
check "History log records every simulation" "1" "$( [[ $(wc -l < "$HISTORY_FILE") -ge 5 ]] && echo 1 || echo 0)"

rm -rf "$TMP_LOG_DIR"
echo; hr '=' 72
if (( FAIL == 0 )); then success "  ALL $PASS CHECKS PASSED"
else error "  $FAIL FAILED, $PASS passed"; fi
hr '=' 72
exit $(( FAIL > 0 ))
