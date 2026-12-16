#!/usr/bin/env bash
# =============================================================================
#  Module 1 - CPU Scheduling Algorithms
#  FCFS, SJF (non-preemptive), Priority (non-preemptive), Round Robin
#  Advanced: SRTF (preemptive SJF), Preemptive Priority, Compare-All,
#            response time / throughput / CPU utilisation, random workloads.
# =============================================================================

# Workload globals: CPU_N, CPU_PID[], CPU_AT[], CPU_BT[], CPU_PR[], CPU_Q
# Result globals:   CPU_CT[], CPU_RT_FIRST[] (first time on CPU), Gantt arrays

CPU_ALGOS=("FCFS" "SJF (Non-preemptive)" "Priority (Non-preemptive)" "Round Robin"
           "SRTF (Preemptive SJF)" "Priority (Preemptive)")

cpu_load_sample() { # textbook dataset from the report (Test Case 1)
    CPU_N=4; CPU_PID=(P1 P2 P3 P4); CPU_AT=(0 0 0 0); CPU_BT=(5 3 8 6)
    CPU_PR=(2 1 4 3); CPU_Q=3
}

cpu_load_random() {
    local n="$1" i
    CPU_N=$n; CPU_PID=(); CPU_AT=(); CPU_BT=(); CPU_PR=()
    for (( i = 0; i < n; i++ )); do
        CPU_PID+=("P$((i + 1))"); CPU_AT+=($(( RANDOM % (2 * n) )))
        CPU_BT+=($(( RANDOM % 9 + 1 ))); CPU_PR+=($(( RANDOM % 5 + 1 )))
    done
    CPU_Q=$(( RANDOM % 3 + 2 ))
}

cpu_input_manual() {
    CPU_N=$(read_pos_int "Number of processes (1-20): " 20)
    CPU_PID=(); CPU_AT=(); CPU_BT=(); CPU_PR=()
    local i
    for (( i = 0; i < CPU_N; i++ )); do
        local p="P$((i + 1))"
        echo "${C_BOLD}-- Process $p --${C_RESET}" >&2
        CPU_PID+=("$p")
        CPU_AT+=("$(read_nonneg_int "   Arrival Time  (AT): ")")
        CPU_BT+=("$(read_pos_int    "   Burst Time    (BT): ")")
        CPU_PR+=("$(read_nonneg_int "   Priority (lower = higher): ")")
    done
    CPU_Q=$(read_pos_int "Time Quantum for Round Robin (Q): ")
}

# ------------------------------------------------------------ algorithms ----
_cpu_init_run() {
    gantt_reset; CPU_CT=(); CPU_RT_FIRST=(); CPU_DONE=(); CPU_REM=()
    local i; for (( i = 0; i < CPU_N; i++ )); do
        CPU_DONE[i]=0; CPU_REM[i]=${CPU_BT[i]}; CPU_RT_FIRST[i]=-1
    done
}
_cpu_next_arrival() { # earliest AT among unfinished processes
    local i m=-1
    for (( i = 0; i < CPU_N; i++ )); do
        (( CPU_DONE[i] )) && continue
        (( m < 0 || CPU_AT[i] < m )) && m=${CPU_AT[i]}
    done
    echo "$m"
}

cpu_fcfs() {
    _cpu_init_run
    local order i j t=0
    # stable order by (AT, index)
    order=$(for (( i = 0; i < CPU_N; i++ )); do echo "${CPU_AT[i]} $i"; done | sort -n -k1,1 -k2,2 | awk '{print $2}')
    for i in $order; do
        (( t < CPU_AT[i] )) && { gantt_add IDLE "$t" "${CPU_AT[i]}"; t=${CPU_AT[i]}; }
        step_note "t=$t: ${CPU_PID[i]} is next in arrival order (AT=${CPU_AT[i]}), so it runs for its whole burst BT=${CPU_BT[i]} and finishes at t=$(( t + CPU_BT[i] ))."
        CPU_RT_FIRST[i]=$t
        gantt_add "${CPU_PID[i]}" "$t" $(( t + CPU_BT[i] ))
        t=$(( t + CPU_BT[i] )); CPU_CT[i]=$t; CPU_DONE[i]=1
    done
}

# Non-preemptive selection: key = BT (SJF) or PR (priority)
_cpu_nonpreemptive() {
    local mode="$1"; _cpu_init_run
    local t=0 done=0 i best
    while (( done < CPU_N )); do
        best=-1
        for (( i = 0; i < CPU_N; i++ )); do
            (( CPU_DONE[i] || CPU_AT[i] > t )) && continue
            if (( best < 0 )); then best=$i; continue; fi
            local ki kb
            if [[ $mode == sjf ]]; then ki=${CPU_BT[i]}; kb=${CPU_BT[best]}; else ki=${CPU_PR[i]}; kb=${CPU_PR[best]}; fi
            if (( ki < kb || (ki == kb && CPU_AT[i] < CPU_AT[best]) )); then best=$i; fi
        done
        if (( best < 0 )); then
            local na; na=$(_cpu_next_arrival); gantt_add IDLE "$t" "$na"; t=$na; continue
        fi
        if step_on; then
            local rl="" k kk; [[ $mode == sjf ]] && kk="burst" || kk="priority"
            for (( k = 0; k < CPU_N; k++ )); do
                (( CPU_DONE[k] || CPU_AT[k] > t )) && continue
                if [[ $mode == sjf ]]; then rl+="${CPU_PID[k]}(BT=${CPU_BT[k]}) "; else rl+="${CPU_PID[k]}(PR=${CPU_PR[k]}) "; fi
            done
            step_note "t=$t: ready queue = $rl-> ${CPU_PID[best]} wins (smallest $kk; ties go to the earlier arrival). It runs to completion at t=$(( t + CPU_BT[best] ))."
        fi
        CPU_RT_FIRST[best]=$t
        gantt_add "${CPU_PID[best]}" "$t" $(( t + CPU_BT[best] ))
        t=$(( t + CPU_BT[best] )); CPU_CT[best]=$t; CPU_DONE[best]=1; done=$(( done + 1 ))
    done
}
cpu_sjf()      { _cpu_nonpreemptive sjf; }
cpu_priority() { _cpu_nonpreemptive pri; }

# Preemptive, unit-time stepping: key = remaining time (SRTF) or priority
_cpu_preemptive() {
    local mode="$1"; _cpu_init_run
    local t=0 done=0 i best last=-1
    while (( done < CPU_N )); do
        best=-1
        for (( i = 0; i < CPU_N; i++ )); do
            (( CPU_DONE[i] || CPU_AT[i] > t )) && continue
            if (( best < 0 )); then best=$i; continue; fi
            local ki kb
            if [[ $mode == srtf ]]; then ki=${CPU_REM[i]}; kb=${CPU_REM[best]}; else ki=${CPU_PR[i]}; kb=${CPU_PR[best]}; fi
            if (( ki < kb || (ki == kb && CPU_AT[i] < CPU_AT[best]) )); then best=$i; fi
        done
        if (( best < 0 )); then
            local na; na=$(_cpu_next_arrival); gantt_add IDLE "$t" "$na"; t=$na; continue
        fi
        (( CPU_RT_FIRST[best] < 0 )) && CPU_RT_FIRST[best]=$t
        if (( best != last )); then
            if [[ $mode == srtf ]]; then
                step_note "t=$t: CPU goes to ${CPU_PID[best]} (remaining time ${CPU_REM[best]} is the smallest among arrived processes)$( (( last >= 0 )) && echo " - preempting ${CPU_PID[last]}" )."
            else
                step_note "t=$t: CPU goes to ${CPU_PID[best]} (priority ${CPU_PR[best]} is the best among arrived processes)$( (( last >= 0 )) && echo " - preempting ${CPU_PID[last]}" )."
            fi
            last=$best
        fi
        gantt_add "${CPU_PID[best]}" "$t" $(( t + 1 ))
        t=$(( t + 1 )); CPU_REM[best]=$(( CPU_REM[best] - 1 ))
        if (( CPU_REM[best] == 0 )); then CPU_CT[best]=$t; CPU_DONE[best]=1; done=$(( done + 1 )); fi
    done
}
cpu_srtf()          { _cpu_preemptive srtf; }
cpu_priority_pre()  { _cpu_preemptive pri; }

cpu_rr() {
    _cpu_init_run
    local -a queue=() added=()
    local t=0 done=0 i
    local order; order=$(for (( i = 0; i < CPU_N; i++ )); do echo "${CPU_AT[i]} $i"; done | sort -n -k1,1 -k2,2 | awk '{print $2}')
    local -a ORD=($order)
    _rr_enqueue_arrivals() { local k; for k in "${ORD[@]}"; do
        if (( !added[k] && CPU_AT[k] <= t )); then queue+=("$k"); added[k]=1; fi; done; }
    for (( i = 0; i < CPU_N; i++ )); do added[i]=0; done
    _rr_enqueue_arrivals
    while (( done < CPU_N )); do
        if (( ${#queue[@]} == 0 )); then
            local na; na=$(_cpu_next_arrival); gantt_add IDLE "$t" "$na"; t=$na
            _rr_enqueue_arrivals; continue
        fi
        local cur=${queue[0]}; queue=("${queue[@]:1}")
        (( CPU_RT_FIRST[cur] < 0 )) && CPU_RT_FIRST[cur]=$t
        local run=$(( CPU_REM[cur] < CPU_Q ? CPU_REM[cur] : CPU_Q ))
        gantt_add "${CPU_PID[cur]}" "$t" $(( t + run ))
        local t0=$t
        t=$(( t + run )); CPU_REM[cur]=$(( CPU_REM[cur] - run ))
        _rr_enqueue_arrivals                     # new arrivals go before the preempted one
        if step_on; then
            local why="uses its full quantum Q=$CPU_Q and goes to the back of the queue (remaining ${CPU_REM[cur]})"
            (( CPU_REM[cur] == 0 )) && why="needs only $run unit(s) and finishes at t=$t"
            local qs="" k; for k in "${queue[@]}" ; do qs+="${CPU_PID[k]} "; done
            (( CPU_REM[cur] > 0 )) && qs+="${CPU_PID[cur]} "
            step_note "t=$t0..$t: ${CPU_PID[cur]} runs, then $why. Queue now: [${qs% }]"
        fi
        if (( CPU_REM[cur] > 0 )); then queue+=("$cur")
        else CPU_CT[cur]=$t; CPU_DONE[cur]=1; done=$(( done + 1 )); fi
    done
}

cpu_run_algo() { # index 0..5
    step_begin "${CPU_ALGOS[$1]}"
    case "$1" in
        0) cpu_fcfs ;; 1) cpu_sjf ;; 2) cpu_priority ;; 3) cpu_rr ;;
        4) cpu_srtf ;; 5) cpu_priority_pre ;;
    esac
    step_end
    # metrics
    local i tat=0 wt=0 rt=0 busy=0 maxct=0 minat=-1
    CPU_TAT=(); CPU_WT=(); CPU_RESP=()
    for (( i = 0; i < CPU_N; i++ )); do
        CPU_TAT[i]=$(( CPU_CT[i] - CPU_AT[i] ))
        CPU_WT[i]=$(( CPU_TAT[i] - CPU_BT[i] ))
        CPU_RESP[i]=$(( CPU_RT_FIRST[i] - CPU_AT[i] ))
        tat=$(( tat + CPU_TAT[i] )); wt=$(( wt + CPU_WT[i] )); rt=$(( rt + CPU_RESP[i] ))
        busy=$(( busy + CPU_BT[i] )); (( CPU_CT[i] > maxct )) && maxct=${CPU_CT[i]}
        (( minat < 0 || CPU_AT[i] < minat )) && minat=${CPU_AT[i]}
    done
    CPU_AVG_TAT=$(calc_ratio "$tat" "$CPU_N"); CPU_AVG_WT=$(calc_ratio "$wt" "$CPU_N")
    CPU_AVG_RT=$(calc_ratio "$rt" "$CPU_N")
    CPU_MAKESPAN=$(( maxct - minat ))
    CPU_UTIL=$(calc_percent "$busy" "$CPU_MAKESPAN")
    CPU_THROUGHPUT=$(awk -v n="$CPU_N" -v s="$CPU_MAKESPAN" 'BEGIN{printf "%.3f", s ? n/s : 0}')
    CPU_SWITCHES=0
    for (( i = 1; i < ${#G_LABEL[@]}; i++ )); do
        [[ "${G_LABEL[i]}" != IDLE && "${G_LABEL[i-1]}" != IDLE ]] && CPU_SWITCHES=$(( CPU_SWITCHES + 1 ))
    done
}

cpu_print_result() { # algo index
    local a="$1" title="${CPU_ALGOS[$1]}"
    [[ $a == 3 ]] && title+=" (Q = $CPU_Q)"
    section "$title"
    echo "Gantt Chart:"; draw_gantt; echo
    local -a W=(5 4 4 4 5 5 5)
    (( a == 2 || a == 5 )) && W=(5 4 4 4 4 5 5 5 5)
    table_sep "${W[@]}"
    if (( a == 2 || a == 5 )); then table_row "${W[@]}" -- Proc AT BT PR CT TAT WT RT
    else table_row "${W[@]}" -- Proc AT BT CT TAT WT RT; fi
    table_sep "${W[@]}"
    local i
    for (( i = 0; i < CPU_N; i++ )); do
        if (( a == 2 || a == 5 )); then
            table_row "${W[@]}" -- "${CPU_PID[i]}" "${CPU_AT[i]}" "${CPU_BT[i]}" "${CPU_PR[i]}" "${CPU_CT[i]}" "${CPU_TAT[i]}" "${CPU_WT[i]}" "${CPU_RESP[i]}"
        else
            table_row "${W[@]}" -- "${CPU_PID[i]}" "${CPU_AT[i]}" "${CPU_BT[i]}" "${CPU_CT[i]}" "${CPU_TAT[i]}" "${CPU_WT[i]}" "${CPU_RESP[i]}"
        fi
    done
    table_sep "${W[@]}"
    echo "  Average Turnaround Time : ${C_GREEN}${CPU_AVG_TAT}${C_RESET}"
    echo "  Average Waiting Time    : ${C_GREEN}${CPU_AVG_WT}${C_RESET}"
    echo "  Average Response Time   : ${CPU_AVG_RT}"
    echo "  CPU Utilisation         : ${CPU_UTIL}%   Throughput: ${CPU_THROUGHPUT} proc/unit   Context switches: ${CPU_SWITCHES}"
    if formulas_on; then
        echo; echo "  ${C_BOLD}Worked formulas${C_RESET}  (TAT = CT - AT,  WT = TAT - BT,  RT = first start - AT)"
        for (( i = 0; i < CPU_N; i++ )); do
            printf '    %-3s TAT = %s - %s = %s    WT = %s - %s = %s    RT = %s - %s = %s\n' "${CPU_PID[i]}" \
                "${CPU_CT[i]}" "${CPU_AT[i]}" "${CPU_TAT[i]}" "${CPU_TAT[i]}" "${CPU_BT[i]}" "${CPU_WT[i]}" \
                "${CPU_RT_FIRST[i]}" "${CPU_AT[i]}" "${CPU_RESP[i]}"
        done
        local sw="" st="" sep=""
        for (( i = 0; i < CPU_N; i++ )); do sw+="$sep${CPU_WT[i]}"; st+="$sep${CPU_TAT[i]}"; sep="+"; done
        echo "    Avg TAT = ($st) / $CPU_N = $CPU_AVG_TAT"
        echo "    Avg WT  = ($sw) / $CPU_N = $CPU_AVG_WT"
    fi
    log_history "CPU Scheduling" "${CPU_ALGOS[$a]}" "n=$CPU_N avgTAT=$CPU_AVG_TAT avgWT=$CPU_AVG_WT avgRT=$CPU_AVG_RT$( (( a == 3 )) && echo " Q=$CPU_Q")"
}

cpu_compare_all() {
    local -a TATS=() WTS=() RTS=()
    local a
    STEP_SUPPRESS=1
    for a in 0 1 2 3 4 5; do
        cpu_run_algo "$a"; TATS[a]=$CPU_AVG_TAT; WTS[a]=$CPU_AVG_WT; RTS[a]=$CPU_AVG_RT
    done
    STEP_SUPPRESS=0
    section "Comparison of all algorithms on the same workload (RR Q = $CPU_Q)"
    local -a W=(26 8 8 8)
    table_sep "${W[@]}"; table_row "${W[@]}" -- "Algorithm" "Avg TAT" "Avg WT" "Avg RT"; table_sep "${W[@]}"
    for a in 0 1 2 3 4 5; do table_row "${W[@]}" -- "${CPU_ALGOS[a]}" "${TATS[a]}" "${WTS[a]}" "${RTS[a]}"; done
    table_sep "${W[@]}"
    local best=0 maxwt=0
    for a in 1 2 3 4 5; do awk -v x="${WTS[a]}" -v y="${WTS[best]}" 'BEGIN{exit !(x<y)}' && best=$a; done
    for a in 0 1 2 3 4 5; do awk -v x="${WTS[a]}" -v y="$maxwt" 'BEGIN{exit !(x>y)}' && maxwt=${WTS[a]}; done
    echo; echo "  Average Waiting Time chart:"
    for a in 0 1 2 3 4 5; do printf '  %-26s %6s %s\n' "${CPU_ALGOS[a]}" "${WTS[a]}" "${C_CYAN}$(bar "${WTS[a]}" "$maxwt" 30)${C_RESET}"; done
    echo; echo "  ${C_BOLD}Ranking by average waiting time${C_RESET} (1 = best):"
    local -a rows=(); for a in 0 1 2 3 4 5; do rows+=("${CPU_ALGOS[a]}|${WTS[a]}"); done
    rank_print ascending "${rows[@]}"
    echo; success "  Best (lowest average waiting time): ${CPU_ALGOS[best]}"
    log_history "CPU Scheduling" "Compare All" "n=$CPU_N best=${CPU_ALGOS[best]} avgWT=${WTS[best]}"
}

cpu_show_workload() {
    section "Workload"
    local -a W=(5 4 4 4); table_sep "${W[@]}"; table_row "${W[@]}" -- Proc AT BT PR; table_sep "${W[@]}"
    local i; for (( i = 0; i < CPU_N; i++ )); do table_row "${W[@]}" -- "${CPU_PID[i]}" "${CPU_AT[i]}" "${CPU_BT[i]}" "${CPU_PR[i]}"; done
    table_sep "${W[@]}"; echo "  Round Robin quantum Q = $CPU_Q"
}

cpu_module() {
    banner "Module 1 : CPU Scheduling Algorithms"
    echo "  Workload input:  1) Enter manually   2) Random workload   3) Textbook sample (Test Case 1)"
    case $(read_choice "Choose [1-3]: " 1 3) in
        1) cpu_input_manual ;;
        2) cpu_load_random "$(read_pos_int "How many processes (1-15)? " 15)" ;;
        3) cpu_load_sample ;;
    esac
    while true; do
        cpu_show_workload
        echo
        echo "  1) FCFS                       5) SRTF - Preemptive SJF      ${C_YELLOW}[advanced]${C_RESET}"
        echo "  2) SJF (Non-preemptive)       6) Priority (Preemptive)      ${C_YELLOW}[advanced]${C_RESET}"
        echo "  3) Priority (Non-preemptive)  7) Compare ALL algorithms     ${C_YELLOW}[advanced]${C_RESET}"
        echo "  4) Round Robin                8) Back to main menu"
        local c; c=$(read_choice "Select algorithm [1-8]: " 1 8)
        case $c in
            8) return ;;
            7) cpu_compare_all ;;
            *) cpu_run_algo $(( c - 1 )); cpu_print_result $(( c - 1 )) ;;
        esac
        pause
    done
}
