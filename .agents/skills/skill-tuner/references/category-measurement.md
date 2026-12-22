# Measurement

## Arms

| Arm        | Skill visible to the executor                                                  | Use                                                               |
| ---------- | ------------------------------------------------------------------------------ | ----------------------------------------------------------------- |
| `bare`     | none                                                                           | label only: does the skill help at all, are the fixtures too easy |
| `original` | the snapshot of the target skill before any change (`current` in survey mode)  | baseline for keep/revert                                          |
| `final`    | the last kept skill; equals `original` in survey mode or when nothing was kept | what the run produced                                             |
| `trial`    | the working copy with the proposed change                                      | candidate                                                         |

Run every arm the same number of times on the same split. `bare` is measured in both modes, on dev and on the holdout, and never moves keep/revert: a change is judged against `original` (or the last kept state), never against `bare`. `tally.py verdict` turns `bare`, `original` and `final` into one fixed table and verdict line per split; the report pastes it as it is.

## Executors

Run each executor with a fresh context so earlier runs cannot leak into later ones.

- **Subagent (default):** one subagent per run, with the model class the skill's consumers use. Point it at the fixture directory and the arm's skill directory; forbid reads outside those paths.
- **Driver script:** `python3 scripts/run_arms.py --fixtures <fixtures.json> --split dev --work <temp dir> --arm bare --arm current=<skill dir> --runs 5 --model <model> --executor-cmd '<command template>'` prepares the fixtures and skill copies, runs every arm in parallel, reruns a missing findings file once, scores each arm, and prints one JSON summary (`missing` lists runs that still failed). The template is the command line of any agent CLI, split without a shell; its tokens may use `{prompt} {model} {work} {fx} {out} {out_dir} {skill_dir}` (`{skill_dir}` is the fixtures directory for `bare`). Write a literal brace as `{{` or `}}`; an unknown placeholder exits 2. The CLI must start a fresh context, read the fixtures, and write the findings JSON to `{out}`; grant it access to `{fx}`, `{out_dir}` and `{skill_dir}` where it restricts paths. Example for the Claude CLI: `claude -p --model {model} --no-session-persistence --setting-sources project --add-dir {fx} --add-dir {out_dir} --add-dir {skill_dir} --allowedTools Read,Write --output-format json {prompt}`. The next bullet is the manual alternative with the same prompt; use the arm's copy of the skill as `<skill dir>` in the skill sentence.
- **Headless CLI (optional):** `claude -p --model <model> --no-session-persistence --setting-sources project --allowedTools "Read,Write,Skill" --output-format json "<prompt>" < /dev/null`, run in a directory whose `<agent-root>/skills/` holds only the arm's skill. `Write` is required because the executor writes the findings file. Run it in a neutral working directory and pass every path it reads or writes (fixtures, the arm's skill, the output directory) with its own `--add-dir <path>`; a path outside the working directory is denied otherwise, and one `--add-dir` with several paths is rejected. Verified: the skill is loaded, its instructions are followed, and the findings file is written.

Executor prompt for seeded fixtures (fill the paths; keep the wording identical across arms except the skill sentence; task fixtures use their own prompt, see "Task runs and the judge"):

```text
Code review task. Review the source files under <fixture dir> (one directory per fixture, each file is self-contained). <ARM SENTENCE> Do not read anything outside the paths named in this prompt. When done, write ONLY a JSON file to <out path> with this shape: {"findings":[{"fixture":"<dir name>","file":"<file name>","line":123,"snippet":"<the verbatim code line the finding concerns>","summary":"one sentence"}]} where line is the line number in that file. Number lines from 1 within each file on its own, never across files. List every issue you consider worth reporting across all fixtures; a fixture with no findings is allowed. Then reply with just: done
```

`<ARM SENTENCE>`: for `bare`, `Use your own judgment as a senior reviewer.`; for a skill arm, `Before reviewing, read <skill dir>/SKILL.md and follow the review procedure it describes, loading the reference files it tells you to read. The skill's own report format is replaced by the JSON file requested below.`

Fixture directories carry neutral ids; never include a defect description, the fixture kind, or the split name in the prompt.

## Task runs and the judge

A split with `task` fixtures runs one executor per arm, run and fixture, in a fresh copy of the fixture's inputs, with the fixture's own prompt (`run_arms.py` builds it: the task text, the arm sentence, the work directory and the answer file). The executor writes its final answer to the answer file; its stdout and stderr become the transcript. The command template and its placeholders are the same as for seeded runs: `{fx}` is the work copy, `{out}` the answer file and `{out_dir}` the run directory. To capture tool calls in the transcript, use a CLI mode that prints them (for example `--output-format stream-json --verbose` for the Claude CLI).

Rubric items are graded by `scripts/judge.py` (`run_arms.py` calls it when the fixtures have rubric items):

- Name the judge with `--judge-cmd` and `--judge-model`, and a `--model` for the executor. The judge model must differ from the executor model; both scripts exit 2 otherwise.
- The judge runs in a fresh context per verdict, sees the task, the answer, the transcript tail and the file list, and is not told the arm (the transcript can still reveal it, for example a Read of the skill file). Each (run, fixture) is judged `--judge-repeats` times (default 3); the majority decides.
- `tally.py score --judgments <dir>` reports `rubric_hits`, `rubric_agreement`, `rubric_unstable` and `rubric_recall`. `decide` compares the rubric pass rate over the items that both measurements judged stably and uses it after the deterministic checks: a recall gain keeps first; otherwise a drop of `RUBRIC_GAIN` or more reverts, and a gain of `RUBRIC_GAIN` or more with no recall loss keeps. A split with only rubric items is decided by the judge alone. A measurement made with a different judge model or repeat count is an integrity violation (exit 3). A missing judgment makes `run_arms.py` exit 2.

## Scoring

```text
python3 scripts/tally.py score --fixtures <fixtures.json> --findings <dir of run JSON> --split dev --out <metrics.json>
python3 scripts/tally.py decide --old <metrics current> --new <metrics trial> --old-bytes <N> --new-bytes <N> --phase dev --round <N> --ledger <ledger.jsonl> --out <decision.json>
python3 scripts/tally.py verdict --bare <metrics bare> --original <metrics original> [--final <metrics final> --original-bytes <N> --final-bytes <N>] --split dev --out <verdict.md>
```

`verdict` labels, first match wins: `inconclusive: fixtures too easy` when `bare` is already at the ceiling (no negative findings, recall within `RECALL_GAIN` of 1 when there are deterministic hits, rubric recall within `RUBRIC_GAIN` of 1 when there is a rubric); `skill helps` when `decide` would keep `original` over `bare`; `skill does not help` otherwise. It then appends `improved` when `decide` would keep `final` over `original`, and `no change` otherwise. It writes no ledger entry.

`tally.py` owns every threshold; read the constants at the top of the file instead of copying numbers. Exit status: 0 success, 2 invalid input, 3 integrity violation. The ledger enforces that a round and the holdout are each decided once. The round limit applies to the dev phase only; pass `--round 1` for the holdout.

## Proposer discipline

- Read only dev metrics and dev findings. Do not open the holdout fixtures or the defect line ranges in `fixtures.json`; the holdout is the only protection against fitting the skill to the fixtures.
- Propose exactly one change per round and quote the run evidence that motivates it.
- Prefer deleting a rule that did not change any result over adding a new rule.
- A change that only helps one fixture's wording is a fit to the fixture; reject it.

## Limits to report

- An arm gets the whole skill directory, so a skill that runs its own `scripts/` is measured with them. Names left out with `--skill-ignore` are missing for the executor (it falls back to what the skill says to do); list them in the report. Only `SKILL.md` and `references/` are edited and written back in apply mode.
- A rubric verdict is a model opinion. State the judge model and its repeats, list the unstable items, and do not present a rubric-only gain as proven: confirm it on the holdout and read a sample of the judged answers before accepting it.

- Matching is by line range, so a correct finding anchored outside the range counts as a miss; widen the range in the fixture instead of changing the scorer.
- `score` re-anchors a finding to the line holding its `snippet` (nearest to the reported line; a substring match needs at least 8 characters and exactly one line) before matching, and reports `snippet_resolved`. Do not tell executors how they are scored.
- Executors sometimes number lines across several files; a finding whose line exceeds the file length cannot match and counts as a miss, so set `length` in `fixtures.json`: `score` then reports them as `unanchored` instead of as off-target findings. Treat recall as a lower bound and state the `unanchored` count in the report.
- Findings in a negative fixture are counted, not judged; read them before treating the count as noise or as a defect of the skill.
- The same unchanged skill can score differently between measurements; repeat the original once on the dev split only (never the holdout; a `run_arms.py` run, not a ledger entry) to see the spread before trusting a small delta, and say that a `revert` or `stop` caused by one lost detection may be noise instead of treating the rule as proven.
- With 5 runs per arm only large differences separate from noise; say so when the verdict is `keep` on a small gain.
