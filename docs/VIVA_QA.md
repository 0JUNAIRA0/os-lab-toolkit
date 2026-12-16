# Viva questions and short answers

Answers are based on this project's code. Practise saying them in your own words.

**1. What is the project?**
A menu-driven OS algorithm simulator in pure Bash. It covers CPU scheduling, memory allocation, page replacement, MFT/MVT, deadlock detection, semaphores and disk scheduling, plus a practice mode.

**2. Why Bash and not C or Python?**
The course is a shell scripting lab, and Bash runs on any Linux machine without a compiler. It also shows how far structured shell code can go: functions, arrays, associative arrays and input validation.

**3. Bash only does integer maths. How do you print averages like 15.50?**
`calc_ratio` in `lib/utils.sh` calls `awk` with `printf "%.2f"`. We use awk because it is on every Linux system, while `bc` is optional.

**4. How does the Round Robin queue work?**
A FIFO array holds ready processes. Each turn a process runs for `min(remaining, Q)`. New arrivals during that slice are added before the preempted process goes to the back, which is the textbook rule.

**5. Difference between SJF and SRTF?**
SJF (non-preemptive) lets the chosen process finish. SRTF re-checks every time unit and switches if a process with a shorter remaining time has arrived.

**6. How do you compute waiting time?**
`TAT = CT - AT`, `WT = TAT - BT`. Example from our test: P1 in Round Robin, `WT = 14 - 5 = 9`.

**7. What is starvation and how can priority scheduling cause it?**
A low-priority process may wait forever if higher-priority processes keep arriving. Aging (slowly raising its priority) fixes it. Our toolkit shows the long waits in the Compare All table.

**8. Compare First Fit, Best Fit and Worst Fit.**
First Fit takes the first block that fits (fast). Best Fit takes the smallest block that fits (small leftovers, can leave tiny unusable holes). Worst Fit takes the largest block so the leftover stays big. In our test, Best Fit placed all four processes, while First and Worst Fit left P4 unallocated.

**9. Internal versus external fragmentation?**
Internal: unused space inside an allocated block (MFT). External: enough total free memory but no single hole large enough (MVT). Compaction moves processes together to join the holes.

**10. How does FIFO decide a victim?**
A circular pointer always points to the oldest loaded frame. On a fault it replaces that frame and advances.

**11. How is LRU implemented?**
An associative array `last_used[page]` stores the step of the last access. The victim is the resident page with the smallest value.

**12. Why is Optimal not used in real systems?**
It needs future knowledge of the reference string. We use it as a lower bound to compare other algorithms.

**13. What is Belady's anomaly? Show an example.**
Adding frames can increase faults for FIFO. With references `1 2 3 4 1 2 5 1 2 3 4 5`, FIFO has 9 faults with 3 frames and 10 with 4. The Belady option in the page module shows this.

**14. How does the Clock algorithm work?**
Frames form a circle with a reference bit. The hand skips and clears frames whose bit is 1 and replaces the first frame whose bit is 0.

**15. How do you detect a deadlock in the Resource Allocation Graph?**
Depth-first search with three states: UNVISITED, VISITING, VISITED. An edge to a VISITING node is a back edge, which means a cycle. With single-instance resources, a cycle means deadlock.

**16. Is a cycle always a deadlock?**
Only when every resource has one instance. With multiple instances a cycle is necessary but not sufficient. That is why we added Banker's Algorithm.

**17. What does Banker's Algorithm do?**
It checks whether a safe sequence exists, meaning an order in which every process can finish with the resources available. For the textbook example the safe sequence is P1 P3 P4 P0 P2.

**18. What is a semaphore? What are P and V?**
An integer used for synchronisation. P (wait) decrements it or blocks the process if it is 0. V (signal) wakes a blocked process or increments it.

**19. Explain Producer-Consumer with semaphores.**
`mutex = 1` protects the buffer, `empty = N` counts free slots and `full = 0` counts items. The producer does P(empty), P(mutex), add item, V(mutex), V(full). The consumer does the mirror image. The invariant `empty + full = N` is checked at every step.

**20. How does Dining Philosophers avoid deadlock in your code?**
By resource ordering: each philosopher picks up the lower-numbered fork first, which breaks the circular-wait condition.

**21. How do you validate input?**
Every prompt goes through helpers like `read_pos_int` that use a regular expression (`^[0-9]+$`) and loop until the value is valid. Ctrl-D exits cleanly.

**22. Why do you need Bash 4?**
Associative arrays (`declare -A`) are used for the RAG adjacency list and LRU timestamps. macOS ships Bash 3.2, so Mac users need `brew install bash` or Docker.

**23. How do you know the results are correct?**
`./main.sh --test` runs 81 checks against hand-computed textbook answers, for example Round Robin average waiting time 10.00 and FIFO/LRU/Optimal faults of 10/9/7.

**24. What is new in version 2.1?**
Step mode that explains each decision, worked formulas, practice mode with automatic answer checking, ranked comparison summaries and Markdown export.

**25. What are the limitations?**
It is a user-space simulation (not kernel code). Semaphores run step by step, not as real atomic locks. The basic RAG check assumes single-instance resources.
