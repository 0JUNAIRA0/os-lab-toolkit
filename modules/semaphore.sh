#!/usr/bin/env bash
# =============================================================================
#  Module 6 - Semaphore Simulation
#  Binary / Counting semaphore P (wait) and V (signal) with a blocked queue,
#  and bounded-buffer Producer-Consumer with mutex / empty / full.
#  Advanced: Dining Philosophers (deadlock-free resource ordering) and
#  invariant checks on every step.
#  NOTE: deterministic, sequential user-space model - not kernel atomics.
# =============================================================================

# ------------------------------------------------- binary / counting -------
# sem_run type init "P1:P P2:P P1:V ..."   type = binary|counting
sem_run() {
    local type="$1" S="$2" ops="$3"
    local -a queue=() incs=()
    local step=0 tok
    SEM_ROWS=(); SEM_VIOLATIONS=0
    for tok in $ops; do
        step=$(( step + 1 ))
        local proc=${tok%%:*} op=${tok##*:} before=$S action
        op=${op^^}; [[ $op == WAIT ]] && op=P; [[ $op == SIGNAL ]] && op=V
        if [[ $op == P ]]; then
            if (( S > 0 )); then S=$(( S - 1 )); incs+=("$proc"); action="$proc enters critical section"
            else queue+=("$proc"); action="$proc BLOCKED (S=0)"; fi
        else
            # remove proc from the set of holders (if present)
            local k found=-1; for k in "${!incs[@]}"; do [[ ${incs[k]} == "$proc" ]] && { found=$k; break; }; done
            (( found >= 0 )) && { unset 'incs[found]'; incs=("${incs[@]}"); }
            if (( ${#queue[@]} )); then
                local w=${queue[0]}; queue=("${queue[@]:1}"); incs+=("$w"); action="$proc signals -> wakes $w"
            else
                if [[ $type == binary ]] && (( S >= 1 )); then action="$proc signals (S already 1, stays 1)"
                else S=$(( S + 1 )); action="$proc signals -> S++"; fi
            fi
        fi
        # invariant check
        if (( S < 0 )) || { [[ $type == binary ]] && (( S > 1 )); }; then SEM_VIOLATIONS=$(( SEM_VIOLATIONS + 1 )); fi
        SEM_ROWS+=("$step|$proc|$op|$before|$S|${queue[*]:--}|${incs[*]:--}|$action")
    done
    SEM_FINAL=$S; SEM_QUEUE=("${queue[@]}")
}

sem_print() {
    local type="$1" init="$2"
    section "${type^} semaphore  (initial S = $init)"
    local -a W=(4 5 3 8 7 12 14 32)
    table_sep "${W[@]}"; table_row "${W[@]}" -- Step Proc Op "S before" "S after" "Blocked Q" "In CS" Action; table_sep "${W[@]}"
    local r; for r in "${SEM_ROWS[@]}"; do IFS='|' read -r a b c d e f g h <<< "$r"; table_row "${W[@]}" -- "$a" "$b" "$c" "$d" "$e" "$f" "$g" "$h"; done
    table_sep "${W[@]}"
    echo "  Final S = $SEM_FINAL ; still blocked: ${SEM_QUEUE[*]:-none}"
    if (( SEM_VIOLATIONS == 0 )); then
        if [[ $type == binary ]]; then success "  Invariant check passed: S stayed in {0,1} on every step."
        else success "  Invariant check passed: S never went negative."; fi
    else alert "  Invariant violated $SEM_VIOLATIONS time(s)!"; fi
    log_history "Semaphore" "${type^}" "init=$init ops=${#SEM_ROWS[@]} final=$SEM_FINAL blocked=${SEM_QUEUE[*]:-none}"
}

sem_basic_menu() {
    local type="$1" init ops
    if [[ $type == binary ]]; then init=$(read_nonneg_int "Initial value of S (0 or 1): " 1)
    else init=$(read_nonneg_int "Initial value of S (>= 0): "); fi
    echo "Enter operations as Process:Op separated by spaces, Op = P (wait) or V (signal)." >&2
    echo "Example: P1:P P2:P P3:P P1:V P2:V" >&2
    while true; do
        _read_line "Operations: "
        ops="$REPLY_LINE"; local ok=1 t
        [[ -z $ops ]] && ok=0
        for t in $ops; do [[ ${t^^} =~ ^[A-Z0-9]+:(P|V|WAIT|SIGNAL)$ ]] || ok=0; done
        (( ok )) && break; error "Invalid format. Use tokens like P1:P or P2:V"
    done
    sem_run "$type" "$init" "${ops^^}"; sem_print "$type" "$init"
}

# --------------------------------------------------- producer-consumer -----
# pc_run N "P C P P C ..."
pc_run() {
    local N="$1" seq="$2"
    local mutex=1 empty=$N full=0 item=0 step=0 ev
    local -a buffer=() pblk=() cblk=()
    PC_ROWS=()
    _pc_row() { PC_ROWS+=("$step|$1|$mutex|$empty|$full|[${buffer[*]}]|${pblk[*]:--}|${cblk[*]:--}|$2"); }
    for ev in $seq; do
        step=$(( step + 1 )); ev=${ev^^}
        if [[ $ev == P* ]]; then
            local name="Prod$(( ${#PC_ROWS[@]} + 1 ))"
            if (( empty > 0 )); then
                empty=$(( empty - 1 )); mutex=0; item=$(( item + 1 )); buffer+=("i$item"); mutex=1
                if (( ${#cblk[@]} )); then   # signal(full) wakes a blocked consumer
                    local c=${cblk[0]}; cblk=("${cblk[@]:1}")
                    local got=${buffer[0]}; buffer=("${buffer[@]:1}"); empty=$(( empty + 1 ))
                    _pc_row "Producer" "produced i$item; woke $c which consumed $got"
                else full=$(( full + 1 )); _pc_row "Producer" "wait(empty) wait(mutex) put i$item signal(mutex) signal(full)"; fi
            else
                pblk+=("P@$step"); _pc_row "Producer" "${C_YELLOW}BLOCKED on empty (buffer full)${C_RESET}"
            fi
        else
            if (( full > 0 )); then
                full=$(( full - 1 )); mutex=0; local got=${buffer[0]}; buffer=("${buffer[@]:1}"); mutex=1
                if (( ${#pblk[@]} )); then   # signal(empty) wakes a blocked producer
                    local p=${pblk[0]}; pblk=("${pblk[@]:1}"); item=$(( item + 1 )); buffer+=("i$item"); full=$(( full + 1 ))
                    _pc_row "Consumer" "consumed $got; woke $p which put i$item"
                else empty=$(( empty + 1 )); _pc_row "Consumer" "wait(full) wait(mutex) take $got signal(mutex) signal(empty)"; fi
            else
                cblk+=("C@$step"); _pc_row "Consumer" "${C_YELLOW}BLOCKED on full (buffer empty)${C_RESET}"
            fi
        fi
        # invariant: empty + full + blocked-wakeups == N  and 0<=full<=N
        (( empty + full != N || full < 0 || full > N )) && PC_ROWS[-1]+=" ${C_RED}!! invariant broken${C_RESET}"
    done
    PC_FINAL="mutex=$mutex empty=$empty full=$full buffer=[${buffer[*]}]"
}

pc_menu() {
    local N seq
    N=$(read_pos_int "Buffer capacity N (1-10): " 10)
    echo "Enter a sequence of events: P = producer tries to produce, C = consumer tries to consume." >&2
    echo "Example: P P C P P P C C C C   (or type R for a random sequence of 12)" >&2
    while true; do
        _read_line "Sequence: "; seq="${REPLY_LINE^^}"
        if [[ $seq == R ]]; then seq=""; local i; for (( i = 0; i < 12; i++ )); do (( RANDOM % 2 )) && seq+="P " || seq+="C "; done; echo "  Using: $seq"; break; fi
        local ok=1 t; [[ -z $seq ]] && ok=0
        for t in $seq; do [[ $t == P || $t == C ]] || ok=0; done
        (( ok )) && break; error "Use only P and C separated by spaces."
    done
    pc_run "$N" "$seq"
    section "Producer-Consumer (bounded buffer N = $N; mutex=1, empty=$N, full=0)"
    local -a W=(4 8 5 5 4 $(( N * 4 + 2 )) 8 8 58)
    table_sep "${W[@]}"; table_row "${W[@]}" -- Step Actor mutex empty full Buffer "P-wait" "C-wait" Action; table_sep "${W[@]}"
    local r; for r in "${PC_ROWS[@]}"; do IFS='|' read -r a b c d e f g h i <<< "$r"; table_row "${W[@]}" -- "$a" "$b" "$c" "$d" "$e" "$f" "$g" "$h" "$i"; done
    table_sep "${W[@]}"; echo "  Final: $PC_FINAL"
    log_history "Semaphore" "Producer-Consumer" "N=$N events=${#PC_ROWS[@]} final: $PC_FINAL"
}

# ------------------------------------------- dining philosophers (adv) -----
dining_philosophers() {
    local n; n=$(read_pos_int "Number of philosophers (2-8): " 8)
    (( n < 2 )) && n=2
    section "Dining Philosophers (n = $n) - resource-ordering solution"
    echo "  Each philosopher picks up the LOWER-numbered fork first, which breaks circular wait."
    local -a fork=() ate=(); local i round=0 eaten=0
    for (( i = 0; i < n; i++ )); do fork[i]=-1; ate[i]=0; done
    while (( eaten < n )); do
        round=$(( round + 1 )); local line="  Round $round: "
        for (( i = 0; i < n; i++ )); do
            (( ate[i] )) && continue
            local l=$i r=$(( (i + 1) % n )); local a=$(( l < r ? l : r )) b=$(( l < r ? r : l ))
            if (( fork[a] == -1 && fork[b] == -1 )); then fork[a]=$i; fork[b]=$i; line+="Ph$i eats (F$a,F$b)  "; ate[i]=2; fi
        done
        for (( i = 0; i < n; i++ )); do
            if (( ate[i] == 2 )); then ate[i]=1; eaten=$(( eaten + 1 ))
                local k; for (( k = 0; k < n; k++ )); do (( fork[k] == i )) && fork[k]=-1; done; fi
        done
        echo "$line"
    done
    success "  All $n philosophers ate in $round rounds - no deadlock, no starvation."
    log_history "Semaphore" "Dining Philosophers" "n=$n rounds=$round deadlock=none"
}

semaphore_module() {
    banner "Module 6 : Semaphore Simulation"
    while true; do
        echo "  1) Binary semaphore   2) Counting semaphore   3) Producer-Consumer (bounded buffer)"
        echo "  4) Dining Philosophers ${C_YELLOW}[advanced]${C_RESET}   5) Back"
        case $(read_choice "Select [1-5]: " 1 5) in
            1) sem_basic_menu binary ;; 2) sem_basic_menu counting ;; 3) pc_menu ;;
            4) dining_philosophers ;; 5) return ;;
        esac
        pause
    done
}
