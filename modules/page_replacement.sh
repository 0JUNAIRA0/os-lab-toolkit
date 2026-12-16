#!/usr/bin/env bash
# =============================================================================
#  Module 3 - Page Replacement Algorithms
#  FIFO, LRU, Optimal  (+ advanced: Clock / Second-Chance, LFU,
#  Compare-All and Belady's-anomaly analysis over a range of frame counts)
# =============================================================================

PG_ALGOS=("FIFO" "LRU" "Optimal" "Clock (Second Chance)" "LFU")

pg_load_sample() { PG_FRAMES=3; PG_REFS=(7 0 1 2 0 3 0 4 2 3 0 3 2); }

pg_input() {
    PG_FRAMES=$(read_pos_int "Number of page frames (1-10): " 10)
    local k; k=$(read_pos_int "Number of page references (1-50): " 50)
    PG_REFS=($(read_int_list "Enter the $k page references (space separated): " "$k"))
}

# pg_simulate algo frames [quiet]  -> PG_FAULTS, PG_HITS, step trace in PG_TRACE[]
pg_simulate() {
    local algo="$1" f="$2" quiet="${3:-}"
    local -a frames=() refbit=()
    local -A last_used=() freq=() loaded=()
    local ptr=0 step faults=0 hits=0 k=${#PG_REFS[@]}
    PG_TRACE=()
    [[ -n "$quiet" ]] && local STEP_SUPPRESS=1
    step_begin "${PG_ALGOS[algo]} with $f frame(s)"
    local i
    for (( i = 0; i < f; i++ )); do frames[i]=-1; refbit[i]=0; done
    for (( step = 0; step < k; step++ )); do
        local p=${PG_REFS[step]} hit=-1 victim=-1 evicted="-" why=""
        for (( i = 0; i < f; i++ )); do (( frames[i] == p )) && { hit=$i; break; }; done
        if (( hit >= 0 )); then
            hits=$(( hits + 1 )); refbit[hit]=1
            why="page $p is already in a frame, so it is a HIT"
        else
            faults=$(( faults + 1 ))
            for (( i = 0; i < f; i++ )); do (( frames[i] == -1 )) && { victim=$i; break; }; done
            if (( victim < 0 )); then
                case $algo in
                    0) victim=$ptr; why="oldest page in memory (FIFO)"; ptr=$(( (ptr + 1) % f )) ;;
                    1) victim=0; for (( i = 1; i < f; i++ )); do
                           (( last_used[${frames[i]}] < last_used[${frames[victim]}] )) && victim=$i; done
                       why="least recently used (last used at step $(( ${last_used[${frames[victim]}]} + 1 )))" ;;
                    2) local far=-1 j nxt
                       for (( i = 0; i < f; i++ )); do
                           nxt=999999
                           for (( j = step + 1; j < k; j++ )); do (( PG_REFS[j] == frames[i] )) && { nxt=$j; break; }; done
                           (( nxt > far )) && { far=$nxt; victim=$i; }
                       done
                       why="not needed again for the longest time" ;;
                    3) while (( refbit[ptr] == 1 )); do refbit[ptr]=0; ptr=$(( (ptr + 1) % f )); done
                       victim=$ptr; why="reference bit was 0 when the clock hand reached it"; ptr=$(( (ptr + 1) % f )) ;;
                    4) victim=0; for (( i = 1; i < f; i++ )); do
                           local pf=${frames[i]} pv=${frames[victim]}
                           if (( freq[$pf] < freq[$pv] || (freq[$pf] == freq[$pv] && loaded[$pf] < loaded[$pv]) )); then victim=$i; fi
                       done
                       why="lowest use count (${freq[${frames[victim]}]})" ;;
                esac
                evicted=${frames[victim]}
                unset "freq[$evicted]"
                why="FAULT: page $p is not in memory; evict page $evicted ($why)"
            else
                why="FAULT: page $p is not in memory; a frame is still empty, so no eviction is needed"
                (( algo == 0 || algo == 3 )) && ptr=$(( (victim + 1) % f ))
            fi
            frames[victim]=$p; refbit[victim]=1; loaded[$p]=$step; freq[$p]=0
        fi
        last_used[$p]=$step; freq[$p]=$(( ${freq[$p]:-0} + 1 ))
        step_note "Reference $(( step + 1 )) = page $p: $why."
        if [[ -z "$quiet" ]]; then
            local fs="" x
            for x in "${frames[@]}"; do if (( x < 0 )); then fs+="  -"; else fs+=$(printf '%3s' "$x"); fi; done
            PG_TRACE+=("$step|$p|$fs|$([[ $hit -ge 0 ]] && echo HIT || echo FAULT)|$evicted")
        fi
    done
    PG_FAULTS=$faults; PG_HITS=$hits
    step_end
}

pg_print_result() {
    local algo="$1" k=${#PG_REFS[@]}
    section "${PG_ALGOS[algo]}  (frames = $PG_FRAMES)"
    local fw=$(( PG_FRAMES * 3 + 1 )); (( fw < 7 )) && fw=7
    local -a W=(4 4 "$fw" 6 7)
    table_sep "${W[@]}"; table_row "${W[@]}" -- Step Ref Frames Status Evicted; table_sep "${W[@]}"
    local row
    for row in "${PG_TRACE[@]}"; do
        IFS='|' read -r s p fs st ev <<< "$row"
        local stc; [[ $st == HIT ]] && stc="${C_GREEN}HIT${C_RESET}   " || stc="${C_RED}FAULT${C_RESET} "
        printf '| %-4s | %-4s | %-*s | %s | %-7s |\n' "$((s+1))" "$p" "$fw" "$fs" "$stc" "$ev"
    done
    table_sep "${W[@]}"
    local fr hr_; fr=$(calc_ratio "$PG_FAULTS" "$k"); hr_=$(calc_ratio "$PG_HITS" "$k")
    echo "  Total references (k) : $k"
    if formulas_on; then
        echo "  Page Faults (F)      : ${C_RED}$PG_FAULTS${C_RESET}   Fault Ratio = F/k = $PG_FAULTS/$k = $fr"
        echo "  Page Hits   (H)      : ${C_GREEN}$PG_HITS${C_RESET}   Hit Ratio   = H/k = $PG_HITS/$k = $hr_"
    else
        echo "  Page Faults (F)      : ${C_RED}$PG_FAULTS${C_RESET}   Fault Ratio = $fr"
        echo "  Page Hits   (H)      : ${C_GREEN}$PG_HITS${C_RESET}   Hit Ratio   = $hr_"
    fi
    log_history "Page Replacement" "${PG_ALGOS[algo]}" "frames=$PG_FRAMES k=$k faults=$PG_FAULTS hits=$PG_HITS faultRatio=$fr"
}

pg_compare_all() {
    local k=${#PG_REFS[@]} a
    section "Comparison (frames = $PG_FRAMES, k = $k)"
    local -a W=(22 7 7 11 9)
    table_sep "${W[@]}"; table_row "${W[@]}" -- Algorithm Faults Hits "Fault ratio" "Hit ratio"; table_sep "${W[@]}"
    local best=0 bf=999999
    for a in 0 1 2 3 4; do
        pg_simulate "$a" "$PG_FRAMES" quiet
        table_row "${W[@]}" -- "${PG_ALGOS[a]}" "$PG_FAULTS" "$PG_HITS" "$(calc_ratio "$PG_FAULTS" "$k")" "$(calc_ratio "$PG_HITS" "$k")"
        if (( a != 2 && PG_FAULTS < bf )); then bf=$PG_FAULTS; best=$a; fi
    done
    table_sep "${W[@]}"
    echo; echo "  ${C_BOLD}Ranking by page faults${C_RESET} (1 = fewest):"
    local -a rows=(); for a in 0 1 2 3 4; do pg_simulate "$a" "$PG_FRAMES" quiet; rows+=("${PG_ALGOS[a]}|$PG_FAULTS"); done
    rank_print ascending "${rows[@]}"; echo
    echo "  Optimal is the theoretical lower bound. Best practical algorithm here: ${C_GREEN}${PG_ALGOS[best]}${C_RESET}"
    log_history "Page Replacement" "Compare All" "frames=$PG_FRAMES best-practical=${PG_ALGOS[best]} faults=$bf"
}

pg_belady() {
    local maxf=$(( PG_FRAMES + 3 )) f a anomaly=""
    section "Page faults vs. number of frames  (Belady's anomaly check)"
    local -a W=(7 6 6 8 7 5)
    table_sep "${W[@]}"; table_row "${W[@]}" -- Frames FIFO LRU Optimal Clock LFU; table_sep "${W[@]}"
    local prev_fifo=-1
    for (( f = 1; f <= maxf; f++ )); do
        local -a r=()
        for a in 0 1 2 3 4; do pg_simulate "$a" "$f" quiet; r+=("$PG_FAULTS"); done
        table_row "${W[@]}" -- "$f" "${r[@]}"
        (( prev_fifo >= 0 && r[0] > prev_fifo )) && anomaly+=" $((f-1))->$f"
        prev_fifo=${r[0]}
    done
    table_sep "${W[@]}"
    if [[ -n $anomaly ]]; then warn "  Belady's anomaly detected for FIFO when frames grow:$anomaly"
    else success "  No Belady's anomaly for FIFO in this range (try 1 2 3 4 1 2 5 1 2 3 4 5)."; fi
    log_history "Page Replacement" "Belady Analysis" "frames=1..$maxf anomaly=${anomaly:-none}"
}

page_module() {
    banner "Module 3 : Page Replacement Algorithms"
    echo "  Input:  1) Enter manually   2) Textbook sample (Test Case 3)"
    if (( $(read_choice "Choose [1-2]: " 1 2) == 1 )); then pg_input; else pg_load_sample; fi
    while true; do
        echo; echo "  Frames: $PG_FRAMES   Reference string: ${PG_REFS[*]}"; echo
        echo "  1) FIFO   2) LRU   3) Optimal"
        echo "  4) Clock / Second Chance ${C_YELLOW}[adv]${C_RESET}  5) LFU ${C_YELLOW}[adv]${C_RESET}"
        echo "  6) Compare ALL ${C_YELLOW}[adv]${C_RESET}  7) Belady's anomaly analysis ${C_YELLOW}[adv]${C_RESET}  8) Back"
        local c; c=$(read_choice "Select [1-8]: " 1 8)
        case $c in
            8) return ;;
            7) pg_belady ;;
            6) pg_compare_all ;;
            *) pg_simulate $(( c - 1 )) "$PG_FRAMES"; pg_print_result $(( c - 1 )) ;;
        esac
        pause
    done
}
