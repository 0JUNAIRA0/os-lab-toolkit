# What to update in the submitted project report

The report (OS Lab Toolkit, submitted 15/11/2026) describes version 1.0. The code is now version 2.1.0. Update these places so the report matches the code.

| Report section | Currently says | Should say |
|---|---|---|
| 1.1 Overview | Six modules | Seven modules: add **Module 7, Disk Scheduling** (FCFS, SSTF, SCAN, C-SCAN, LOOK, C-LOOK) and the **Practice mode** (menu 13) |
| 1.4 Objectives | 10 objectives | Add: step-by-step learning mode, automatic answer checking (practice), Markdown export |
| 2.4 / Table 2.1 menu | 9 options | 14 options. New: 10 Disk Scheduling, 11 Self-test, 12 Toggle colours, 13 Practice mode, 14 Learning settings. History menu now has 6 options |
| 2.3 Architecture / Fig 2.1 | 6 modules | 8 module files: add `disk_scheduling.sh` and `practice.sh`. Mention `.github/workflows`, `Dockerfile` |
| 3.3.1 Module 1 | FCFS, SJF (non-preemptive), Priority (non-preemptive), RR | Also **SRTF** and **Priority (preemptive)**, response time, utilisation, throughput, context switches |
| 3.3.2 Module 2 | First, Best, Worst Fit | Also **Next Fit** and a memory-map bar per block |
| 3.3.3 Module 3 | FIFO, LRU, Optimal | Also **Clock (Second Chance)**, **LFU** and the **Belady's anomaly analysis** |
| 3.3.4 Module 4 | MFT and MVT | MVT is interactive (arrivals, releases, hole merging, **compaction**) |
| 3.3.5 Module 5 | Single-instance RAG | Also **Banker's Algorithm** (safety, request, multi-instance detection) and the Wait-For Graph |
| 3.3.6 Module 6 | Binary/counting, Producer-Consumer | Also **Dining Philosophers** |
| 4.1 Verification | Benchmarks from Chapter 4 | **81 automated checks** (`./main.sh --test`), including disk scheduling, Banker's, Belady's anomaly, step mode, practice mode and Markdown export |
| 4.4.2 Limitations and future scope | Preemptive SJF/Priority, Banker's Algorithm and disk scheduling listed as future work | These are **done** in 2.0. Move them to results. New future scope: Multilevel Queue, buddy system, Bangla language option, GUI front end |
| 4.3.2 Timeline | 4 weeks | Mark Weeks 1 to 3 complete; Week 4: validation done, documentation and viva in progress |

Also add screenshots: one per module (use `./main.sh --no-color` and your terminal's screenshot tool, or `docs/make_demo.sh`).
Note: `docs/OS_Lab_Toolkit_Demo.pdf` was recorded from version 2.0. Regenerate it if you want it to show the new features.
