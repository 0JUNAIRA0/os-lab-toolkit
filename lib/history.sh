#!/usr/bin/env bash
# =============================================================================
#  OS Lab Toolkit - lib/history.sh
#  Persistent execution history (logs/history.log) and report export.
#  Log format (pipe separated):
#     YYYY-MM-DD HH:MM:SS | Module | Algorithm | Summary metrics
# =============================================================================

HISTORY_FILE="${HISTORY_FILE:-$BASE_DIR/logs/history.log}"
REPORT_DIR="${REPORT_DIR:-$BASE_DIR/logs/reports}"

log_history() { # log_history "Module" "Algorithm" "summary"
    [[ "${OSLAB_NO_LOG:-0}" == "1" ]] && return 0   # practice mode does not pollute the history
    mkdir -p "$(dirname "$HISTORY_FILE")"
    printf '%s | %-18s | %-22s | %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" "$3" >> "$HISTORY_FILE"
}

history_count() { [[ -f "$HISTORY_FILE" ]] && wc -l < "$HISTORY_FILE" | tr -d ' ' || echo 0; }

show_history() {
    while true; do
        banner "Execution History  (logs/history.log)"
        if [[ ! -s "$HISTORY_FILE" ]]; then
            warn "No simulations have been recorded yet."
        else
            echo "Total records: $(history_count)"
            echo
            echo "  Last 20 records:"
            hr '-' 72
            tail -n 20 "$HISTORY_FILE" | nl -w3 -s'. '
            hr '-' 72
            echo
            echo "  Runs per module:"
            awk -F' \\| ' '{ gsub(/ +$/, "", $2); c[$2]++ } END { for (m in c) printf "    %-20s %d\n", m, c[m] }' "$HISTORY_FILE" | sort
        fi
        echo
        echo "  1) Search / filter history"
        echo "  2) Export history to CSV"
        echo "  3) List saved reports"
        echo "  4) Export a saved report to Markdown"
        echo "  5) Clear history"
        echo "  6) Back to main menu"
        local ch; ch=$(read_choice "Select option [1-6]: " 1 6)
        case $ch in
            1)  local kw; _read_line "Keyword (module/algorithm/date): "; kw="$REPLY_LINE"
                echo; grep -i -- "$kw" "$HISTORY_FILE" 2>/dev/null || warn "No matching records."
                pause ;;
            2)  local out="$BASE_DIR/logs/history_$(date +%Y%m%d_%H%M%S).csv"
                if [[ -s "$HISTORY_FILE" ]]; then
                    { echo "timestamp,module,algorithm,summary"
                      awk -F' \\| ' '{ for (i=1;i<=4;i++){ gsub(/^ +| +$/,"",$i); gsub(/"/,"\"\"",$i) }
                                     printf "\"%s\",\"%s\",\"%s\",\"%s\"\n",$1,$2,$3,$4 }' "$HISTORY_FILE"
                    } > "$out"
                    success "Exported to ${out#$BASE_DIR/}"
                else warn "Nothing to export."; fi
                pause ;;
            3)  if compgen -G "$REPORT_DIR/*.txt" >/dev/null; then
                    ls -1t "$REPORT_DIR" | head -20 | sed 's/^/    /'
                else warn "No saved reports yet."; fi
                pause ;;
            4)  if compgen -G "$REPORT_DIR/*.txt" >/dev/null; then
                    local latest; latest=$(ls -1t "$REPORT_DIR"/*.txt | head -1)
                    echo "  Latest report: ${latest#$BASE_DIR/}"
                    if read_yes_no "Convert it to Markdown? (y/n): "; then
                        local md="${latest%.txt}.md"
                        report_to_markdown "$latest" > "$md"
                        success "Saved ${md#$BASE_DIR/}  (paste it into your lab report or GitHub README)"
                    fi
                else warn "No saved reports yet."; fi
                pause ;;
            5)  if read_yes_no "Really clear all history? (y/n): "; then
                    : > "$HISTORY_FILE"; success "History cleared."
                fi ;;
            6)  return ;;
        esac
    done
}

_OSLAB_RAW_REPORT=""
_OSLAB_OUT_REPORT=""
_OSLAB_TEE_PID=""

_stop_report_tee() {
    if [[ -n "${_OSLAB_SYNC_OUT_FD:-}" ]]; then
        eval "exec ${_OSLAB_SYNC_OUT_FD}>&-" 2>/dev/null || true
        _OSLAB_SYNC_OUT_FD=""
    fi
    if [[ -n "${_OSLAB_SYNC_ACK_FD:-}" ]]; then
        eval "exec ${_OSLAB_SYNC_ACK_FD}<&-" 2>/dev/null || true
        _OSLAB_SYNC_ACK_FD=""
    fi
    if [[ -n "${_OSLAB_TEE_PID:-}" ]]; then
        wait "$_OSLAB_TEE_PID" 2>/dev/null || true
        _OSLAB_TEE_PID=""
    fi
    exec 7>&- 2>/dev/null || true
}

# Strip ANSI escapes from raw module capture into the final report file.
_finalize_report() {
    _stop_report_tee
    local raw="$_OSLAB_RAW_REPORT" file="$_OSLAB_OUT_REPORT"
    _OSLAB_RAW_REPORT=""
    _OSLAB_OUT_REPORT=""
    [[ -n "$raw" && -n "$file" ]] || return 1
    if [[ -s "$raw" ]]; then
        strip_ansi < "$raw" > "$file"
        rm -f "$raw"
        if [[ -s "$file" ]]; then
            echo "${C_DIM}Report saved: ${file#$BASE_DIR/}${C_RESET}"
            return 0
        fi
        rm -f "$file"
    else
        rm -f "$raw"
    fi
    return 1
}

# Run a module function, mirror its stdout into a timestamped report file.
# Uses a coproc with a NUL sync barrier so stdout is always flushed before
# interactive prompts write to stderr.
run_with_report() { # run_with_report slug function
    local slug="$1" fn="$2"
    mkdir -p "$REPORT_DIR"
    local file="$REPORT_DIR/$(date +%Y%m%d_%H%M%S)_${slug}.txt"
    local raw="$REPORT_DIR/.tmp_${slug}_$$.raw"
    _OSLAB_RAW_REPORT="$raw"
    _OSLAB_OUT_REPORT="$file"
    : > "$raw"
    exec 7>&1
    coproc _OSLAB_TEE {
        trap '' INT TERM
        local chunk rc
        while true; do
            IFS= read -r -d '' chunk
            rc=$?
            if [[ -n "$chunk" ]]; then
                printf '%s' "$chunk" >&7
                printf '%s' "$chunk" >> "$raw"
            fi
            if (( rc == 0 )); then
                printf '\n'
            else
                break
            fi
        done
    }
    eval "exec 8>&${_OSLAB_TEE[1]} 9<&${_OSLAB_TEE[0]} ${_OSLAB_TEE[1]}>&- ${_OSLAB_TEE[0]}<&-"
    _OSLAB_SYNC_OUT_FD=8
    _OSLAB_SYNC_ACK_FD=9
    ( export OSLAB_MOD_PID=$BASHPID _OSLAB_SYNC_OUT_FD=8 _OSLAB_SYNC_ACK_FD=9; trap 'exit 0' TERM; "$fn" ) >&8 7>&-
    _finalize_report || true
}

# Convert a saved plain-text report into Markdown:
#  - "+----+" / "| a | b |" tables become Markdown tables
#  - indented Gantt charts and traces go into fenced code blocks
#  - ">> Title" headings become "### Title"
report_to_markdown() { # report_to_markdown file.txt  -> Markdown on stdout
    local f="$1"
    echo "# $(basename "$f" .txt | sed 's/^[0-9]*_[0-9]*_//') report"
    echo
    echo "_Generated by OS Lab Toolkit from \`$(basename "$f")\`_"
    echo
    awk '
    function closeblocks() {
        if (intable) { intable = 0; print "" }
        if (incode)  { print "```"; incode = 0 }
    }
    function trim(x) { gsub(/^ +| +$/, "", x); return x }
    /^[=]{5,}$/ { next }
    /^[-]{5,}$/ { next }
    /^>> /      { closeblocks(); print ""; sub(/^>> /, "### "); print; print ""; next }
    /^\+[-+]+\+$/ { next }                               # table border lines (no indent)
    /^\|.*\|$/ {                                         # table row (no indent)
        if (incode) { print "```"; incode = 0 }
        n = split($0, cell, "|")                          # cell[1] and cell[n] are empty
        row = "|"
        for (i = 2; i < n; i++) row = row " " trim(cell[i]) " |"
        if (!intable) { intable = 1; print row
            sep = "|"; for (i = 2; i < n; i++) sep = sep "---|"; print sep }
        else print row
        next }
    /^  [+|]/ { if (intable) { intable = 0; print "" }
                if (!incode) { print "```"; incode = 1 }
                print; next }
    /^  [0-9]/ && incode { print; closeblocks(); next }  # time axis under a Gantt chart
    /^$/ { closeblocks(); print ""; next }
    { closeblocks(); print $0 "  " }
    END { closeblocks() }
    ' "$f"
}
