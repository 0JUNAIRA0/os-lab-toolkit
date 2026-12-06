#!/usr/bin/env bash
# =============================================================================
#  Module 4 - MFT and MVT Memory Management
#  MFT: equal fixed partitions, internal fragmentation.
#  MVT: exact-size contiguous segments with dynamic arrival / release, hole
#       coalescing and external-fragmentation detection.
#  Advanced: MVT placement strategy (first/best/worst fit), memory
#  compaction, ASCII memory map.
# =============================================================================

# ------------------------------------------------------------------ MFT -----
mft_simulate() { # uses MFT_TOTAL MFT_OS MFT_PART MFT_PROCS[]
    MFT_USER=$(( MFT_TOTAL - MFT_OS ))
    MFT_NPART=$(( MFT_USER / MFT_PART ))
    MFT_EXT=$(( MFT_USER % MFT_PART ))
    MFT_IF=0; MFT_ALLOC=(); MFT_REASON=()
    local used=0 i
    for i in "${!MFT_PROCS[@]}"; do
        local s=${MFT_PROCS[i]}
        if (( s > MFT_PART )); then MFT_ALLOC[i]=-1; MFT_REASON[i]="too large for partition"
        elif (( used >= MFT_NPART )); then MFT_ALLOC[i]=-1; MFT_REASON[i]="no free partition"
        else MFT_ALLOC[i]=$used; used=$(( used + 1 )); MFT_IF=$(( MFT_IF + MFT_PART - s )); fi
    done
    MFT_USED=$used
}

mft_print() {
    section "MFT - Multiprogramming with a Fixed number of Tasks"
    echo "  Total memory = $MFT_TOTAL KB, OS = $MFT_OS KB, User memory = $MFT_USER KB"
    echo "  Partition size = $MFT_PART KB  ->  Number of partitions = $MFT_NPART"
    local -a W=(5 9 10 23)
    table_sep "${W[@]}"; table_row "${W[@]}" -- Proc "Size(KB)" Partition "Internal Frag"; table_sep "${W[@]}"
    local i
    for i in "${!MFT_PROCS[@]}"; do
        if (( MFT_ALLOC[i] >= 0 )); then
            table_row "${W[@]}" -- "P$((i+1))" "${MFT_PROCS[i]}" "Part $(( MFT_ALLOC[i] + 1 ))" "$(( MFT_PART - MFT_PROCS[i] )) KB"
        else
            table_row "${W[@]}" -- "P$((i+1))" "${MFT_PROCS[i]}" "--" "${MFT_REASON[i]}"
        fi
    done
    table_sep "${W[@]}"
    echo "  Partitions used                : $MFT_USED / $MFT_NPART"
    echo "  Total Internal Fragmentation   : ${C_YELLOW}$MFT_IF KB${C_RESET}"
    echo "  Unusable leftover (User % Part): $MFT_EXT KB  (external fragmentation)"
    local un=(); for i in "${!MFT_PROCS[@]}"; do (( MFT_ALLOC[i] < 0 )) && un+=("P$((i+1))"); done
    (( ${#un[@]} )) && warn "  Unallocated processes          : ${un[*]}"
    log_history "MFT/MVT" "MFT" "user=${MFT_USER}KB parts=$MFT_NPART used=$MFT_USED IF=${MFT_IF}KB unalloc=${un[*]:-none}"
}

# ------------------------------------------------------------------ MVT -----
# Segment list sorted by address: MVT_START[] MVT_SIZE[] MVT_OWNER[] ("" = hole)
mvt_init() { # mvt_init total os
    MVT_TOTAL=$1; MVT_OS=$2
    MVT_START=("$2"); MVT_SIZE=($(( $1 - $2 ))); MVT_OWNER=("")
    MVT_STRATEGY=${MVT_STRATEGY:-0}
}

mvt_free_stats() { # -> MVT_FREE, MVT_LARGEST, MVT_HOLES
    MVT_FREE=0; MVT_LARGEST=0; MVT_HOLES=0
    local i
    for i in "${!MVT_SIZE[@]}"; do
        [[ -n "${MVT_OWNER[i]}" ]] && continue
        MVT_FREE=$(( MVT_FREE + MVT_SIZE[i] )); MVT_HOLES=$(( MVT_HOLES + 1 ))
        (( MVT_SIZE[i] > MVT_LARGEST )) && MVT_LARGEST=${MVT_SIZE[i]}
    done
}

mvt_allocate() { # name size -> returns 0 ok, 1 no memory, 2 external fragmentation
    local name="$1" s="$2" i sel=-1
    for i in "${!MVT_SIZE[@]}"; do
        [[ -n "${MVT_OWNER[i]}" ]] && continue
        (( MVT_SIZE[i] < s )) && continue
        case $MVT_STRATEGY in
            0) sel=$i; break ;;
            1) (( sel < 0 || MVT_SIZE[i] < MVT_SIZE[sel] )) && sel=$i ;;
            2) (( sel < 0 || MVT_SIZE[i] > MVT_SIZE[sel] )) && sel=$i ;;
        esac
    done
    if (( sel < 0 )); then
        mvt_free_stats
        (( MVT_FREE >= s )) && return 2
        return 1
    fi
    local rest=$(( MVT_SIZE[sel] - s ))
    MVT_OWNER[sel]=$name; MVT_SIZE[sel]=$s
    if (( rest > 0 )); then   # split: insert a new hole after sel
        MVT_START=("${MVT_START[@]:0:sel+1}" $(( MVT_START[sel] + s )) "${MVT_START[@]:sel+1}")
        MVT_SIZE=("${MVT_SIZE[@]:0:sel+1}" "$rest" "${MVT_SIZE[@]:sel+1}")
        MVT_OWNER=("${MVT_OWNER[@]:0:sel+1}" "" "${MVT_OWNER[@]:sel+1}")
    fi
    return 0
}

mvt_release() { # name -> 0 ok, 1 not found ; coalesces neighbouring holes
    local name="$1" i found=0
    for i in "${!MVT_OWNER[@]}"; do [[ "${MVT_OWNER[i]}" == "$name" ]] && { MVT_OWNER[i]=""; found=1; }; done
    (( found )) || return 1
    local -a S=() Z=() O=()
    for i in "${!MVT_SIZE[@]}"; do
        local n=${#S[@]}
        if [[ -z "${MVT_OWNER[i]}" ]] && (( n > 0 )) && [[ -z "${O[n-1]}" ]]; then
            Z[n-1]=$(( Z[n-1] + MVT_SIZE[i] ))
        else S+=("${MVT_START[i]}"); Z+=("${MVT_SIZE[i]}"); O+=("${MVT_OWNER[i]}"); fi
    done
    MVT_START=("${S[@]}"); MVT_SIZE=("${Z[@]}"); MVT_OWNER=("${O[@]}")
    return 0
}

mvt_compact() { # slide all processes down, merge free space into one hole
    local -a S=() Z=() O=(); local addr=$MVT_OS i free=0
    for i in "${!MVT_SIZE[@]}"; do
        if [[ -n "${MVT_OWNER[i]}" ]]; then S+=("$addr"); Z+=("${MVT_SIZE[i]}"); O+=("${MVT_OWNER[i]}"); addr=$(( addr + MVT_SIZE[i] ))
        else free=$(( free + MVT_SIZE[i] )); fi
    done
    (( free > 0 )) && { S+=("$addr"); Z+=("$free"); O+=(""); }
    MVT_START=("${S[@]}"); MVT_SIZE=("${Z[@]}"); MVT_OWNER=("${O[@]}")
}

mvt_show_map() {
    mvt_free_stats
    echo "  Memory map (addresses in KB):"
    local -a W=(12 12 9 12); table_sep "${W[@]}"; table_row "${W[@]}" -- Start End "Size" Contents; table_sep "${W[@]}"
    table_row "${W[@]}" -- 0 "$MVT_OS" "$MVT_OS" "OS"
    local i bar_="" scale
    scale=$(awk -v t="$MVT_TOTAL" 'BEGIN{print t/60}')
    local w; w=$(awk -v s="$MVT_OS" -v k="$scale" 'BEGIN{n=int(s/k+0.5); if(n<1)n=1; print n}'); bar_+="${C_BLUE}$(printf '%*s' "$w" '' | tr ' ' 'O')${C_RESET}"
    for i in "${!MVT_SIZE[@]}"; do
        local own="${MVT_OWNER[i]:-${C_DIM}[ hole ]${C_RESET}}"
        table_row "${W[@]}" -- "${MVT_START[i]}" $(( MVT_START[i] + MVT_SIZE[i] )) "${MVT_SIZE[i]}" "$own"
        w=$(awk -v s="${MVT_SIZE[i]}" -v k="$scale" 'BEGIN{n=int(s/k+0.5); if(n<1)n=1; print n}')
        if [[ -n "${MVT_OWNER[i]}" ]]; then bar_+="${C_GREEN}$(printf '%*s' "$w" '' | tr ' ' '#')${C_RESET}"
        else bar_+="$(printf '%*s' "$w" '' | tr ' ' '.')"; fi
    done
    table_sep "${W[@]}"
    echo "  [$bar_]   O=OS  #=process  .=hole"
    echo "  Free memory: $MVT_FREE KB in $MVT_HOLES hole(s); largest contiguous hole: $MVT_LARGEST KB"
}

mvt_try_alloc_verbose() {
    local name="$1" s="$2" rc=0
    mvt_allocate "$name" "$s" || rc=$?
    case $rc in
        0) success "  $name ($s KB) allocated." ;;
        1) warn "  $name ($s KB) NOT allocated: insufficient total memory (free $MVT_FREE KB)." ;;
        2) alert "  $name ($s KB) NOT allocated: EXTERNAL FRAGMENTATION - $MVT_FREE KB free in total but largest hole is only $MVT_LARGEST KB."
           MVT_EXTFRAG_EVENTS=$(( ${MVT_EXTFRAG_EVENTS:-0} + 1 )) ;;
    esac
    return $rc
}

mvt_session() {
    local strategies=("First Fit" "Best Fit" "Worst Fit")
    section "MVT - Multiprogramming with a Variable number of Tasks"
    echo "  Hole placement strategy: 1) First Fit  2) Best Fit  3) Worst Fit ${C_YELLOW}[advanced]${C_RESET}"
    MVT_STRATEGY=$(( $(read_choice "Choose [1-3]: " 1 3) - 1 ))
    mvt_init "$MFT_TOTAL" "$MFT_OS"; MVT_EXTFRAG_EVENTS=0
    local i
    for i in "${!MFT_PROCS[@]}"; do mvt_try_alloc_verbose "P$((i+1))" "${MFT_PROCS[i]}" || true; done
    local next=$(( ${#MFT_PROCS[@]} + 1 ))
    while true; do
        echo; mvt_show_map; echo
        echo "  1) New process arrives   2) Process completes (release)   3) Compact memory ${C_YELLOW}[adv]${C_RESET}   4) Finish MVT"
        case $(read_choice "Select [1-4]: " 1 4) in
            1) local s; s=$(read_pos_int "  Size of P$next (KB): "); mvt_try_alloc_verbose "P$next" "$s" || true; next=$(( next + 1 )) ;;
            2) _read_line "  Process to release (e.g. P2): "; local nm="${REPLY_LINE^^}"
               if mvt_release "$nm"; then success "  $nm released; adjacent holes coalesced."; else alert "  No such running process: $nm"; fi ;;
            3) mvt_compact; success "  Memory compacted - all free space is now one contiguous hole." ;;
            4) break ;;
        esac
    done
    mvt_free_stats
    local running=0; for i in "${!MVT_OWNER[@]}"; do [[ -n "${MVT_OWNER[i]}" ]] && running=$(( running + 1 )); done
    echo "  Strategy: ${strategies[MVT_STRATEGY]} | running processes: $running | external-fragmentation failures: $MVT_EXTFRAG_EVENTS"
    log_history "MFT/MVT" "MVT (${strategies[MVT_STRATEGY]})" "running=$running free=${MVT_FREE}KB holes=$MVT_HOLES largest=${MVT_LARGEST}KB extFragEvents=$MVT_EXTFRAG_EVENTS"
}

mft_mvt_module() {
    banner "Module 4 : MFT and MVT Memory Management"
    while true; do
        MFT_TOTAL=$(read_pos_int "Total memory size (KB): ")
        MFT_OS=$(read_nonneg_int "Operating System memory (KB): ")
        (( MFT_OS < MFT_TOTAL )) && break
        error "OS memory must be smaller than total memory."
    done
    local n; n=$(read_pos_int "Number of processes (1-20): " 20)
    MFT_PROCS=($(read_int_list "Enter $n process sizes (KB): " "$n" 1))
    while true; do
        echo; echo "  1) MFT (fixed partitions)   2) MVT (variable partitions)   3) Both, side by side   4) Back"
        local c; c=$(read_choice "Select [1-4]: " 1 4)
        case $c in
            4) return ;;
            1|3) MFT_PART=$(read_pos_int "Partition size for MFT (KB): " $(( MFT_TOTAL - MFT_OS )))
                 mft_simulate; mft_print
                 (( c == 3 )) && mvt_session ;;
            2) mvt_session ;;
        esac
        pause
    done
}
