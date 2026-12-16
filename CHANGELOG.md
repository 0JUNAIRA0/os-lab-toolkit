# Changelog

## 2.1.0 (learning release)
### Added
- **Step mode** (`./main.sh --step`, or menu 14): pauses after every decision and explains why. Covers CPU scheduling (all 6 algorithms), page replacement (all 5) and memory allocation (all 4). Type `q` to skip to the result.
- **Worked formulas** with real numbers, e.g. `WT = TAT - BT = 14 - 5 = 9` and `Fault ratio = F/k = 9/13 = 0.69`. Hide them with `--no-formulas`.
- **Practice mode** (menu 13): random exam-style questions on CPU scheduling, page replacement, memory allocation and deadlock detection. Answers are checked against the toolkit's verified algorithms and a full worked solution follows. `--seed N` makes the questions repeatable. Practice runs are not written to the history log.
- **Ranked summaries** at the end of every Compare All run.
- **Markdown export** of saved reports: History menu option 4, or `./main.sh --to-markdown logs/reports/FILE.txt`.
- GitHub Actions workflow (ShellCheck and the full self-test), `Dockerfile`, dev container, `.shellcheckrc`.
- Docs: CONTRIBUTING, viva Q&A, report update notes, issue ideas, `docs/make_demo.sh`.
- Clear Bash-version message for macOS users.
### Changed
- Main menu now has 14 options. History menu has 6 options (new: export report to Markdown).
- Self-test grew from 53 to 81 checks.

## 2.0.0
- 7 modules: CPU scheduling (6 algorithms), memory allocation (4), page replacement (5, with Belady's analysis), MFT/MVT with compaction, deadlock (RAG + Banker's), semaphores (incl. Dining Philosophers), disk scheduling (6).
- Compare All mode, execution history with search and CSV export, automatic text reports, 53-check self-test.

## 1.0 (planned scope in the project report)
- 6 modules and a 9-option menu: FCFS/SJF/Priority/RR, First/Best/Worst Fit, FIFO/LRU/Optimal, MFT/MVT, RAG deadlock detection, semaphores.
