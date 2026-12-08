@../workflows/CLAUDE.md

# CLAUDE.md

Behavioral rules for `.github/actions/**`. The rules of `.github/workflows/CLAUDE.md` apply here too (imported above). This file adds the loop-engineering code rules; design background: [Loop Engineering Design](../../docs/explanation/loop-engineering/loop-engineering-design.md).

---

## Loop judgements go through the gate (MUST)

Applies when adding or changing any rule that decides whether a loop run proceeds, is skipped, or how an outcome is counted (`.github/**/loop-*`, `.github/actions/lib/loop/`, `.apm/packages/**/detect_*.sh`, `on-loop-*.yaml`). Background: Design Invariants 8 and 9 in [Loop Engineering Design](../../docs/explanation/loop-engineering/loop-engineering-design.md).

| Kind of judgement                                                                                                                       | Put it in                                                                    | Never in                                            |
| --------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------- | --------------------------------------------------- |
| Run admission (entity state, head origin (fork), actor trust, mention, pending, circuit breaker, budget)                                | The admission gate (`.github/actions/loop-detect/lib/internal/admission.sh`) | Job `if`, a detect script, finalize, a caller input |
| Facts about the entity (state, author, labels, linked PRs)                                                                              | The detect script, returned as data                                          | A skip decision inside the detect script            |
| Outcome handling (counter change, `pending` clear, prune eligibility)                                                                   | The single outcome mapping table in `lib/loop/outcome.sh`                    | A per-action `case` on `OUTCOME`                    |
| Self-retrigger and abuse filter (bot sender, event type, label name; author association or mention only as a strict subset of the gate) | Job `if`, static and cheap only                                              | A bypass of a gate check, repository visibility     |

Rules:

- Do not patch a symptom in the layer where it surfaced. Find the gate that owns the judgement and change it there; if no gate owns it, add the judgement to the gate, not beside it.
- One definition per concept: bot actor, trusted actor, open entity, fork head, and `skip_reason` each have exactly one definition. Do not add a second. The `skip_reason` values are listed once, in the [Specification `skip_reason` vocabulary](../../docs/reference/specification.md#skip_reason-vocabulary); a new value is added there. A comma-separated input is split by `text_split_csv` (`lib/loop/text.sh`), never by a local loop. The same holds for the names actions validate: a branch name, the loop name, the state file path and any other state path have one definition in `lib/loop/check_names.sh` (`check_names_branch`, `check_names_loop_name`, `check_names_state_file`, `check_names_state_path`); a copy of their regex elsewhere is a defect, and a Bats case fails on it.
- Each kind of data has one source, and only its owner runs the git commands that read it (table in [Trusted ref](../../docs/explanation/loop-engineering/multi-branch-loops-design.md#trusted-ref)). Do not add a second way to read the same data.
  - State data (the state file, the run log, and `finalize_commit_paths` ledgers) comes from `origin/<state_branch>` through `lib/loop/state_snapshot.sh`, never from a checked-out tree, which may be a PR head.
  - Target content (an integration branch or a PR head) is checked out only through `lib/loop/target_tree.sh`, in a separate worktree. Never switch the trusted checkout to a target: the pinned scripts and their libraries live there. The `pr_push` landing merge (`loop-finalize` `lib/push_target.sh`) also runs in a separate worktree, so a state file the finalize hook left modified in the checkout never blocks it.
  - Code that runs with a write token, and the budget file (policy configuration, not state), come from the trusted checkout.
- A fork pull request head is never admitted (`admission_evaluate_head`). No caller input re-enables it. It is checked once per PR, as the first PR scope rule (`admission_evaluate_pr_scope`): `loop-detect` applies it while listing PRs, before any checkout, and passes the PR targets to `admission_evaluate` as already scoped; on the entity path `admission_evaluate` applies it to the detect script's `pr_scope`.
- A detect script runs with the target tree as its working directory. It sources its own libraries relative to its own file (`SCRIPT_DIR`), never from the working directory or `git rev-parse --show-toplevel`, which point into the target (a PR head's content).
- Repository visibility is never a trust signal. Actor trust is `admission_actor_trusted`: `author_association` (MEMBER, OWNER, COLLABORATOR), or the repository owner, on every repository. A detect script reports these as facts and never maps one to the other.
- Every new skip condition adds a `skip_reason` value from the shared vocabulary and a Bats case that proves the run is skipped.
- Every new outcome adds a row to the outcome mapping table and a Bats case for the counter, `pending` and prune effect.
- Missing facts fail closed: a gate that cannot read a fact skips the run with a reason, never proceeds.
- When a design doc's `Unhandled cases` gains a `Follow-up` row, name the gate that should own the fix.

---

## Script and function naming (MUST)

Action directory names follow the domain-first rule in [.github/workflows/CLAUDE.md](../workflows/CLAUDE.md#names-carry-the-domain-first-must).

Applies to scripts under `.github/actions/**/lib/` and `.github/actions/lib/loop/`. The file stem tells the role, and the function prefix tells the file, so `grep` finds every judgement of one kind.

| File stem                          | Role                                                                         | Rule                                                                                                                                                         |
| ---------------------------------- | ---------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `admission.sh`                     | The gate: every decision whether a run proceeds or is skipped                | Only `.github/actions/loop-detect/lib/internal/admission.sh` (loop-detect is its only user, so it lives with that action); functions start with `admission_` |
| `detect.sh`                        | Collects facts and builds the target set; makes no shared admission decision | `loop-detect/lib` (`detect.sh` branch path, `entity.sh` entity path); skill scripts are `detect_<loop>.sh`                                                   |
| `outcome.sh`                       | Maps an outcome to its effect (counter, prune); the one outcome table        | Only `.github/actions/lib/loop/outcome.sh`; functions start with `outcome_`                                                                                  |
| `run.sh`                           | Action entry point; orchestrates, decides nothing itself                     | One per action, `<action>/lib/run.sh`                                                                                                                        |
| `check_*.sh`                       | Validates inputs or a contract and returns a status; no side effects         | Validators use `check_`, never `validate_`                                                                                                                   |
| `push_race.sh`, `state_pr.sh`, ... | One mechanism per file, named for the mechanism                              | Functions start with the file stem (`push_race_`, `state_pr_`)                                                                                               |

Rules:

- A function in a shared `lib/loop/<stem>.sh` file or an action's `lib/internal/<stem>.sh` file starts with `<stem>_`. `main` is the only exception. A new or renamed function that does not follow this is rejected in review. Entry scripts directly under `<action>/lib/` are programs, not libraries, and keep free names.
- A run or skip decision outside `admission.sh` is a defect (see Loop judgements go through the gate). A function named `admission_*` is the only kind of function that returns an admit or skip decision.
- Facts are named for what they read (`detect_*`, `read_*`), decisions for what they refuse (`admission_*`), effects for what they write (`write_*`, `deliver_*`).
- A file that only sources others (`_all.sh`, `_init.sh`) starts with `_` and has no functions, so the stem and prefix rules do not apply to it. How shared libraries are loaded and where an action's helper files live: [Loading shared libraries](../workflows/CLAUDE.md#loading-shared-libraries-must).
- `test/bats/.github/actions/lib/loop/naming.bats` fails on a `lib/loop/<stem>.sh` or `<action>/lib/internal/<stem>.sh` function that does not follow this, so a rename is part of the change that adds or edits the function.

Gate map (`.github/actions/loop-detect/lib/internal/admission.sh`):

| Function                                                           | Decides                                                                                                                                                                                                                         |
| ------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `admission_evaluate`                                               | Run admission from `result.gate`, in one fixed order (the entry point)                                                                                                                                                          |
| `admission_evaluate_head`                                          | The one fork definition: a pull request head may run only from the base repository; a fork or an unknown origin is refused. Applied through `admission_evaluate_pr_scope`                                                       |
| `admission_evaluate_pr_scope`                                      | Which PRs a run covers: head origin, `detect_pr_denylist` tokens (draft, wip_title, label) and the bot-author rule, from the PR facts (loop-detect lists them, a detect script reports `result.gate.pr_scope`; neither decides) |
| `admission_evaluate_target`                                        | Circuit breaker, then pending PR, from the target state and the pending PR state fact (before the detect script runs)                                                                                                           |
| `admission_evaluate_delivery`                                      | A delivery that needs a PR number (`pr_push`) has one                                                                                                                                                                           |
| `admission_circuit_breaker_verdict`                                | The one place that reads a target state and applies the breaker                                                                                                                                                                 |
| `admission_actor_is_bot`                                           | The one bot definition                                                                                                                                                                                                          |
| `admission_actor_trusted`                                          | Trusted actor (trusted author association or the repository owner), on every repository                                                                                                                                         |
| `admission_budget_exceeded`                                        | Daily run and token budget                                                                                                                                                                                                      |
| `admission_circuit_breaker_open`                                   | Circuit breaker with the 30-day half-open window                                                                                                                                                                                |
| `admission_read_budget_limits`, `admission_read_budget_cost_limit` | Budget caps read for the budget check                                                                                                                                                                                           |
| `admission_result`                                                 | Builds the `{admit, skip_reason, detail}` object                                                                                                                                                                                |
