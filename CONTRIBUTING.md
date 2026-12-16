# Contributing to OS Lab Toolkit

Thank you for helping other students learn Operating Systems. Everything is plain Bash 4+ and awk, with no other dependencies, and it must stay that way.

## Quick start
```bash
git clone https://github.com/0JUNAIRA0/os-lab-toolkit.git
cd os-lab-toolkit
chmod +x main.sh demo.sh tests/run_tests.sh
./main.sh --test          # all checks must pass before you change anything
```
No Linux machine? Use Docker (`docker build -t os-lab-toolkit . && docker run -it --rm os-lab-toolkit`) or open the repo in GitHub Codespaces.

## Adding a new algorithm to an existing module
1. Open the module in `modules/` (for example `cpu_scheduling.sh`).
2. Add the name to the module's `*_ALGOS` array and a function that fills the result arrays (see `cpu_srtf` as a model).
3. Reuse the helpers in `lib/utils.sh`: `read_pos_int`, `read_int_list`, `table_row`, `draw_gantt`, `calc_ratio`. Do not write your own input loops.
4. Add `step_note "..."` lines at each decision so Step mode can explain it.
5. Add a test in `tests/run_tests.sh` with the hand-calculated answer in a comment.
6. Run `./main.sh --test` and `shellcheck -S warning main.sh lib/*.sh modules/*.sh tests/run_tests.sh`.

## Adding a new module
Create `modules/<name>.sh` with a `<name>_module` function, add it to the `source` list in `main.sh` and `tests/run_tests.sh`, add a menu line in `main_menu` and a case in `dispatch`.

## Rules
- Validate every input (letters, negatives and empty input must be rejected).
- Keep output readable in an 80-column terminal.
- One feature per pull request, with tests.
- Be kind in reviews. This is a learning project.

See `docs/ISSUES_IDEAS.md` for good first issues.
