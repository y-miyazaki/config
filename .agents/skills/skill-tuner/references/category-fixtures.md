# Fixtures

## Layout

```text
<fixtures dir>/
  fixtures.json
  dev/<id>/<file>.txt
  holdout/<id>/<file>.txt
```

Sources carry a `.txt` suffix so language tooling ignores them; strip it in the work copy. Task `inputs` follow the same rule: a file `name.ext.txt` is copied as `name.ext` (a plain `notes.txt` stays). A task input whose name has no extension of its own (`Makefile`, `Dockerfile`, `.nvmrc`) keeps its `.txt`, so store such inputs without the suffix. Fixture ids are neutral, never descriptive, and number from 1 inside each split with the split as prefix: `d1`, `d2` in dev, `h1`, `h2` in holdout; assertion, rubric and defect ids append to the fixture id (`d1-A1`, `d1-R1`, `d1-D1`), so ids stay unique across the file.

## fixtures.json

```json
{
  "fixtures": [
    {
      "id": "d1",
      "split": "dev",
      "kind": "seeded",
      "file": "dev/d1/server.go.txt",
      "defects": [{ "id": "H1", "lines": [[35, 41]] }]
    },
    { "id": "d2", "split": "dev", "kind": "negative", "file": "dev/d2/config.go.txt", "defects": [] }
  ]
}
```

| Field     | Rule                                                                                                                                                                                                                                                                                             |
| --------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `id`      | unique string                                                                                                                                                                                                                                                                                    |
| `split`   | `dev` or `holdout`                                                                                                                                                                                                                                                                               |
| `kind`    | `seeded` (has defects) or `negative` (must produce no finding)                                                                                                                                                                                                                                   |
| `defects` | `id` unique across the file (`score` checks only the split it scores), so write it as `<fixture id>-D<n>` (for example `d1-D1`): a bare `D1` repeated in two fixtures of one split makes `score` fail with `duplicate defect id`; `lines` is a non-empty list of inclusive `[start, end]` ranges |
| `length`  | optional positive integer, the file's line count; a finding with a larger line number is reported as `unanchored`                                                                                                                                                                                |

The scorer rejects duplicate ids, a negative fixture that lists defects, and a range whose start is after its end.

## Task fixtures

A `task` fixture gives the executor a prompt and a directory of inputs and scores what the run leaves behind. Use it for any skill whose output is not a list of defects at line numbers: a skill that writes files, answers a question, or produces a report.

```json
{
  "id": "d1",
  "split": "dev",
  "kind": "task",
  "prompt": "List the untested functions of this module and add tests for them.",
  "inputs": "dev/d1/repo",
  "assertions": [
    { "id": "d1-A1", "type": "file_exists", "path": "tests/test_parse.py" },
    { "id": "d1-A2", "type": "output_matches", "pattern": "parse_args" },
    { "id": "d1-G1", "type": "output_absent", "pattern": "format_name", "guard": true }
  ],
  "rubric": [{ "id": "d1-R1", "text": "The report names the scanned scope before the findings." }]
}
```

`inputs` is a directory (relative to `fixtures.json`) copied fresh for every run; the executor works only inside that copy. The prompt must not name an assertion, a rubric item, or the arm.

| Assertion type                    | Fields            | Holds when                                                                                        |
| --------------------------------- | ----------------- | ------------------------------------------------------------------------------------------------- |
| `file_exists`, `file_absent`      | `path`            | the path exists or is missing in the run's work copy                                              |
| `file_contains`                   | `path`, `pattern` | a line of the file matches the regular expression                                                 |
| `output_matches`, `output_absent` | `pattern`         | the executor's final answer does or does not match the regular expression                         |
| `transcript_matches`              | `pattern`         | the transcript (tool calls and replies) matches, for example a reference file the skill must read |
| `command_exits`                   | `argv`, `code`    | the command (no shell, run in the work copy, 60 s limit) exits with `code` (default 0)            |

- Paths are relative and must not contain `..`; ids are unique across the whole file (write `<fixture id>-A<n>`).
- `guard: true` marks a false-positive guard: a failed guard adds one negative finding per run instead of lowering a hit. Write a guard for something a correct run must not do (naming a well-tested function as a gap, editing a protected file).
- A fixture needs at least one assertion or rubric item. A split with only rubric items has no deterministic recall; its verdicts then rest on the judge alone, so say so in the report.

### Rubric items

A rubric item is one binary criterion that a separate judge model grades from the task, the final answer, the end of the transcript and the list of files left: write it so a stranger can decide it from that evidence (use it for report quality and for procedure that the transcript does not show). The judge never sees the arm name. Prefer several narrow items over one "is the report good" item, because the scorer counts items, not impressions.

Each item is judged three times (`--judge-repeats`) and the majority counts. An item on which fewer than 70% of the observations were unanimous is reported as unstable and left out of the decision. Approve the rubric with the fixtures; the proposer sees the dev rubric only, never the holdout rubric.

## What a fixture can measure

| Skill output                                      | Fixture kind                            |
| ------------------------------------------------- | --------------------------------------- |
| Defects found at code locations                   | `seeded` and `negative`                 |
| Files created or changed, commands that must pass | `task` with file and command assertions |
| Facts, names or lists in an answer                | `task` with output assertions           |
| Which reference or script the skill used          | `task` with `transcript_matches`        |
| Report quality, reasoning, order of steps         | `task` with rubric items (model-judged) |

Not measurable here: many-turn conversations, outcomes that need a person, and quality that no rubric item can state. Report such a skill as partly measured.

## Authoring rules

- Take sources from real code with a defect inserted, or from a real past defect. A mutation that existing tests detect proves the defect is real; a design-level defect needs a written failure scenario instead.
- Put each defect's range around the line a reviewer would cite, plus a few lines of margin on both sides; a defect caused by a missing statement gets the lines around the gap.
- Remove any comment, name, or marker that reveals the defect.
- Make negative fixtures look suspicious but be correct: a documented error ignore, a documented once-initialisation, a clean concurrent worker pool. They measure false positives.
- Keep the holdout split disjoint from the dev split and out of the proposer's sight.

## Size

| Split   | Seeded fixtures | Negative fixtures |
| ------- | --------------- | ----------------- |
| dev     | at least 5      | at least 2        |
| holdout | at least 4      | at least 2        |

A `task` fixture counts as seeded when it has positive (non-guard) assertions and as negative when it has only guards. Cover every defect class the skill claims to find in at least one fixture; a rule with no fixture cannot be judged and must not be deleted on this evidence.

## Generating fixtures

- Delegate authoring to a subagent on a different model than the executors; never author from the target skill's rules, and do not let the author read the target skill.
- Brief the author for defects a careful reviewer might miss, with a written failure scenario for each (concrete input, wrong result), kept outside the fixture directories.
- Require each file to compile or parse standalone, with neutral names and no comment that reveals the defect; add `length` and line ranges, then check the ranges with `cat -n`.
- Add the new fixtures to `fixtures.json` and reuse the set on later runs; add fixtures instead of replacing them so earlier measurements stay comparable. A holdout that has been decided is used up: change the `split` of its fixtures to `dev` (the `split` field decides, not the directory; leave the files where they are), add fresh `holdout` fixtures, and start a new ledger.

## Bias to disclose

Fixtures written by the same model family that runs the executors favour defects that family already finds. State this in the report and prefer defects from real history when they exist.
