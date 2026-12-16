#!/usr/bin/env bash
# =============================================================================
#  Module 2 - Memory Allocation Techniques
#  First Fit, Best Fit, Worst Fit  (+ advanced: Next Fit, Compare-All,
#  memory-map visualisation and utilisation statistics)
#  A block's remaining capacity B'j stays usable by later processes.
# =============================================================================

MEM_ALGOS=("First Fit" "Best Fit" "Worst Fit" "Next Fit")

mem_load_sample() { MEM_BLOCKS=(100 500 200 300 600); MEM_PROCS=(212 417 112 426); }

mem_input() {
    local m n
    m=$(read_pos_int "Number of memory blocks (1-20): " 20)
    MEM_BLOCKS=($(read_int_list "Enter $m block sizes (KB), space separated: " "$m" 1))
    n=$(read_pos_int "Number of processes (1-20): " 20)
    MEM_PROCS=($(read_int_list "Enter $n process sizes (KB), space separated: " "$n" 1))
}

# mem_allocate algo -> MEM_ALLOC[i] (block index or -1), MEM_REM[j], MEM_REM_BEFORE[i]
mem_allocate() {
    local algo="$1" i j sel last=0
    MEM_REM=("${MEM_BLOCKS[@]}"); MEM_ALLOC=(); MEM_REM_BEFORE=()
    local m=${#MEM_BLOCKS[@]}
    step_begin "${MEM_ALGOS[algo]}"
    for i in "${!MEM_PROCS[@]}"; do
        local s=${MEM_PROCS[i]}; sel=-1
        case $algo in
            0) for (( j = 0; j < m; j++ )); do (( MEM_REM[j] >= s )) && { sel=$j; break; }; done ;;
            1) for (( j = 0; j < m; j++ )); do
                   (( MEM_REM[j] >= s )) && (( sel < 0 || MEM_REM[j] < MEM_REM[sel] )) && sel=$j; done ;;
            2) for (( j = 0; j < m; j++ )); do
                   (( MEM_REM[j] >= s )) && (( sel < 0 || MEM_REM[j] > MEM_REM[sel] )) && sel=$j; done ;;
            3) local k; for (( k = 0; k < m; k++ )); do
                   j=$(( (last + k) % m )); (( MEM_REM[j] >= s )) && { sel=$j; last=$j; break; }; done ;;
        esac
        MEM_ALLOC[i]=$sel
        if step_on; then
            local fits="" b
            for (( b = 0; b < m; b++ )); do (( MEM_REM[b] >= s )) && fits+="B$((b+1))(${MEM_REM[b]}) "; done
            local rule; case $algo in 0) rule="the first block in order that fits";; 1) rule="the smallest block that fits (least waste)";;
                2) rule="the largest block that fits (biggest leftover)";; 3) rule="the first fit, searching from the last placement";; esac
            if (( sel >= 0 )); then step_note "P$((i+1)) needs $s KB. Blocks that fit: ${fits}-> ${MEM_ALGOS[algo]} picks B$((sel+1)), $rule."
            else step_note "P$((i+1)) needs $s KB. No block is large enough, so it stays unallocated."; fi
        fi
        if (( sel >= 0 )); then MEM_REM_BEFORE[i]=${MEM_REM[sel]}; MEM_REM[sel]=$(( MEM_REM[sel] - s ))
        else MEM_REM_BEFORE[i]=-; fi
    done
    step_end
    MEM_FREE_TOTAL=$(sum_list "${MEM_REM[@]}")
    MEM_ALLOCATED=0; MEM_UNALLOC=()
    for i in "${!MEM_PROCS[@]}"; do
        if (( MEM_ALLOC[i] >= 0 )); then MEM_ALLOCATED=$(( MEM_ALLOCATED + 1 )); else MEM_UNALLOC+=("P$((i+1))"); fi
    done
}

mem_print_result() {
    local algo="$1"
    section "${MEM_ALGOS[algo]}"
    local -a W=(5 9 8 14 14)
    table_sep "${W[@]}"; table_row "${W[@]}" -- Proc "Size(KB)" Block "Block avail." "Remaining"; table_sep "${W[@]}"
    local i
    for i in "${!MEM_PROCS[@]}"; do
        local b=${MEM_ALLOC[i]}
        if (( b >= 0 )); then
            table_row "${W[@]}" -- "P$((i+1))" "${MEM_PROCS[i]}" "B$((b+1))" "${MEM_REM_BEFORE[i]} KB" "$(( MEM_REM_BEFORE[i] - MEM_PROCS[i] )) KB"
        else
            table_row "${W[@]}" -- "P$((i+1))" "${MEM_PROCS[i]}" "${C_RED}--${C_RESET}" "Unallocated" "-"
        fi
    done
    table_sep "${W[@]}"
    echo; echo "  Memory map after allocation  (# = used, . = free):"
    local total; total=$(sum_list "${MEM_BLOCKS[@]}")
    local j
    for j in "${!MEM_BLOCKS[@]}"; do
        local used=$(( MEM_BLOCKS[j] - MEM_REM[j] )) w=30 u
        u=$(awk -v a="$used" -v b="${MEM_BLOCKS[j]}" -v w="$w" 'BEGIN{printf "%d", b ? a/b*w + 0.5 : 0}')
        local ub fb; printf -v ub '%*s' "$u" ''; printf -v fb '%*s' $(( w - u )) ''
        printf '   B%-2d %5s KB [%s%s] free %s KB\n' $((j+1)) "${MEM_BLOCKS[j]}" "${C_GREEN}${ub// /#}${C_RESET}" "${fb// /.}" "${MEM_REM[j]}"
    done
    echo
    echo "  Remaining free memory per block : ${MEM_REM[*]}"
    echo "  Total remaining free memory     : ${C_GREEN}${MEM_FREE_TOTAL} KB${C_RESET} of $total KB"
    echo "  Memory utilisation              : $(calc_percent $(( total - MEM_FREE_TOTAL )) "$total")%"
    if (( ${#MEM_UNALLOC[@]} )); then warn "  Unallocated processes            : ${MEM_UNALLOC[*]}"
    else success "  All processes were allocated."; fi
    log_history "Memory Allocation" "${MEM_ALGOS[algo]}" "blocks=${#MEM_BLOCKS[@]} procs=${#MEM_PROCS[@]} allocated=$MEM_ALLOCATED free=${MEM_FREE_TOTAL}KB unalloc=${MEM_UNALLOC[*]:-none}"
}

mem_compare_all() {
    section "Comparison of allocation strategies"
    local -a W=(10 10 16 18)
    table_sep "${W[@]}"; table_row "${W[@]}" -- Strategy Allocated "Free left (KB)" Unallocated; table_sep "${W[@]}"
    local a best=0 bestc=-1
    STEP_SUPPRESS=1
    for a in 0 1 2 3; do
        mem_allocate "$a"
        table_row "${W[@]}" -- "${MEM_ALGOS[a]}" "$MEM_ALLOCATED/${#MEM_PROCS[@]}" "$MEM_FREE_TOTAL" "${MEM_UNALLOC[*]:-none}"
        (( MEM_ALLOCATED > bestc )) && { bestc=$MEM_ALLOCATED; best=$a; }
    done
    table_sep "${W[@]}"
    echo; echo "  ${C_BOLD}Ranking by processes placed${C_RESET} (1 = most placed):"
    local -a rows=(); for a in 0 1 2 3; do mem_allocate "$a"; rows+=("${MEM_ALGOS[a]}|$MEM_ALLOCATED"); done
    STEP_SUPPRESS=0
    rank_print descending "${rows[@]}"; echo
    success "  Most processes placed: ${MEM_ALGOS[best]} ($bestc of ${#MEM_PROCS[@]})"
    log_history "Memory Allocation" "Compare All" "best=${MEM_ALGOS[best]} allocated=$bestc/${#MEM_PROCS[@]}"
}

memory_module() {
    banner "Module 2 : Memory Allocation Techniques"
    echo "  Input:  1) Enter manually   2) Textbook sample (Test Case 2)"
    if (( $(read_choice "Choose [1-2]: " 1 2) == 1 )); then mem_input; else mem_load_sample; fi
    while true; do
        echo; echo "  Blocks (KB): ${MEM_BLOCKS[*]}"; echo "  Processes (KB): ${MEM_PROCS[*]}"; echo
        echo "  1) First Fit   2) Best Fit   3) Worst Fit"
        echo "  4) Next Fit ${C_YELLOW}[advanced]${C_RESET}   5) Compare ALL ${C_YELLOW}[advanced]${C_RESET}   6) Back"
        local c; c=$(read_choice "Select [1-6]: " 1 6)
        case $c in
            6) return ;;
            5) mem_compare_all ;;
            *) mem_allocate $(( c - 1 )); mem_print_result $(( c - 1 )) ;;
        esac
        pause
    done
}
