#!/usr/bin/env bash
# =============================================================================
#  Module 7 (ADVANCED) - Disk-Arm Scheduling
#  FCFS, SSTF, SCAN, C-SCAN, LOOK, C-LOOK with seek sequence, total head
#  movement, ASCII head-movement chart and Compare-All.
#  (Listed as "future scope" in the project report.)
# =============================================================================

DISK_ALGOS=("FCFS" "SSTF" "SCAN" "C-SCAN" "LOOK" "C-LOOK")

disk_load_sample() { DISK_SIZE=200; DISK_HEAD=53; DISK_DIR=1; DISK_REQ=(98 183 37 122 14 124 65 67); }

disk_input() {
    DISK_SIZE=$(read_pos_int "Number of cylinders (e.g. 200): ")
    DISK_HEAD=$(read_nonneg_int "Initial head position (0-$((DISK_SIZE-1))): " $(( DISK_SIZE - 1 )))
    local n; n=$(read_pos_int "Number of requests (1-30): " 30)
    while true; do
        DISK_REQ=($(read_int_list "Enter $n cylinder requests: " "$n"))
        local ok=1 r; for r in "${DISK_REQ[@]}"; do (( r >= DISK_SIZE )) && ok=0; done
        (( ok )) && break; error "Requests must be between 0 and $((DISK_SIZE-1))."
    done
    echo "  Head direction: 1) towards higher cylinders   2) towards lower cylinders" >&2
    DISK_DIR=$(( $(read_choice "Choose [1-2]: " 1 2) == 1 ? 1 : 0 ))
}

# disk_run algo -> DISK_SEQ[] (positions visited incl. start), DISK_MOVE
disk_run() {
    local algo="$1" head=$DISK_HEAD i
    local -a sorted lower=() upper=()
    sorted=($(printf '%s\n' "${DISK_REQ[@]}" | sort -n))
    for i in "${sorted[@]}"; do if (( i < head )); then lower+=("$i"); else upper+=("$i"); fi; done
    local -a rlower=(); for (( i = ${#lower[@]} - 1; i >= 0; i-- )); do rlower+=("${lower[i]}"); done
    local -a rupper=(); for (( i = ${#upper[@]} - 1; i >= 0; i-- )); do rupper+=("${upper[i]}"); done
    local max=$(( DISK_SIZE - 1 ))
    DISK_SEQ=("$head")
    case $algo in
        0) DISK_SEQ+=("${DISK_REQ[@]}") ;;
        1) local -a pend=("${DISK_REQ[@]}"); local cur=$head
           while (( ${#pend[@]} )); do
               local best=0 bd=-1
               for i in "${!pend[@]}"; do local d=$(( pend[i] - cur )); (( d < 0 )) && d=$(( -d ))
                   (( bd < 0 || d < bd )) && { bd=$d; best=$i; }; done
               cur=${pend[best]}; DISK_SEQ+=("$cur"); unset 'pend[best]'; pend=("${pend[@]}")
           done ;;
        2) if (( DISK_DIR )); then DISK_SEQ+=("${upper[@]}"); (( ${#lower[@]} )) && DISK_SEQ+=("$max" "${rlower[@]}")
           else DISK_SEQ+=("${rlower[@]}"); (( ${#upper[@]} )) && DISK_SEQ+=(0 "${upper[@]}"); fi ;;
        3) if (( DISK_DIR )); then DISK_SEQ+=("${upper[@]}"); (( ${#lower[@]} )) && DISK_SEQ+=("$max" 0 "${lower[@]}")
           else DISK_SEQ+=("${rlower[@]}"); (( ${#upper[@]} )) && DISK_SEQ+=(0 "$max" "${rupper[@]}"); fi ;;
        4) if (( DISK_DIR )); then DISK_SEQ+=("${upper[@]}" "${rlower[@]}"); else DISK_SEQ+=("${rlower[@]}" "${upper[@]}"); fi ;;
        5) if (( DISK_DIR )); then DISK_SEQ+=("${upper[@]}" "${lower[@]}"); else DISK_SEQ+=("${rlower[@]}" "${rupper[@]}"); fi ;;
    esac
    DISK_MOVE=0
    for (( i = 1; i < ${#DISK_SEQ[@]}; i++ )); do
        local d=$(( DISK_SEQ[i] - DISK_SEQ[i-1] )); (( d < 0 )) && d=$(( -d )); DISK_MOVE=$(( DISK_MOVE + d ))
    done
}

disk_chart() {
    local w=60 i
    echo "  Head movement (0 .. $((DISK_SIZE-1))):"
    for (( i = 0; i < ${#DISK_SEQ[@]}; i++ )); do
        local pos=$(( DISK_SEQ[i] * w / (DISK_SIZE > 1 ? DISK_SIZE - 1 : 1) )) line
        printf -v line '%*s' "$w" ''; line="${line// /.}"
        line="${line:0:pos}*${line:pos+1}"
        printf '   %4s |%s|\n' "${DISK_SEQ[i]}" "${line:0:w+1}"
    done
}

disk_print() {
    local a="$1"
    section "${DISK_ALGOS[a]}  (head = $DISK_HEAD, direction = $( (( DISK_DIR )) && echo up || echo down ))"
    echo "  Seek sequence : ${DISK_SEQ[*]}" | sed 's/ \([0-9]\)/ -> \1/g; s/: ->/:/'
    disk_chart
    local n=${#DISK_REQ[@]}
    echo "  Total head movement : ${C_GREEN}$DISK_MOVE cylinders${C_RESET}"
    echo "  Average seek length : $(calc_ratio "$DISK_MOVE" "$n")"
    log_history "Disk Scheduling" "${DISK_ALGOS[a]}" "head=$DISK_HEAD n=$n movement=$DISK_MOVE"
}

disk_compare() {
    section "Comparison of disk scheduling algorithms"
    local -a M=(); local a max=0 best=0
    for a in 0 1 2 3 4 5; do disk_run "$a"; M[a]=$DISK_MOVE; (( DISK_MOVE > max )) && max=$DISK_MOVE; (( DISK_MOVE < M[best] )) && best=$a; done
    for a in 0 1 2 3 4 5; do printf '  %-7s %5s  %s\n' "${DISK_ALGOS[a]}" "${M[a]}" "${C_CYAN}$(bar "${M[a]}" "$max" 40)${C_RESET}"; done
    success "  Lowest total head movement: ${DISK_ALGOS[best]} (${M[best]} cylinders)"
    log_history "Disk Scheduling" "Compare All" "best=${DISK_ALGOS[best]} movement=${M[best]}"
}

disk_module() {
    banner "Module 7 : Disk Scheduling  [advanced]"
    echo "  Input:  1) Enter manually   2) Textbook sample (head 53, 200 cylinders)"
    if (( $(read_choice "Choose [1-2]: " 1 2) == 1 )); then disk_input; else disk_load_sample; fi
    while true; do
        echo; echo "  Requests: ${DISK_REQ[*]}   head=$DISK_HEAD   cylinders=$DISK_SIZE"
        echo "  1) FCFS  2) SSTF  3) SCAN  4) C-SCAN  5) LOOK  6) C-LOOK  7) Compare ALL  8) Back"
        local c; c=$(read_choice "Select [1-8]: " 1 8)
        case $c in
            8) return ;; 7) disk_compare ;;
            *) disk_run $(( c - 1 )); disk_print $(( c - 1 )) ;;
        esac
        pause
    done
}
