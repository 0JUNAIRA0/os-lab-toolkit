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
    mkdir -p "$(dirname "$HISTORY_FILE")"
    printf '%s | %-18s | %-22s | %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" "$3" >> "$HISTORY_FILE"
}

history_count() { [[ -f "$HISTORY_FILE" ]] && wc -l < "$HISTORY_FILE" || echo 0; }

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
        echo "  4) Clear history"
        echo "  5) Back to main menu"
        local ch; ch=$(read_choice "Select option [1-5]: " 1 5)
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
            4)  if read_yes_no "Really clear all history? (y/n): "; then
                    : > "$HISTORY_FILE"; success "History cleared."
                fi ;;
            5)  return ;;
        esac
    done
}

# Run a module function, mirror its stdout into a timestamped report file.
run_with_report() { # run_with_report slug function
    local slug="$1" fn="$2"
    mkdir -p "$REPORT_DIR"
    local file="$REPORT_DIR/$(date +%Y%m%d_%H%M%S)_${slug}.txt"
    ( trap - TERM; "$fn" ) | tee >(strip_ansi > "$file")
    sleep 0.05
    if [[ -s "$file" ]]; then
        echo "${C_DIM}Report saved: ${file#$BASE_DIR/}${C_RESET}"
    else
        rm -f "$file"
    fi
}
