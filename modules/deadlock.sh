#!/usr/bin/env bash
# =============================================================================
#  Module 5 - Deadlock Detection
#  Single-instance Resource Allocation Graph + three-state DFS cycle detection.
#  Advanced: Wait-For Graph derivation, all cycles listed, Banker's Algorithm
#  (safety + resource request) and multi-instance detection algorithm.
# =============================================================================

# ----------------------------------------------------------- RAG model -----
rag_reset() { declare -gA RAG_ADJ=(); declare -gA RAG_HOLDER=(); RAG_ALLOC_EDGES=(); RAG_REQ_EDGES=(); }

rag_add_alloc() { # R P   (Rj -> Pi)
    RAG_ADJ[$1]+="$2 "; RAG_HOLDER[$1]=$2; RAG_ALLOC_EDGES+=("$1 -> $2")
}
rag_add_req() {   # P R   (Pi -> Rj)
    RAG_ADJ[$1]+="$2 "; RAG_REQ_EDGES+=("$1 -> $2")
}

rag_load_sample() { # Test Case 4 (deadlock); pass "safe" to drop P2 -> R1
    RAG_NP=2; RAG_NR=2; rag_reset
    rag_add_alloc R1 P1; rag_add_alloc R2 P2
    rag_add_req P1 R2
    [[ "${1:-}" == safe ]] || rag_add_req P2 R1
}

_rag_read_edge() { # kind -> echoes "X Y"
    local kind="$1"
    while true; do
        _read_line "   $kind edge: "
        local a b; read -r a b _ <<< "${REPLY_LINE^^}"
        if [[ $kind == Allocation ]]; then
            if [[ $a =~ ^R([0-9]+)$ ]] && (( BASH_REMATCH[1] >= 1 && BASH_REMATCH[1] <= RAG_NR )) &&
               [[ $b =~ ^P([0-9]+)$ ]] && (( BASH_REMATCH[1] >= 1 && BASH_REMATCH[1] <= RAG_NP )); then
                if [[ -n "${RAG_HOLDER[$a]:-}" ]]; then error "   $a is single-instance and already held by ${RAG_HOLDER[$a]}."; continue; fi
                echo "$a $b"; return
            fi
            error "   Format: R<j> P<i>  e.g. 'R1 P1'  (1<=j<=$RAG_NR, 1<=i<=$RAG_NP)"
        else
            if [[ $a =~ ^P([0-9]+)$ ]] && (( BASH_REMATCH[1] >= 1 && BASH_REMATCH[1] <= RAG_NP )) &&
               [[ $b =~ ^R([0-9]+)$ ]] && (( BASH_REMATCH[1] >= 1 && BASH_REMATCH[1] <= RAG_NR )); then
                echo "$a $b"; return
            fi
            error "   Format: P<i> R<j>  e.g. 'P1 R2'  (1<=i<=$RAG_NP, 1<=j<=$RAG_NR)"
        fi
    done
}

rag_input() {
    RAG_NP=$(read_pos_int "Number of processes (1-15): " 15)
    RAG_NR=$(read_pos_int "Number of resources (single instance, 1-15): " 15)
    rag_reset
    local na nr k e
    na=$(read_nonneg_int "Number of allocation edges (Rj -> Pi): " "$RAG_NR")
    for (( k = 0; k < na; k++ )); do e=$(_rag_read_edge Allocation); rag_add_alloc $e; done
    nr=$(read_nonneg_int "Number of request edges (Pi -> Rj): " $(( RAG_NP * RAG_NR )))
    for (( k = 0; k < nr; k++ )); do e=$(_rag_read_edge Request); rag_add_req $e; done
}

# Three-state DFS: 0 = UNVISITED(white), 1 = VISITING(gray), 2 = VISITED(black)
_rag_dfs() {
    local u="$1" depth="$2" v indent
    printf -v indent '%*s' $(( depth * 2 )) ''
    RAG_STATE[$u]=1; RAG_TRACE+=("${indent}visit $u  [UNVISITED -> VISITING]")
    for v in ${RAG_ADJ[$u]:-}; do
        case ${RAG_STATE[$v]:-0} in
            0) RAG_PARENT[$v]=$u; RAG_TRACE+=("${indent}  edge $u -> $v"); _rag_dfs "$v" $(( depth + 1 )) ;;
            1) RAG_TRACE+=("${indent}  edge $u -> $v  ${C_RED}BACK EDGE (VISITING) => CYCLE${C_RESET}")
               local cyc="$v" x="$u" path=("$u")
               while [[ "$x" != "$v" ]]; do x=${RAG_PARENT[$x]}; path=("$x" "${path[@]}"); done
               cyc="${path[*]} $v"; RAG_CYCLES+=("${cyc// / -> }") ;;
            2) RAG_TRACE+=("${indent}  edge $u -> $v  (already VISITED)") ;;
        esac
    done
    RAG_STATE[$u]=2; RAG_TRACE+=("${indent}finish $u  [VISITING -> VISITED]")
}

rag_detect() {
    declare -gA RAG_STATE=() RAG_PARENT=(); RAG_TRACE=(); RAG_CYCLES=()
    local i
    for (( i = 1; i <= RAG_NP; i++ )); do (( ${RAG_STATE[P$i]:-0} == 0 )) && _rag_dfs "P$i" 0; done
    for (( i = 1; i <= RAG_NR; i++ )); do (( ${RAG_STATE[R$i]:-0} == 0 )) && _rag_dfs "R$i" 0; done
    RAG_DEADLOCKED=()
    local c p; declare -A seen=()
    for c in "${RAG_CYCLES[@]}"; do for p in ${c//->/ }; do
        [[ $p == P* && -z ${seen[$p]:-} ]] && { seen[$p]=1; RAG_DEADLOCKED+=("$p"); }; done; done
}

rag_print() {
    section "Resource Allocation Graph"
    echo "  Processes: P1..P$RAG_NP    Resources (single instance): R1..R$RAG_NR"
    echo "  Allocation edges (R -> P): ${RAG_ALLOC_EDGES[*]:-none}" | sed 's/ P\([0-9]*\) R/ P\1, R/g'
    echo "  Request edges    (P -> R): ${RAG_REQ_EDGES[*]:-none}" | sed 's/ R\([0-9]*\) P/ R\1, P/g'
    echo; echo "  Adjacency list:"
    local i n
    for n in $(for (( i = 1; i <= RAG_NP; i++ )); do echo P$i; done; for (( i = 1; i <= RAG_NR; i++ )); do echo R$i; done); do
        printf '    %-4s -> %s\n' "$n" "${RAG_ADJ[$n]:-(none)}"
    done
    echo; echo "  Wait-For Graph ${C_YELLOW}[advanced]${C_RESET} (Pi waits for Pj):"
    local any=0 e
    for e in "${RAG_REQ_EDGES[@]}"; do
        local p=${e%% *} r=${e##* }
        [[ -n "${RAG_HOLDER[$r]:-}" ]] && { echo "    $p -> ${RAG_HOLDER[$r]}   (via $r)"; any=1; }
    done
    (( any )) || echo "    (no waits)"
    section "DFS cycle-detection trace"
    printf '    %s\n' "${RAG_TRACE[@]}"
    echo
    if (( ${#RAG_CYCLES[@]} )); then
        alert "  DEADLOCK DETECTED"
        for e in "${RAG_CYCLES[@]}"; do echo "    Cycle: $e"; done
        echo "  Deadlocked processes: ${C_RED}${RAG_DEADLOCKED[*]}${C_RESET}"
        echo "  Recovery hint: abort/preempt one of ${RAG_DEADLOCKED[*]} to break the cycle."
        log_history "Deadlock" "RAG Cycle Detection" "P=$RAG_NP R=$RAG_NR result=DEADLOCK cycle=[${RAG_CYCLES[0]}]"
    else
        success "  SAFE - No cycle found, no deadlock detected."
        log_history "Deadlock" "RAG Cycle Detection" "P=$RAG_NP R=$RAG_NR result=SAFE"
    fi
}

# ----------------------------------------------------- Banker's (multi) ----
bk_load_sample() { # classic Silberschatz example
    BK_N=5; BK_M=3; BK_AVAIL=(3 3 2)
    BK_MAX=("7 5 3" "3 2 2" "9 0 2" "2 2 2" "4 3 3")
    BK_ALLOC=("0 1 0" "2 0 0" "3 0 2" "2 1 1" "0 0 2")
}
bk_input() {
    BK_N=$(read_pos_int "Number of processes (1-10): " 10)
    BK_M=$(read_pos_int "Number of resource types (1-6): " 6)
    BK_AVAIL=($(read_int_list "Available vector ($BK_M values): " "$BK_M"))
    BK_MAX=(); BK_ALLOC=(); local i
    echo "Max matrix:" >&2
    for (( i = 0; i < BK_N; i++ )); do BK_MAX+=("$(read_int_list "  Max  P$i: " "$BK_M")"); done
    echo "Allocation matrix:" >&2
    for (( i = 0; i < BK_N; i++ )); do
        while true; do
            local row; row=$(read_int_list "  Alloc P$i: " "$BK_M")
            local -a a=($row) mx=(${BK_MAX[i]}); local ok=1 j
            for (( j = 0; j < BK_M; j++ )); do (( a[j] > mx[j] )) && ok=0; done
            (( ok )) && { BK_ALLOC+=("$row"); break; }
            error "  Allocation cannot exceed Max for P$i."
        done
    done
}

# _bk_safety NEEDROWS... uses BK_AVAIL/BK_ALLOC; sets BK_SEQ[], BK_UNFINISHED[]
_bk_safety() {
    local -a need=("$@") work=("${BK_AVAIL[@]}") finish=()
    local i j progress=1
    BK_SEQ=(); BK_STEPS=()
    for (( i = 0; i < BK_N; i++ )); do finish[i]=0; done
    while (( progress )); do
        progress=0
        for (( i = 0; i < BK_N; i++ )); do
            (( finish[i] )) && continue
            local -a nd=(${need[i]}) al=(${BK_ALLOC[i]}); local ok=1
            for (( j = 0; j < BK_M; j++ )); do (( nd[j] > work[j] )) && { ok=0; break; }; done
            if (( ok )); then
                for (( j = 0; j < BK_M; j++ )); do work[j]=$(( work[j] + al[j] )); done
                finish[i]=1; progress=1; BK_SEQ+=("P$i")
                BK_STEPS+=("P$i runs: need [${nd[*]}] <= work, releases [${al[*]}] -> work = [${work[*]}]")
            fi
        done
    done
    BK_UNFINISHED=(); for (( i = 0; i < BK_N; i++ )); do (( finish[i] )) || BK_UNFINISHED+=("P$i"); done
}
_bk_need() {
    BK_NEED=(); local i j
    for (( i = 0; i < BK_N; i++ )); do
        local -a mx=(${BK_MAX[i]}) al=(${BK_ALLOC[i]}) nd=()
        for (( j = 0; j < BK_M; j++ )); do nd+=( $(( mx[j] - al[j] )) ); done
        BK_NEED+=("${nd[*]}")
    done
}
bk_print_matrices() {
    local i w=$(( BK_M * 3 + 1 )); (( w < 10 )) && w=10
    local -a W=(4 "$w" "$w" "$w")
    table_sep "${W[@]}"; table_row "${W[@]}" -- Proc Allocation Max Need; table_sep "${W[@]}"
    for (( i = 0; i < BK_N; i++ )); do table_row "${W[@]}" -- "P$i" "${BK_ALLOC[i]}" "${BK_MAX[i]}" "${BK_NEED[i]}"; done
    table_sep "${W[@]}"; echo "  Available: ${BK_AVAIL[*]}"
}
bankers_safety() {
    section "Banker's Algorithm - Safety check"
    _bk_need; bk_print_matrices; _bk_safety "${BK_NEED[@]}"
    printf '    %s\n' "${BK_STEPS[@]}"
    if (( ${#BK_UNFINISHED[@]} == 0 )); then
        success "  SYSTEM IS SAFE.  Safe sequence: < ${BK_SEQ[*]} >"
        log_history "Deadlock" "Banker's Safety" "n=$BK_N m=$BK_M SAFE seq=${BK_SEQ[*]}"
    else
        alert "  SYSTEM IS UNSAFE. Cannot finish: ${BK_UNFINISHED[*]}"
        log_history "Deadlock" "Banker's Safety" "n=$BK_N m=$BK_M UNSAFE stuck=${BK_UNFINISHED[*]}"
    fi
}
bankers_request() {
    _bk_need
    local p; p=$(read_nonneg_int "Requesting process number (0-$((BK_N-1))): " $(( BK_N - 1 )))
    local -a req=($(read_int_list "Request vector ($BK_M values): " "$BK_M"))
    local -a nd=(${BK_NEED[p]}) al=(${BK_ALLOC[p]}); local j
    section "Banker's Algorithm - Request P$p [${req[*]}]"
    for (( j = 0; j < BK_M; j++ )); do (( req[j] > nd[j] )) && { alert "  DENIED: request exceeds P$p's declared maximum need."; return; }; done
    for (( j = 0; j < BK_M; j++ )); do (( req[j] > BK_AVAIL[j] )) && { warn "  WAIT: resources not available now; P$p must wait."; return; }; done
    local -a saveA=("${BK_AVAIL[@]}"); local saveAl="${BK_ALLOC[p]}"
    for (( j = 0; j < BK_M; j++ )); do BK_AVAIL[j]=$(( BK_AVAIL[j] - req[j] )); al[j]=$(( al[j] + req[j] )); done
    BK_ALLOC[p]="${al[*]}"; _bk_need; _bk_safety "${BK_NEED[@]}"
    if (( ${#BK_UNFINISHED[@]} == 0 )); then
        success "  GRANTED: state stays safe. Safe sequence: < ${BK_SEQ[*]} >"
        log_history "Deadlock" "Banker's Request" "P$p req=[${req[*]}] GRANTED"
    else
        alert "  DENIED: granting would make the system unsafe (stuck: ${BK_UNFINISHED[*]}). State rolled back."
        BK_AVAIL=("${saveA[@]}"); BK_ALLOC[p]="$saveAl"
        log_history "Deadlock" "Banker's Request" "P$p req=[${req[*]}] DENIED-unsafe"
    fi
}
deadlock_detection_multi() { # uses Request matrix instead of Need
    section "Multi-instance Deadlock Detection (Request matrix)"
    local -a reqm=(); local i
    for (( i = 0; i < BK_N; i++ )); do reqm+=("$(read_int_list "  Current Request P$i: " "$BK_M")"); done
    _bk_safety "${reqm[@]}"
    printf '    %s\n' "${BK_STEPS[@]}"
    if (( ${#BK_UNFINISHED[@]} )); then alert "  DEADLOCK: ${BK_UNFINISHED[*]} are deadlocked."
    else success "  No deadlock. Completion order: ${BK_SEQ[*]}"; fi
    log_history "Deadlock" "Multi-instance Detect" "n=$BK_N deadlocked=${BK_UNFINISHED[*]:-none}"
}

bankers_menu() {
    echo "  Input:  1) Enter manually   2) Textbook sample (5 processes, 3 types)"
    if (( $(read_choice "Choose [1-2]: " 1 2) == 1 )); then bk_input; else bk_load_sample; fi
    while true; do
        echo; echo "  1) Safety check   2) Resource request   3) Deadlock detection (multi-instance)   4) Back"
        case $(read_choice "Select [1-4]: " 1 4) in
            1) bankers_safety ;; 2) bankers_request ;; 3) deadlock_detection_multi ;; 4) return ;;
        esac
        pause
    done
}

deadlock_module() {
    banner "Module 5 : Deadlock Detection"
    while true; do
        echo "  1) RAG cycle detection - enter graph"
        echo "  2) RAG sample: deadlock scenario (Test Case 4)"
        echo "  3) RAG sample: safe scenario (P2 -> R1 removed)"
        echo "  4) Banker's Algorithm / multi-instance detection ${C_YELLOW}[advanced]${C_RESET}"
        echo "  5) Back"
        case $(read_choice "Select [1-5]: " 1 5) in
            1) rag_input; rag_detect; rag_print ;;
            2) rag_load_sample; rag_detect; rag_print ;;
            3) rag_load_sample safe; rag_detect; rag_print ;;
            4) bankers_menu; continue ;;
            5) return ;;
        esac
        pause
    done
}
