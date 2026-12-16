#!/usr/bin/env bash
# =============================================================================
#  OS Lab Toolkit - Main Application Controller (main.sh)
#  Interactive menu, input router, module dispatcher and session control.
#
#  Usage:  ./main.sh                 interactive menu
#          ./main.sh --module N      jump straight into menu option N (1-14)
#          ./main.sh --test          run benchmark verification suite
#          ./main.sh --step          step mode: explain every decision
#          ./main.sh --no-formulas   hide the worked formulas
#          ./main.sh --seed N        repeatable random workloads / practice
#          ./main.sh --to-markdown F convert a saved report F (.txt) to Markdown
#          ./main.sh --no-color      disable ANSI colours
#          ./main.sh --help | --version
# =============================================================================

if [[ -z "${BASH_VERSINFO:-}" ]] || (( BASH_VERSINFO[0] < 4 )); then
    echo "OS Lab Toolkit requires GNU Bash 4.0 or newer (associative arrays)." >&2
    echo "macOS ships Bash 3.2. Install a newer one with:  brew install bash" >&2
    echo "Or run the toolkit in Docker:  docker build -t os-lab-toolkit . && docker run -it --rm os-lab-toolkit" >&2
    exit 1
fi

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export BASE_DIR

# ---------------------------------------------------------------- options ---
START_MODULE=""; SEED=""; MD_FILE=""; STEP_MODE="${STEP_MODE:-0}"
while (( $# )); do
    case "$1" in
        --no-color) export OSLAB_COLOR=0 ;;
        --module|-m) START_MODULE="${2:-}"; shift ;;
        --test|-t) exec bash "$BASE_DIR/tests/run_tests.sh" ;;
        --step|-s) STEP_MODE=1 ;;
        --no-formulas) export OSLAB_FORMULAS=0 ;;
        --seed) [[ "${2:-}" =~ ^[0-9]+$ ]] || { echo "--seed expects a number" >&2; exit 2; }
                SEED="$2"; shift ;;
        --to-markdown) MD_FILE="${2:-}"; shift ;;
        --version|-v) source "$BASE_DIR/config/project.conf"; echo "$APP_NAME v$APP_VERSION"; exit 0 ;;
        --help|-h) sed -n '3,14p' "$0" | sed 's/^#  \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $1 (try --help)" >&2; exit 2 ;;
    esac
    shift
done

# ----------------------------------------------------------------- loading --
source "$BASE_DIR/config/project.conf"
source "$BASE_DIR/lib/utils.sh"
source "$BASE_DIR/lib/history.sh"
for m in cpu_scheduling memory_allocation page_replacement mft_mvt deadlock semaphore disk_scheduling practice; do
    source "$BASE_DIR/modules/$m.sh" || { echo "Failed to load module $m" >&2; exit 1; }
done
mkdir -p "$BASE_DIR/logs"
[[ -n "$SEED" ]] && RANDOM=$SEED
if [[ -n "$MD_FILE" ]]; then
    [[ -f "$MD_FILE" ]] || { echo "File not found: $MD_FILE" >&2; exit 2; }
    report_to_markdown "$MD_FILE"; exit 0
fi

export OSLAB_ROOT_PID=$$
trap '_finalize_report >&2 || true; echo "${C_DIM}[input ended - session closed]${C_RESET}" >&2; exit 0' TERM
trap '_finalize_report || true; echo; echo "${C_YELLOW}Interrupted - returning cleanly. Goodbye!${C_RESET}"; exit 130' INT

about_project() {
    banner "About Project"
    cat <<EOF
  ${C_BOLD}$APP_NAME${C_RESET}  version $APP_VERSION
  A unified, terminal-based Operating System Algorithm Simulator in GNU Bash.

  University : $UNIVERSITY
  Department : $DEPARTMENT
  Semester   : $SEMESTER
  Course     : $COURSE_TITLE ($COURSE_CODE), Section $SECTION
  Teacher    : $TEACHER

  Group members:
    1. $MEMBER1_NAME ($MEMBER1_ID)
       $MEMBER1_ROLE
    2. $MEMBER2_NAME ($MEMBER2_ID)
       $MEMBER2_ROLE

  System     : $(uname -sr 2>/dev/null)  |  GNU Bash $BASH_VERSION
  Modules    : CPU Scheduling, Memory Allocation, Page Replacement, MFT/MVT,
               Deadlock (RAG + Banker's), Semaphores, Disk Scheduling,
               Practice Mode (quiz)
  History    : logs/history.log ($(history_count) records)
  Reports    : logs/reports/  (every module run is saved as a text report)
EOF
    pause
}

main_menu() {
    banner "$APP_NAME v$APP_VERSION  -  Operating System Algorithm Simulator"
    cat <<EOF
   1) CPU Scheduling Algorithms        6) Semaphore Simulation
   2) Memory Allocation Techniques     7) Execution History
   3) Page Replacement Algorithms      8) About Project
   4) MFT and MVT Memory Management    9) Exit
   5) Deadlock Detection
  ${C_YELLOW}-- Advanced --------------------------------------------------------${C_RESET}
  10) Disk Scheduling (FCFS/SSTF/SCAN/C-SCAN/LOOK/C-LOOK)
  11) Run benchmark verification (self-test against report test cases)
  12) Toggle colours (currently $( [[ -n $C_RESET ]] && echo ON || echo OFF ))
  ${C_YELLOW}-- Learn --------------------------------------------------------------${C_RESET}
  13) Practice mode: quiz yourself on random problems
  14) Learning settings (step mode: $( [[ $STEP_MODE == 1 ]] && echo ON || echo OFF ), formulas: $( [[ $SHOW_FORMULAS == 1 ]] && echo ON || echo OFF ))
EOF
}

dispatch() {
    case "$1" in
        1) run_with_report cpu cpu_module ;;
        2) run_with_report memory memory_module ;;
        3) run_with_report paging page_module ;;
        4) run_with_report mft_mvt mft_mvt_module ;;
        5) run_with_report deadlock deadlock_module ;;
        6) run_with_report semaphore semaphore_module ;;
        7) show_history ;;
        8) about_project ;;
        9) echo; success "Thank you for using $APP_NAME. Goodbye!"; exit 0 ;;
        10) run_with_report disk disk_module ;;
        11) bash "$BASE_DIR/tests/run_tests.sh"; pause ;;
        12) if [[ -n $C_RESET ]]; then OSLAB_COLOR=0; else OSLAB_COLOR=1; fi; setup_colors ;;
        13) run_with_report practice practice_module ;;
        14) learning_settings ;;
    esac
}

if [[ -n "$START_MODULE" ]]; then
    [[ "$START_MODULE" =~ ^([1-9]|1[0-4])$ ]] || { echo "--module expects 1-14" >&2; exit 2; }
    dispatch "$START_MODULE"
fi
while true; do
    main_menu
    dispatch "$(read_choice "Enter your choice [1-14]: " 1 14)"
done
