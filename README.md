<div align="center">

# 🖥️ OS Lab Toolkit

**A unified, menu-driven Operating System Algorithm Simulator written in pure GNU Bash**

![Bash](https://img.shields.io/badge/GNU%20Bash-4.0%2B-4EAA25?logo=gnubash&logoColor=white)
![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20Ubuntu-E95420?logo=ubuntu&logoColor=white)
![Tests](https://img.shields.io/badge/tests-81%2F81%20passing-brightgreen)
![CI](https://github.com/0JUNAIRA0/os-lab-toolkit/actions/workflows/test.yml/badge.svg)
![Dependencies](https://img.shields.io/badge/dependencies-bash%20%2B%20awk%20only-blue)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

*CSE 402 – Operating System Lab · Green University of Bangladesh · Fall 2026*

[Features](#-features) · [Quick start](#-quick-start) · [Architecture](#-architecture) · [Modules](#-modules) · [Verification](#-verification) · [Docs](#-documentation)

</div>

---

## 📖 Overview

Students usually learn Operating System algorithms by tracing them with pen and paper. That is slow and easy to get wrong, and comparing algorithms means doing the same arithmetic again and again.
**OS Lab Toolkit** puts the core OS lab experiments into **one interactive terminal application**:

| # | Module | What it simulates |
|---|--------|-------------------|
| 1 | **CPU Scheduling** | FCFS, SJF, Priority, Round Robin, SRTF, Preemptive Priority |
| 2 | **Memory Allocation** | First Fit, Best Fit, Worst Fit, Next Fit |
| 3 | **Page Replacement** | FIFO, LRU, Optimal, Clock (Second Chance), LFU |
| 4 | **MFT & MVT** | Fixed and variable partitioning, fragmentation, compaction |
| 5 | **Deadlock** | Resource Allocation Graph cycle detection (DFS), Banker's Algorithm |
| 6 | **Semaphores** | Binary and counting P/V, Producer–Consumer, Dining Philosophers |
| 7 | **Disk Scheduling** | FCFS, SSTF, SCAN, C-SCAN, LOOK, C-LOOK |
| 8 | **Practice Mode** | Random questions with automatic checking (menu 13) |

You enter your own workload or load a textbook sample. The toolkit validates every input and prints **formatted tables, ASCII Gantt charts, memory maps, DFS traces and comparison bar charts** right in the terminal.

## ✨ Features

- **30 algorithms** across 7 modules, all in one 12-option menu
- **ASCII Gantt charts** that mark idle gaps and wrap long timelines automatically
- **Compare All** mode in every module runs every algorithm on the same workload and picks the best one
- **Detailed metrics**: CT, TAT, WT, response time, CPU utilisation, throughput, context switches, hit/fault ratios, internal/external fragmentation, seek distance
- **Step-by-step traces**: frame contents after every page reference, the DFS state of every node, semaphore queue after every P/V
- **Belady's anomaly analyser**: counts page faults while the number of frames grows
- **Interactive MVT**: processes arrive and finish, holes coalesce, external fragmentation is detected and memory can be compacted
- **Execution history** in `logs/history.log`, with search and CSV export
- **Automatic reports**: each module session is saved as a text file in `logs/reports/`
- **Robust input**: regex-validated prompts reject letters, negative numbers and empty input, and Ctrl-D exits cleanly
- **Step mode** (`--step`): the toolkit pauses after every decision and explains why, e.g. "P2 wins (smallest burst)"
- **Worked formulas** with your real numbers, e.g. `WT = TAT - BT = 14 - 5 = 9`
- **Practice mode**: random exam-style questions (CPU, paging, memory, deadlock). It checks your answer and shows the full worked solution
- **Ranked summaries** at the end of every Compare All run
- **Markdown export** of any saved report (`--to-markdown`) for lab reports and GitHub
- **Built-in self-test**: 81 checks against hand-computed textbook answers
- **No dependencies**: only Bash 4+, coreutils and `awk` (no `bc`, no compiler, no GUI)

## 🎓 Learning features

| Feature | How to use it | What students get |
|---|---|---|
| **Step mode** | `./main.sh --step` or menu 14 | Every scheduling pick, page eviction and block choice is explained in words. Type `q` to skip to the result |
| **Worked formulas** | on by default | See the arithmetic behind each table, so you can check your own hand calculation |
| **Practice mode** | menu 13 | A random problem, your answer, instant checking and a full worked solution. Practice runs are not added to the history log |
| **Compare All ranking** | any module, Compare All | "1. SJF 6.25, 2. SRTF 6.25 ..." so the best algorithm is obvious |
| **Markdown export** | menu 7, option 4, or `--to-markdown` | Paste results straight into a report or README |

Example of step mode (SJF):

```
[STEP MODE] SJF (Non-preemptive)
  » t=0: ready queue = P1(BT=5) P2(BT=3) P3(BT=8) P4(BT=6) -> P2 wins (smallest burst; ties go to the earlier arrival). It runs to completion at t=3.
  » t=3: ready queue = P1(BT=5) P3(BT=8) P4(BT=6) -> P1 wins ...
```

## 🚀 Quick start

```bash
git clone https://github.com/0JUNAIRA0/os-lab-toolkit.git
cd os-lab-toolkit
chmod +x main.sh demo.sh tests/run_tests.sh
./main.sh
```

**No Linux?** Run it in Docker, or open the repo in GitHub Codespaces (a dev container is included):

```bash
docker build -t os-lab-toolkit .
docker run -it --rm os-lab-toolkit          # add --test or --step if you like
```

macOS ships Bash 3.2. Install a current Bash with `brew install bash` and run `$(brew --prefix)/bin/bash ./main.sh`.

| Command | Purpose |
|---------|---------|
| `./main.sh` | Start the interactive menu |
| `./main.sh --module 3` | Jump straight to menu option 3 |
| `./main.sh --test` | Run the 81-check verification suite |
| `./main.sh --step` | Step mode: explain every decision, press Enter to advance |
| `./main.sh --seed 7` | Repeatable random workloads and practice questions |
| `./main.sh --no-formulas` | Hide the worked formulas |
| `./main.sh --to-markdown logs/reports/FILE.txt` | Convert a saved report to Markdown |
| `./demo.sh` | Non-interactive tour of every module |
| `./main.sh --no-color` | Plain output (useful for copying into reports) |
| `./main.sh --help` / `--version` | Usage and version |

### Main menu

```
========================================================================
     OS Lab Toolkit v2.0.0  -  Operating System Algorithm Simulator
========================================================================
   1) CPU Scheduling Algorithms        6) Semaphore Simulation
   2) Memory Allocation Techniques     7) Execution History
   3) Page Replacement Algorithms      8) About Project
   4) MFT and MVT Memory Management    9) Exit
   5) Deadlock Detection
  -- Advanced --------------------------------------------------------
  10) Disk Scheduling (FCFS/SSTF/SCAN/C-SCAN/LOOK/C-LOOK)
  11) Run benchmark verification (self-test against report test cases)
  12) Toggle colours
  -- Learn -----------------------------------------------------------
  13) Practice mode: quiz yourself on random problems
  14) Learning settings (step mode, formulas)
```

### Sample output: Round Robin (Q = 3)

```
Gantt Chart:
  +------+------+------+------+----+------+------+----+
  |  P1  |  P2  |  P3  |  P4  | P1 |  P3  |  P4  | P3 |
  +------+------+------+------+----+------+------+----+
  0      3      6      9      12   14     17     20   22

+-------+------+------+------+-------+-------+-------+
| Proc  | AT   | BT   | CT   | TAT   | WT    | RT    |
+-------+------+------+------+-------+-------+-------+
| P1    | 0    | 5    | 14   | 14    | 9     | 0     |
| P2    | 0    | 3    | 6    | 6     | 3     | 3     |
| P3    | 0    | 8    | 22   | 22    | 14    | 6     |
| P4    | 0    | 6    | 20   | 20    | 14    | 9     |
+-------+------+------+------+-------+-------+-------+
  Average Turnaround Time : 15.50
  Average Waiting Time    : 10.00
```

📄 The full recorded session of every module is in [`docs/OS_Lab_Toolkit_Demo.pdf`](docs/OS_Lab_Toolkit_Demo.pdf) and [`docs/demo_session.txt`](docs/demo_session.txt).

## 🏗️ Architecture

The toolkit has **four layers**. The controller only routes, each module owns its own algorithms, and every module shares the same utility and storage layers. Because of this, two team members can build modules side by side without merge conflicts.

```mermaid
flowchart TB
    U([👤 User / Terminal]) --> C

    subgraph L1["Layer 1 · Application Controller"]
        C["main.sh<br/>menu · input router · dispatcher · session control"]
    end

    subgraph L2["Layer 2 · Simulation Modules (modules/*.sh)"]
        M1["cpu_scheduling.sh"]
        M2["memory_allocation.sh"]
        M3["page_replacement.sh"]
        M4["mft_mvt.sh"]
        M5["deadlock.sh"]
        M6["semaphore.sh"]
        M7["disk_scheduling.sh"]
    end

    subgraph L3["Layer 3 · Utility Layer (lib/)"]
        UT["utils.sh<br/>validated input · awk maths<br/>tables · Gantt · colours"]
        HI["history.sh<br/>history log · CSV export<br/>report capture"]
    end

    subgraph L4["Layer 4 · Data Storage"]
        LOG[("logs/history.log")]
        REP[("logs/reports/*.txt")]
        CFG[("config/project.conf")]
        TST[("tests/")]
    end

    C --> M1 & M2 & M3 & M4 & M5 & M6 & M7
    M1 & M2 & M3 & M4 & M5 & M6 & M7 --> UT
    M1 & M2 & M3 & M4 & M5 & M6 & M7 --> HI
    HI --> LOG & REP
    C --> CFG
    TST -. sources .-> M1
```

### Execution flow

```mermaid
sequenceDiagram
    actor User
    participant Main as main.sh
    participant Mod as Module (e.g. cpu_scheduling.sh)
    participant Utils as lib/utils.sh
    participant Hist as lib/history.sh

    User->>Main: ./main.sh
    Main->>Main: check Bash ≥ 4, source lib/ + modules/
    loop until option 9 (Exit)
        Main->>User: show menu
        User->>Main: choice (validated)
        Main->>Hist: run_with_report(module)
        Hist->>Mod: start module (output mirrored to logs/reports/)
        Mod->>Utils: read_pos_int / read_int_list …
        Utils-->>Mod: validated values
        Mod->>Mod: run algorithm(s)
        Mod->>Utils: draw_gantt / table_row / calc_ratio
        Mod->>Hist: log_history(module, algorithm, metrics)
        Mod-->>Main: back to main menu
    end
    Main->>User: Goodbye
```

Read [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the design decisions: why `awk` is used for floating-point maths, how the three-state DFS works, the MVT segment list, how input reaching EOF is handled, and more.

## 🧩 Modules

<details>
<summary><b>1 · CPU Scheduling</b></summary>

Inputs: number of processes, AT, BT, priority and quantum Q. You can also pick random or textbook data.

| Algorithm | Type | Selection rule |
|---|---|---|
| FCFS | non-preemptive | earliest arrival |
| SJF | non-preemptive | shortest burst among arrived |
| Priority | non-preemptive | lowest priority number |
| Round Robin | preemptive | FIFO queue, slice ≤ Q (new arrivals queue before the preempted process) |
| SRTF | preemptive | shortest *remaining* time |
| Priority (P) | preemptive | lowest priority number, checked each time unit |

Formulas: `TAT = CT − AT`, `WT = TAT − BT`, `RT = first start − AT`.
</details>

<details>
<summary><b>2 · Memory Allocation</b></summary>

Contiguous placement into *m* blocks. Space left over in a block stays usable for later processes.
First Fit, Best Fit, Worst Fit and Next Fit all print an allocation table, a per-block memory bar, the total free memory, utilisation and the list of unallocated processes.
</details>

<details>
<summary><b>3 · Page Replacement</b></summary>

FIFO (circular pointer), LRU (associative array of last-use timestamps), Optimal (looks ahead in the reference string), Clock and LFU.
Prints the frame contents after every reference, hits and faults, and the ratios `F/k` and `H/k`.
The **Belady analysis** runs every algorithm with 1 … f+3 frames and reports any anomaly it finds.
</details>

<details>
<summary><b>4 · MFT & MVT</b></summary>

- **MFT**: `M_user = M_total − M_OS` is split into equal partitions. Internal fragmentation is `Σ(S_part − S_i)`.
- **MVT**: memory is kept as an ordered segment list. Processes can arrive or finish at any time, neighbouring holes merge, and **external fragmentation** is reported when the total free memory is ≥ the request but no single hole is large enough. You can choose First, Best or Worst fit placement and run **compaction**.
</details>

<details>
<summary><b>5 · Deadlock</b></summary>

- **RAG**: allocation edges `Rj → Pi` and request edges `Pi → Rj` go into `declare -A` adjacency lists. A three-state DFS (UNVISITED → VISITING → VISITED) finds back edges, prints the cycle path and lists the deadlocked processes. It also builds the **Wait-For Graph**.
- **Banker's Algorithm** (multi-instance): the safety check produces a safe sequence, resource requests are granted or rolled back, and there is a separate deadlock-detection run that uses a Request matrix.
</details>

<details>
<summary><b>6 · Semaphores</b></summary>

Binary and counting semaphores with a blocked queue. Each P/V step shows S before and after, the queue and who is in the critical section.
**Producer–Consumer** uses a bounded buffer with `mutex = 1`, `empty = N`, `full = 0`.
**Dining Philosophers** uses resource ordering, which shows there is no deadlock and no starvation.
Invariants (`S ≥ 0`, `empty + full = N`) are checked at every step.
</details>

<details>
<summary><b>7 · Disk Scheduling</b></summary>

FCFS, SSTF, SCAN, C-SCAN, LOOK and C-LOOK. Each prints the seek sequence, total head movement, average seek and an ASCII chart of head movement.
</details>

## ✅ Verification

`./main.sh --test` runs **81 automated checks**. They include every benchmark from Chapter 4 of the project report:

| Test case | Expected | Status |
|---|---|:-:|
| FCFS, bursts 5/3/8/6 | avg TAT 12.75, avg WT 7.25 | ✅ |
| Round Robin, Q = 3 | CT 14/6/22/20, avg TAT 15.50, avg WT 10.00 | ✅ |
| First / Best / Worst Fit (100 500 200 300 600) | Table 4.2 block assignments | ✅ |
| FIFO / LRU / Optimal, f = 3 | 10 / 9 / 7 page faults | ✅ |
| RAG deadlock scenario | cycle P1 → R2 → P2 → R1 → P1 | ✅ |
| RAG safe scenario | no cycle | ✅ |
| Banker's (Silberschatz) | safe sequence P1 P3 P4 P0 P2 | ✅ |
| Belady's anomaly (1 2 3 4 1 2 5 1 2 3 4 5) | FIFO 9 → 10 faults | ✅ |
| Disk scheduling, head 53 | FCFS 640, SSTF 236, SCAN 331, LOOK 299 | ✅ |
| Input sanitisation and EOF | re-prompts and exits cleanly | ✅ |

The full output is in [`docs/test_results.txt`](docs/test_results.txt).

## 📁 Project structure

```
os-lab-toolkit/
├── main.sh                  # Layer 1 – controller (menu, dispatcher, CLI flags)
├── demo.sh                  # replays a full demo session
├── config/
│   └── project.conf         # university / course / member metadata
├── lib/
│   ├── utils.sh             # input validation, awk maths, tables, Gantt, colours
│   └── history.sh           # history log, CSV export, report capture
├── modules/
│   ├── cpu_scheduling.sh    # Module 1
│   ├── memory_allocation.sh # Module 2
│   ├── page_replacement.sh  # Module 3
│   ├── mft_mvt.sh           # Module 4
│   ├── deadlock.sh          # Module 5
│   ├── semaphore.sh         # Module 6
│   ├── disk_scheduling.sh   # Module 7
│   └── practice.sh          # Practice mode (quiz)
├── tests/
│   ├── run_tests.sh         # 81-check verification suite
│   └── inputs/              # scripted input sessions
├── docs/                    # architecture, user guide, demo PDF, test results
└── logs/                    # history.log + reports/ (created at runtime)
```

## 📚 Documentation

| Document | Contents |
|---|---|
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Layers, data structures, algorithm internals, design decisions |
| [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md) | Step-by-step usage of every menu and input format |
| [`docs/OS_Lab_Toolkit_Demo.pdf`](docs/OS_Lab_Toolkit_Demo.pdf) | Full recorded session of every module (version 2.0) |
| [`docs/VIVA_QA.md`](docs/VIVA_QA.md) | 25 likely viva questions with short answers |
| [`docs/REPORT_UPDATE_NOTES.md`](docs/REPORT_UPDATE_NOTES.md) | What to update in the submitted report |
| [`docs/ISSUES_IDEAS.md`](docs/ISSUES_IDEAS.md) | Good first issues for contributors |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) / [`CHANGELOG.md`](CHANGELOG.md) | How to contribute, version history |

## 💻 Requirements

- Linux (Ubuntu 22.04 / 24.04 recommended), or macOS / WSL with Bash 4+
- GNU Bash ≥ 4.0 (needed for `declare -A`)
- coreutils and `awk`
- A terminal at least 80 columns wide

## 👥 Team

| Member | ID | Responsibilities |
|---|---|---|
| **Majharul Islam** | 232002256 | `main.sh`, `lib/utils.sh`, CPU Scheduling, Memory Allocation, integration |
| **Junaira Islam** | 232002246 | Page Replacement, MFT/MVT, Deadlock, Semaphores, testing |

**Course:** CSE 402 – Operating System Lab (Section 232 D1) · **Teacher:** Abida Sultana
**Department of CSE, Green University of Bangladesh**

## ⚠️ Limitations

- Simulations run in user space and do not touch kernel mechanisms.
- Semaphore operations run one step at a time. They model the state changes, not real atomic locks.
- RAG detection assumes single-instance resources. Use the Banker's sub-menu for multi-instance resources.

## 🤝 Contributing

Students are welcome to add algorithms, fix bugs and improve explanations. Read [`CONTRIBUTING.md`](CONTRIBUTING.md) and pick a task from [`docs/ISSUES_IDEAS.md`](docs/ISSUES_IDEAS.md). Every pull request runs ShellCheck and the full self-test automatically.

## 📜 License

Released under the [MIT License](LICENSE).

## 📖 References

1. A. Silberschatz, P. B. Galvin, G. Gagne, *Operating System Concepts*, 10th ed., Wiley, 2018.
2. A. S. Tanenbaum, H. Bos, *Modern Operating Systems*, 4th ed., Pearson, 2014.
3. W. Stallings, *Operating Systems: Internals and Design Principles*, 9th ed., Pearson, 2018.
4. C. Ramey, B. Fox, *GNU Bash Reference Manual*, FSF, 2024.
