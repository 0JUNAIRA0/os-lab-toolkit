# Architecture

This document explains how OS Lab Toolkit is organised internally and why each design decision was made.

## 1. Layered design

```mermaid
flowchart LR
    subgraph Controller
        A[main.sh]
    end
    subgraph Modules
        B1[cpu_scheduling]:::m
        B2[memory_allocation]:::m
        B3[page_replacement]:::m
        B4[mft_mvt]:::m
        B5[deadlock]:::m
        B6[semaphore]:::m
        B7[disk_scheduling]:::m
    end
    subgraph Utilities
        C1[utils.sh]
        C2[history.sh]
    end
    subgraph Storage
        D1[(history.log)]
        D2[(reports/)]
        D3[(project.conf)]
    end
    A --> Modules
    Modules --> C1
    Modules --> C2
    C2 --> D1
    C2 --> D2
    A --> D3
    classDef m fill:#e8f7ef,stroke:#00a86b
```

| Layer | Files | Responsibility |
|---|---|---|
| 1. Controller | `main.sh` | Checks the Bash version, parses CLI flags, `source`s every library and module, draws the menu, validates the choice, dispatches, handles exit/Ctrl-C/EOF |
| 2. Modules | `modules/*.sh` | One file per OS topic. Each exposes a `*_module` entry function (its sub-menu) plus pure algorithm functions that the test suite can call directly |
| 3. Utilities | `lib/utils.sh`, `lib/history.sh` | Input validation, floating-point helpers, table and Gantt rendering, colours, history logging, report capture |
| 4. Storage | `logs/`, `config/`, `tests/` | Persistent history, saved reports, project metadata, verification data |

### Separation of algorithm and presentation

Every module splits its work into three kinds of functions:

```mermaid
flowchart LR
    I["input functions<br/>cpu_input_manual<br/>cpu_load_sample<br/>cpu_load_random"] --> G[(global arrays<br/>CPU_AT, CPU_BT …)]
    G --> A["algorithm functions<br/>cpu_fcfs, cpu_rr …<br/>(no I/O)"]
    A --> R[(result arrays<br/>CPU_CT, G_LABEL …)]
    R --> P["print functions<br/>cpu_print_result<br/>cpu_compare_all"]
    R --> T["tests/run_tests.sh<br/>asserts on arrays"]
```

Algorithm functions never read input or print output. That has two benefits:
* **Compare All** can run every algorithm on the same workload one after another, with no extra code.
* The **test suite** can `source` a module and check the result arrays without going through the menu.

## 2. Shared utilities (`lib/utils.sh`)

| Function | Purpose |
|---|---|
| `read_nonneg_int`, `read_pos_int` | Regex-validated (`^[0-9]+$`) integer prompts with optional upper bound; re-prompt on bad input |
| `read_int_list "prompt" N` | Reads exactly *N* integers on one line (comma or space separated) |
| `read_choice`, `read_yes_no` | Menu choice in a range / y-n question |
| `calc_ratio`, `calc_percent` | Two-decimal division with `awk` (Bash has integer arithmetic only, so `bc` is not needed) |
| `table_sep`, `table_row` | Aligned ASCII tables from a list of column widths |
| `gantt_add`, `draw_gantt` | Builds a timeline (merging adjacent identical slices) and draws it, wrapping to the terminal width |
| `bar` | Horizontal bar for comparison charts |
| `setup_colors` | ANSI colours only when stdout is a TTY and `NO_COLOR` is not set |

### Prompt and EOF handling

Prompts are written to **stderr**, so `value=$(read_pos_int …)` captures only the number.
When input ends (Ctrl-D, or a piped script runs out of lines), `_oslab_abort` stops the whole process chain up to `main.sh`. A menu loop can therefore never spin forever on empty input. This matters for automated demos and tests.

## 3. History and reports (`lib/history.sh`)

```
2026-12-06 20:15:26 | CPU Scheduling     | Round Robin            | n=4 avgTAT=15.50 avgWT=10.00 avgRT=4.50 Q=3
```

* `log_history module algorithm summary` appends one pipe-separated line to `logs/history.log`.
* `run_with_report slug fn` runs a module with its stdout copied (`tee`) to `logs/reports/<timestamp>_<slug>.txt`, with colour codes stripped.
* Menu 7 shows the last 20 records and a per-module count. From there you can search, export to CSV or clear the history.

## 4. Algorithm internals

### CPU scheduling
* **Non-preemptive** (FCFS, SJF, Priority): an event loop jumps from one completion to the next. When nothing is ready, an `IDLE` slice runs until the next arrival.
* **Preemptive** (SRTF, Priority-P): the loop advances one time unit at a time. `gantt_add` merges consecutive units of the same process into one bar.
* **Round Robin**: an indexed array is the FIFO ready queue. After each slice, processes that arrived during it are queued **before** the preempted process is re-queued. This is the standard textbook convention.
* Ties are broken by arrival time, then by input order.

### Page replacement
| Algorithm | Data structure |
|---|---|
| FIFO | circular pointer `ptr = (ptr+1) % f` |
| LRU | `declare -A last_used[page]=step` |
| Optimal | scans forward for each resident page's next use and evicts the farthest one (or one never used again) |
| Clock | reference-bit array plus a rotating hand |
| LFU | `declare -A freq[page]`; ties go to the page that was loaded earliest |

### MVT segment list
Memory is kept as three parallel arrays sorted by address: `MVT_START[]`, `MVT_SIZE[]`, `MVT_OWNER[]` (an empty owner means a hole).
* **Allocate**: pick a hole (first, best or worst fit) and split it.
* **Release**: mark the segment as a hole, then make one pass to **coalesce** neighbouring holes.
* **External fragmentation**: if no hole fits but `Σ holes ≥ request`, the toolkit reports external fragmentation.
* **Compaction**: slide every process down next to the OS area and leave a single hole at the top.

### Deadlock: three-state DFS
```mermaid
stateDiagram-v2
    [*] --> UNVISITED
    UNVISITED --> VISITING: enter node
    VISITING --> VISITED: all edges explored
    VISITING --> CYCLE: edge to a VISITING node (back edge)
```
The graph is `declare -A RAG_ADJ` (node → space-separated neighbours). A back edge means there is a cycle. The path is rebuilt from `RAG_PARENT`. With single-instance resources, a cycle is both necessary and sufficient for deadlock.

### Banker's Algorithm
`Need = Max − Allocation`. The safety check repeatedly finds a process with `Need ≤ Work`, then sets `Work += Allocation`. A request is granted only if it is within Need and Available, **and** the state after granting it is still safe. Otherwise the change is rolled back.

### Semaphores
* `P`: if `S > 0`, decrement S; otherwise add the caller to the blocked queue.
* `V`: if someone is waiting, wake the head of the queue; otherwise increment S (a binary semaphore stays capped at 1).
* Producer–Consumer uses `mutex`, `empty` and `full`. A blocked producer or consumer is woken by the matching `signal`. The invariant `empty + full = N` is checked after every event.

### Disk scheduling
The requests are split into `lower` and `upper` relative to the head. Each algorithm then builds its service order from those two sorted lists, for example SCAN (up) = `upper`, the last cylinder, then reversed `lower`.

## 5. Testing strategy

`tests/run_tests.sh` creates a temporary log folder, `source`s every module and runs three groups of checks:
1. **Unit checks**: call algorithm functions and compare the result arrays with hand-computed answers.
2. **End-to-end checks**: pipe scripted input into `main.sh` and grep its output.
3. **Robustness checks**: invalid input re-prompts, and running out of input ends the program cleanly.

## 6. Extending the toolkit

1. Create `modules/new_topic.sh` with algorithm functions and a `new_topic_module` menu function.
2. Add it to the `source` loop in `main.sh` and add a menu option in `main_menu` / `dispatch`.
3. Call `log_history` after each run, and add checks to `tests/run_tests.sh`.

## Learning layer (v2.1)

* **Step mode** is implemented in `lib/utils.sh` with `step_begin`, `step_note` and `step_end`. Algorithms call `step_note` at each decision. `step_note` does nothing unless `STEP_MODE=1` and `STEP_SUPPRESS` is not 1. Compare All and quiet runs set `STEP_SUPPRESS=1`, so only single runs pause. A `q` answer turns step mode off for that run only (`step_end` restores it).
* **Worked formulas** are printed by `cpu_print_result` and `pg_print_result` when `SHOW_FORMULAS=1`.
* **Practice mode** (`modules/practice.sh`) generates a random problem, runs the same algorithm functions the menus use, and compares the student's answer with the result (numeric tolerance 0.01). `OSLAB_NO_LOG=1` stops `log_history` from recording practice runs. `--seed N` assigns `RANDOM=N` so problems repeat.
* **Rankings** use `rank_print` in `lib/utils.sh`: it sorts `name|value` pairs and prints a numbered list.
* **Markdown export** is `report_to_markdown` in `lib/history.sh`, an awk state machine that turns `|` rows into Markdown tables, indented Gantt lines into fenced code blocks and `>> Title` into `### Title`.
