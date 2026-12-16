#!/usr/bin/env bash
# =============================================================================
#  OS Lab Toolkit - lib/utils.sh
#  Shared helpers: colours, banners, validated input, awk maths, tables, Gantt.
# =============================================================================

# ---------------------------------------------------------------- colours ----
setup_colors() {
    if [[ "${OSLAB_COLOR:-1}" == "1" && -z "${NO_COLOR:-}" && ( -t 1 || "${OSLAB_FORCE_COLOR:-0}" == "1" ) ]]; then
        C_RESET=$'\e[0m'; C_BOLD=$'\e[1m'; C_DIM=$'\e[2m'
        C_RED=$'\e[31m'; C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'
        C_BLUE=$'\e[34m'; C_MAGENTA=$'\e[35m'; C_CYAN=$'\e[36m'
    else
        C_RESET=""; C_BOLD=""; C_DIM=""; C_RED=""; C_GREEN=""
        C_YELLOW=""; C_BLUE=""; C_MAGENTA=""; C_CYAN=""
    fi
}
setup_colors

# ------------------------------------------------------------- messages -----
info()    { printf '%s\n' "${C_CYAN}$*${C_RESET}"; }
success() { printf '%s\n' "${C_GREEN}$*${C_RESET}"; }
warn()    { printf '%s\n' "${C_YELLOW}$*${C_RESET}"; }
error()   { _report_sync; printf '%s\n' "${C_RED}$*${C_RESET}" >&2; }
alert()   { printf '%s\n' "${C_RED}${C_BOLD}$*${C_RESET}"; }   # result shown on stdout (kept in reports)

hr() { # hr [char] [width]
    local ch="${1:--}" w="${2:-72}" line
    printf -v line '%*s' "$w" ''
    printf '%s\n' "${line// /$ch}"
}

banner() { # banner "Title"
    local title="$1" w=72 pad
    pad=$(( (w - ${#title}) / 2 )); (( pad < 0 )) && pad=0
    echo
    printf '%s' "$C_BLUE"; hr '=' "$w"
    printf '%*s%s%s\n' "$pad" '' "$C_BOLD" "$title"
    printf '%s' "$C_RESET$C_BLUE"; hr '=' "$w"; printf '%s' "$C_RESET"
}

section() { echo; printf '%s\n' "${C_BOLD}${C_MAGENTA}>> $*${C_RESET}"; }

# --------------------------------------------------------- input reading ----
# All prompts go to stderr so that  value=$(read_xxx ...)  captures only the
# value. If stdin hits EOF (e.g. piped input ran out) we exit cleanly instead
# of looping forever.
# On EOF (Ctrl-D or exhausted piped input) the whole program is ended: every
# shell between this one and main.sh is terminated so no menu loop spins.
_oslab_abort() {
    echo >&2
    local p=$BASHPID pids=()
    if [[ -n "${OSLAB_ROOT_PID:-}" ]]; then
        while [[ -n "$p" && "$p" != "$OSLAB_ROOT_PID" && "$p" -gt 1 ]]; do
            pids+=("$p"); p=$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' ')
        done
        kill -TERM "$OSLAB_ROOT_PID" 2>/dev/null          # main.sh exits via its trap
        if [[ -n "${OSLAB_MOD_PID:-}" && "$OSLAB_MOD_PID" != "$BASHPID" ]]; then
            kill -TERM "$OSLAB_MOD_PID" 2>/dev/null
        fi
        (( ${#pids[@]} > 1 )) && kill -KILL "${pids[@]:1}" 2>/dev/null   # intermediate module shells
    fi
    exit 0
}

# Flush buffered report-pipe stdout before writing interactive prompts to stderr.
_report_sync() {
    if [[ -n "${_OSLAB_SYNC_OUT_FD:-}" && -n "${_OSLAB_SYNC_ACK_FD:-}" ]]; then
        printf '\0' >&"$_OSLAB_SYNC_OUT_FD" 2>/dev/null || return 0
        local _ack
        IFS= read -r -t 2 -u "$_OSLAB_SYNC_ACK_FD" _ack 2>/dev/null || true
    fi
}

_read_line() { # _read_line "prompt" -> sets REPLY_LINE
    _report_sync
    REPLY_LINE=""
    if [[ -t 0 ]]; then
        read -rep "$1" REPLY_LINE || _oslab_abort
    else
        printf '%s' "$1" >&2
        IFS= read -r REPLY_LINE || _oslab_abort
        printf '%s\n' "$REPLY_LINE" >&2
    fi
    REPLY_LINE="${REPLY_LINE#"${REPLY_LINE%%[![:space:]]*}"}"   # ltrim
    REPLY_LINE="${REPLY_LINE%"${REPLY_LINE##*[![:space:]]}"}"   # rtrim
}

# Validate non-negative integer input (0, 1, 2, ...)
read_nonneg_int() {
    local prompt="$1" max="${2:-}"
    while true; do
        _read_line "$prompt"
        if [[ "$REPLY_LINE" =~ ^[0-9]+$ ]]; then
            local v=$((10#$REPLY_LINE))
            if [[ -n "$max" ]] && (( v > max )); then
                error "Value must be <= $max."; continue
            fi
            echo "$v"; return 0
        fi
        error "Invalid input. Please enter a non-negative integer."
    done
}

# Validate positive integer input (1, 2, ...) with optional max
read_pos_int() {
    local prompt="$1" max="${2:-}"
    while true; do
        _read_line "$prompt"
        if [[ "$REPLY_LINE" =~ ^[0-9]+$ ]] && (( 10#$REPLY_LINE > 0 )); then
            local v=$((10#$REPLY_LINE))
            if [[ -n "$max" ]] && (( v > max )); then
                error "Value must be between 1 and $max."; continue
            fi
            echo "$v"; return 0
        fi
        error "Invalid input. Please enter a positive integer (> 0)."
    done
}

# Read exactly N non-negative integers on one line, e.g. "7 0 1 2"
# Usage: read_int_list "prompt" N  -> prints space-separated list
read_int_list() {
    local prompt="$1" n="$2" min="${3:-0}"
    while true; do
        _read_line "$prompt"
        local -a parts; read -ra parts <<< "${REPLY_LINE//,/ }"
        local ok=1 p
        for p in "${parts[@]}"; do
            [[ "$p" =~ ^[0-9]+$ ]] && (( 10#$p >= min )) || { ok=0; break; }
        done
        if (( ok )) && { [[ "$n" == "*" ]] && (( ${#parts[@]} > 0 )) || (( ${#parts[@]} == n )); }; then
            local out=() x
            for x in "${parts[@]}"; do out+=( $((10#$x)) ); done
            echo "${out[*]}"; return 0
        fi
        if [[ "$n" == "*" ]]; then
            error "Enter one or more integers (>= $min), separated by spaces."
        else
            error "Enter exactly $n integers (>= $min), separated by spaces."
        fi
    done
}

read_choice() { # read_choice "prompt" min max
    local prompt="$1" lo="$2" hi="$3"
    while true; do
        _read_line "$prompt"
        if [[ "$REPLY_LINE" =~ ^[0-9]+$ ]] && (( 10#$REPLY_LINE >= lo && 10#$REPLY_LINE <= hi )); then
            echo $((10#$REPLY_LINE)); return 0
        fi
        error "Invalid choice. Enter a number from $lo to $hi."
    done
}

read_yes_no() { # returns 0 for yes
    local prompt="$1"
    while true; do
        _read_line "$prompt"
        case "${REPLY_LINE,,}" in
            y|yes) return 0 ;;
            n|no)  return 1 ;;
        esac
        error "Please answer y or n."
    done
}

pause() {
    [[ "${OSLAB_NO_PAUSE:-0}" == "1" ]] && return 0
    _report_sync
    if [[ -t 0 ]]; then
        read -rsp "${C_DIM}Press Enter to continue...${C_RESET}" _ || true; echo
    else
        IFS= read -r _ || true
    fi
}

# -------------------------------------------------------- awk arithmetic ----
# Compute two-decimal floating-point ratio using awk (no bc dependency)
calc_ratio() {
    awk -v num="$1" -v den="$2" 'BEGIN { printf "%.2f", (den == 0 ? 0 : num / den) }'
}
calc_percent() {
    awk -v num="$1" -v den="$2" 'BEGIN { printf "%.2f", (den == 0 ? 0 : 100 * num / den) }'
}
sum_list() { local s=0 x; for x in "$@"; do s=$((s + x)); done; echo "$s"; }

# ----------------------------------------------------------------- tables ----
# table_row W1 W2 ... -- val1 val2 ...   (prints "| v1 | v2 |" with padding)
table_row() {
    local -a widths=() vals=()
    while [[ "$1" != "--" ]]; do widths+=("$1"); shift; done; shift
    vals=("$@")
    local i line="|"
    for i in "${!widths[@]}"; do
        line+=$(printf ' %-*s |' "${widths[i]}" "${vals[i]:-}")
    done
    printf '%s\n' "$line"
}
table_sep() {
    local line="+" w seg
    for w in "$@"; do printf -v seg '%*s' $((w + 2)) ''; line+="${seg// /-}+"; done
    printf '%s\n' "$line"
}

# ------------------------------------------------------------ Gantt chart ----
# Callers fill G_LABEL[], G_START[], G_END[] and call draw_gantt.
gantt_reset() { G_LABEL=(); G_START=(); G_END=(); }
gantt_add() { # gantt_add label start end  (merges with previous identical slice)
    local n=${#G_LABEL[@]}
    if (( n > 0 )) && [[ "${G_LABEL[n-1]}" == "$1" ]] && (( G_END[n-1] == $2 )); then
        G_END[n-1]=$3
    else
        G_LABEL+=("$1"); G_START+=("$2"); G_END+=("$3")
    fi
}

draw_gantt() {
    local n=${#G_LABEL[@]} maxw="${COLUMNS_LIMIT:-76}"
    (( n == 0 )) && { echo "(empty timeline)"; return; }
    local -a W=()
    local i
    for (( i = 0; i < n; i++ )); do
        local d=$(( G_END[i] - G_START[i] )) lw=$(( ${#G_LABEL[i]} + 2 ))
        local w=$(( d * 2 )); (( w < lw )) && w=$lw; (( w < 4 )) && w=4; (( w > 14 )) && w=14
        local tl=${#G_END[i]}; (( w < tl + 1 )) && w=$(( tl + 1 ))
        W[i]=$w
    done
    local start=0
    while (( start < n )); do
        local width=1 end=$start
        while (( end < n && width + W[end] + 1 <= maxw )); do
            width=$(( width + W[end] + 1 )); end=$(( end + 1 ))
        done
        (( end == start )) && end=$(( start + 1 ))
        local top="+" mid="|" bot="" seg lab
        for (( i = start; i < end; i++ )); do
            printf -v seg '%*s' "${W[i]}" ''; top+="${seg// /-}+"
            local L=${G_LABEL[i]} lpad rpad
            lpad=$(( (W[i] - ${#L}) / 2 )); rpad=$(( W[i] - ${#L} - lpad ))
            if [[ "$L" == "IDLE" ]]; then lab="${C_DIM}${L}${C_RESET}"; else lab="${C_BOLD}${L}${C_RESET}"; fi
            mid+="$(printf '%*s' "$lpad" '')${lab}$(printf '%*s' "$rpad" '')|"
            printf -v seg '%-*s' $(( W[i] + 1 )) "${G_START[i]}"; bot+="$seg"
        done
        bot+="${G_END[end-1]}"
        printf '  %s\n  %s\n  %s\n  %s\n' "$top" "$mid" "$top" "$bot"
        start=$end
    done
}

# Horizontal bar used by comparison charts:  bar value max width
bar() {
    local v="$1" max="$2" w="${3:-30}" len s
    len=$(awk -v v="$v" -v m="$max" -v w="$w" 'BEGIN{ if (m <= 0) m = 1; printf "%d", (v/m)*w + 0.5 }')
    printf -v s '%*s' "$len" ''
    printf '%s' "${s// /#}"
}

strip_ansi() { sed -E $'s/\x1b\\[[0-9;]*[A-Za-z]//g'; }

# ============================================================================
#  Learning helpers (v2.1): step mode, worked formulas, ranking
# ============================================================================
STEP_MODE="${STEP_MODE:-0}"          # 1 = pause after every decision and explain it
STEP_SUPPRESS=0                      # set to 1 by Compare-All / quiet runs
SHOW_FORMULAS="${OSLAB_FORMULAS:-1}" # 1 = print worked formulas with real numbers

step_on() { [[ "$STEP_MODE" == "1" && "$STEP_SUPPRESS" != "1" ]]; }

step_begin() { # step_begin "title"
    step_on || return 0
    echo; printf '%s\n' "${C_BOLD}${C_YELLOW}[STEP MODE] $1${C_RESET}"
    echo "  ${C_DIM}Press Enter for the next step, or type q then Enter to skip to the result.${C_RESET}"
}

# step_note "explanation": prints one decision with its reason, then waits.
step_note() {
    step_on || return 0
    printf '  %s\n' "${C_YELLOW}»${C_RESET} $*"
    [[ "${OSLAB_NO_PAUSE:-0}" == "1" ]] && return 0
    _report_sync
    local ans=""
    if [[ -t 0 ]]; then IFS= read -rs -p "    ${C_DIM}[Enter = next, q = skip]${C_RESET} " ans || ans=q; echo
    else IFS= read -r ans || ans=q; fi
    [[ "${ans,,}" == "q" ]] && { STEP_MODE=0; echo "  ${C_DIM}(step mode skipped for this run)${C_RESET}"; STEP_MODE_RESTORE=1; }
    return 0
}

# Call after a single-algorithm run so a 'q' only skips that one run.
step_end() { if [[ "${STEP_MODE_RESTORE:-0}" == "1" ]]; then STEP_MODE=1; STEP_MODE_RESTORE=0; fi; }

formulas_on() { [[ "$SHOW_FORMULAS" == "1" ]]; }

# Print "1. name (value)" lines sorted by numeric value.
# Usage: rank_print ascending|descending  "name|value" ...
rank_print() {
    local dir="$1"; shift
    local sortflag="-n"; [[ $dir == descending ]] && sortflag="-nr"
    printf '%s\n' "$@" | awk -F'|' '{ printf "%s|%s\n", $2, $1 }' | sort $sortflag -s -k1,1 -t'|' |
        awk -F'|' '{ printf "    %d. %-26s %s\n", NR, $2, $1 }'
}

# Toggle for the learning settings menu
learning_settings() {
    while true; do
        banner "Learning Settings"
        echo "  1) Step mode      : $( [[ $STEP_MODE == 1 ]] && echo "${C_GREEN}ON${C_RESET}" || echo "${C_RED}OFF${C_RESET}" )   (explain every decision, press Enter to advance)"
        echo "  2) Worked formulas: $( [[ $SHOW_FORMULAS == 1 ]] && echo "${C_GREEN}ON${C_RESET}" || echo "${C_RED}OFF${C_RESET}" )   (show formulas with real numbers)"
        echo "  3) Back"
        case $(read_choice "Select [1-3]: " 1 3) in
            1) STEP_MODE=$(( 1 - STEP_MODE )) ;;
            2) SHOW_FORMULAS=$(( 1 - SHOW_FORMULAS )) ;;
            3) return ;;
        esac
    done
}
