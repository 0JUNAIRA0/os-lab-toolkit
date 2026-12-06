# User Guide

## Starting
```bash
./main.sh              # interactive
./main.sh --module 1   # open CPU Scheduling directly
./main.sh --no-color   # plain text (good for copying into the lab report)
```
Every module first asks for the **input method**. You can enter values manually, generate random values (CPU only) or load the **textbook sample** from Chapter 4 of the report. After that, pick algorithms from the module's sub-menu as many times as you like.

## Input formats
| Prompt | Example | Notes |
|---|---|---|
| Single number | `4` | Letters, negative numbers and empty input are rejected and you are asked again |
| List of numbers | `100 500 200 300 600` | Separate with spaces or commas. The count must match |
| RAG allocation edge | `R1 P1` | resource → process (single instance) |
| RAG request edge | `P1 R2` | process → resource |
| Semaphore operations | `P1:P P2:P P1:V` | `P` = wait, `V` = signal (`wait`/`signal` also work) |
| Producer–Consumer | `P P C P C` | `P` = produce, `C` = consume, `R` = random sequence |
| MVT release | `P2` | name of a running process |

## Menu walkthrough
1. **CPU Scheduling**: shows the workload table, then runs one algorithm (Gantt chart, CT/TAT/WT/RT table, averages, utilisation) or option 7, *Compare ALL*.
2. **Memory Allocation**: shows the allocation table, a memory bar for each block, the remaining free memory and the unallocated processes.
3. **Page Replacement**: prints frame contents after every reference. Option 7 runs the Belady's anomaly analysis.
4. **MFT/MVT**: enter total memory, OS size and process sizes. MFT asks for a partition size. MVT opens an interactive loop: *new process*, *release*, *compact*, *finish*.
5. **Deadlock**: enter a RAG yourself or load the deadlock or safe sample. Option 4 opens Banker's Algorithm (safety check, resource request, multi-instance detection).
6. **Semaphores**: binary or counting P/V, Producer–Consumer, or Dining Philosophers.
7. **Execution History**: last 20 runs, search, CSV export, saved reports, clear.
8. **About Project**: course and team details (edit `config/project.conf`).
9. **Exit**.
10. **Disk Scheduling**: six algorithms plus a comparison.
11. **Self-test**: runs the 53 verification checks.
12. **Toggle colours**.

## Where results go
* `logs/history.log`: one line per simulation
* `logs/reports/YYYYMMDD_HHMMSS_<module>.txt`: full text of each module session
* `logs/history_*.csv`: history exports
