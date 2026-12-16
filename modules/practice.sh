#!/usr/bin/env bash
# =============================================================================
#  Module 8 (v2.1) - Practice Mode
#  The toolkit generates a random exam-style problem, asks the student for the
#  answer, checks it against the toolkit's own verified algorithms and shows
#  the full worked solution.  Use  ./main.sh --seed N  for repeatable problems.
# =============================================================================

PRACT_RIGHT=0; PRACT_TOTAL=0

# Compare numbers with a 0.01 tolerance (so "6.5" and "6.50" are both right).
practice_same() { awk -v a="$1" -v b="$2" 'BEGIN { d = a - b; if (d < 0) d = -d; exit !(d < 0.011) }'; }

# practice_ask_number "prompt" expected  -> 0 if correct. Rejects non-numbers.
practice_ask_number() {
    local prompt="$1" expected="$2"
    while true; do
        _read_line "$prompt"
        if [[ "$REPLY_LINE" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then break; fi
        error "Please type a number such as 7 or 6.25."
    done
    PRACT_RIGHT_ANSWER="$expected"
    practice_same "$REPLY_LINE" "$expected"
}

practice_verdict() { # practice_verdict rc expected
    PRACT_TOTAL=$(( PRACT_TOTAL + 1 ))
    if (( $1 == 0 )); then PRACT_RIGHT=$(( PRACT_RIGHT + 1 )); success "  Correct!"
    else alert "  Not quite. The correct answer is $2."; fi
    echo "  Score: $PRACT_RIGHT/$PRACT_TOTAL"
}

# ---------------------------------------------------------------- CPU -------
practice_cpu() {
    local n=$(( RANDOM % 2 + 3 )) i
    CPU_N=$n; CPU_PID=(); CPU_AT=(); CPU_BT=(); CPU_PR=()
    for (( i = 0; i < n; i++ )); do
        CPU_PID+=("P$((i+1))"); CPU_AT+=($(( RANDOM % 5 ))); CPU_BT+=($(( RANDOM % 7 + 2 ))); CPU_PR+=($(( RANDOM % 4 + 1 )))
    done
    CPU_Q=$(( RANDOM % 2 + 2 ))
    local idx=$(( RANDOM % 5 ))   # FCFS, SJF, Priority, RR, SRTF
    OSLAB_NO_LOG=1 cpu_run_algo "$idx"
    PRACT_EXPECT=$CPU_AVG_WT
    section "Question: CPU Scheduling"
    cpu_show_workload
    echo
    echo "  Algorithm: ${C_BOLD}${CPU_ALGOS[idx]}$( (( idx == 3 )) && echo ", quantum Q = $CPU_Q" )${C_RESET}"
    echo "  Tie-break: earlier arrival first. Lower priority number = higher priority."
    practice_ask_number "  What is the AVERAGE WAITING TIME? " "$PRACT_EXPECT"; local rc=$?
    practice_verdict $rc "$PRACT_EXPECT"
    echo; echo "  ${C_BOLD}Worked solution${C_RESET}"
    OSLAB_NO_LOG=1 cpu_print_result "$idx"
}

# -------------------------------------------------------------- Paging ------
practice_paging() {
    PG_FRAMES=$(( RANDOM % 2 + 3 )); PG_REFS=(); local k=$(( RANDOM % 4 + 9 )) i
    for (( i = 0; i < k; i++ )); do PG_REFS+=($(( RANDOM % 6 ))); done
    local algo=$(( RANDOM % 3 ))   # FIFO, LRU, Optimal
    OSLAB_NO_LOG=1 pg_simulate "$algo" "$PG_FRAMES"
    PRACT_EXPECT=$PG_FAULTS
    section "Question: Page Replacement"
    echo "  Frames: $PG_FRAMES    Reference string: ${PG_REFS[*]}"
    echo "  Algorithm: ${C_BOLD}${PG_ALGOS[algo]}${C_RESET}   (all frames start empty)"
    practice_ask_number "  How many PAGE FAULTS occur? " "$PRACT_EXPECT"; local rc=$?
    practice_verdict $rc "$PRACT_EXPECT"
    echo; echo "  ${C_BOLD}Worked solution${C_RESET}"
    OSLAB_NO_LOG=1 pg_print_result "$algo"
}

# -------------------------------------------------------------- Memory ------
practice_memory() {
    local m=$(( RANDOM % 2 + 4 )) n=$(( RANDOM % 2 + 3 )) i
    MEM_BLOCKS=(); MEM_PROCS=()
    for (( i = 0; i < m; i++ )); do MEM_BLOCKS+=($(( (RANDOM % 11 + 2) * 50 ))); done
    for (( i = 0; i < n; i++ )); do MEM_PROCS+=($(( (RANDOM % 9 + 1) * 50 + RANDOM % 4 * 12 ))); done
    local algo=$(( RANDOM % 3 ))
    mem_allocate "$algo"
    local last=$(( n - 1 ))
    local ans=$(( MEM_ALLOC[last] + 1 ))   # 0 means unallocated
    section "Question: Memory Allocation"
    echo "  Blocks (KB)   : ${MEM_BLOCKS[*]}    (B1, B2, ...)"
    echo "  Processes (KB): ${MEM_PROCS[*]}    (P1, P2, ... arriving in order)"
    echo "  Strategy: ${C_BOLD}${MEM_ALGOS[algo]}${C_RESET}   (a block's leftover space stays usable)"
    practice_ask_number "  Which block number does P$n get? (type 0 if it cannot be placed) " "$ans"; local rc=$?
    practice_verdict $rc "$ans"
    echo; echo "  ${C_BOLD}Worked solution${C_RESET}"
    OSLAB_NO_LOG=1 mem_print_result "$algo"
}

# ------------------------------------------------------------ Deadlock ------
practice_deadlock() {
    RAG_NP=3; RAG_NR=3; rag_reset
    local r holder p
    for (( r = 1; r <= RAG_NR; r++ )); do
        holder=$(( RANDOM % 4 ))                       # 0 = free
        (( holder > 0 )) && rag_add_alloc "R$r" "P$holder"
    done
    local reqs=$(( RANDOM % 3 + 3 )) k
    for (( k = 0; k < reqs; k++ )); do
        p=$(( RANDOM % 3 + 1 )); r=$(( RANDOM % 3 + 1 ))
        [[ "${RAG_HOLDER[R$r]:-}" == "P$p" ]] && continue
        [[ " ${RAG_REQ_EDGES[*]} " == *" P$p -> R$r "* ]] && continue
        rag_add_req "P$p" "R$r"
    done
    rag_detect
    local dead=no; (( ${#RAG_CYCLES[@]} )) && dead=yes
    section "Question: Deadlock Detection (single-instance resources)"
    echo "  Allocation edges (R -> P): ${RAG_ALLOC_EDGES[*]:-none}" | sed 's/ P\([0-9]*\) R/ P\1, R/g'
    echo "  Request edges    (P -> R): ${RAG_REQ_EDGES[*]:-none}" | sed 's/ R\([0-9]*\) P/ R\1, P/g'
    local rc=1
    if read_yes_no "  Is there a DEADLOCK? (y/n): "; then [[ $dead == yes ]] && rc=0
    else [[ $dead == no ]] && rc=0; fi
    practice_verdict $rc "$dead"
    echo "  Hint: with single-instance resources, a cycle in the graph means deadlock."
    (( ${#RAG_CYCLES[@]} )) && echo "  Cycle found: ${RAG_CYCLES[0]}" || echo "  No cycle exists, so no deadlock."
}

practice_module() {
    banner "Module 8 : Practice Mode (quiz yourself)"
    echo "  Random problems are generated for you. Solve them on paper, type the answer,"
    echo "  and the toolkit checks it and shows the full worked solution."
    PRACT_RIGHT=0; PRACT_TOTAL=0; STEP_SUPPRESS=1     # no step hints while a question is being solved
    while true; do
        echo
        echo "  1) CPU Scheduling      4) Deadlock detection"
        echo "  2) Page Replacement    5) Mixed quiz (5 questions)"
        echo "  3) Memory Allocation   6) Back to main menu"
        local c; c=$(read_choice "Select topic [1-6]: " 1 6)
        case $c in
            1) practice_cpu ;;
            2) practice_paging ;;
            3) practice_memory ;;
            4) practice_deadlock ;;
            5) local q; for q in 1 2 3 4 5; do
                   case $(( RANDOM % 4 )) in 0) practice_cpu ;; 1) practice_paging ;; 2) practice_memory ;; 3) practice_deadlock ;; esac
               done ;;
            6) if (( PRACT_TOTAL > 0 )); then
                   echo; success "  Final score: $PRACT_RIGHT/$PRACT_TOTAL ($(calc_percent "$PRACT_RIGHT" "$PRACT_TOTAL")%)"
               fi
               STEP_SUPPRESS=0; return ;;
        esac
        pause
    done
}
