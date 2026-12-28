# Loop Engineering Documentation Maintenance

Repository maintainer guide for loop platform and caller documentation. The distributable **docs-updater** skill carries generic deduplication rules in `category-documentation-maintenance.md`; this page is the Loop Engineering canonical map and trigger table for **this repo only**.

Reader map (nesting vs per-loop vs contracts): [index.md](index.md). Do not add a fourth uncategorized design page at this folder root; put per-loop pages under `workflows/` and cross-cutting contracts in Layer C.

## Order of a change

A change to what a loop does goes down these levels in order. Each level follows the one before it, and links to it.

| Level                  | Question it answers                                  | Document or file                                                            | How the link to the level before is kept                                 |
| ---------------------- | ---------------------------------------------------- | --------------------------------------------------------------------------- | ------------------------------------------------------------------------ |
| 1. Direction           | What do we want, and which rules hold for every loop | [Loop Engineering Design](loop-engineering-design.md)                       | —                                                                        |
| 2. Event specification | What does each event do, on which condition          | [Loop Event Matrix](loop-event-matrix.md)                                   | The rules of the matrix link to the design section that decides them     |
| 3. Loop design         | How does one loop do it, and what does it not handle | `workflows/loop-<name>-workflow-design.md`                                  | Bats: every loop design and the matrix link to each other                |
| 4. Implementation      | Workflow, admission gate, detect script              | `.github/workflows/on-loop-*.yaml`, `.github/actions/loop-*`, `detect_*.sh` | Bats: triggers, schedules and outcomes equal the matrix                  |
| 5. Test                | Does the code do what the levels before say          | `test/bats/`                                                                | A changed condition gets a case that proves the run starts or is refused |

- Start at the highest level that the change touches. A new trigger that follows the direction starts at level 2; a new rule for who may start a loop starts at level 1.
- Finish every level in the same change. A level that needs no edit is checked, not skipped.
- When a document and the implementation disagree, the implementation is the baseline and the document is corrected. Also judge whether the implementation breaks the direction, and record it as a `Follow-up` when it does.
- No test compares the text of a condition with the code. Read the job `if`, the admission gate and the matrix row side by side.

## Canonical sources (edit here only)

| Topic                                         | Canonical path                                                                                                                   |
| --------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| Invariants, retry, phase contract             | [loop-engineering-design.md](loop-engineering-design.md)                                                                         |
| Targets, state, caller input map              | [multi-branch-loops-design.md](multi-branch-loops-design.md)                                                                     |
| Events, conditions, schedules, actors, labels | [loop-event-matrix.md](loop-event-matrix.md)                                                                                     |
| Job graph, finalize                           | [loop-caller-workflows-design.md](loop-caller-workflows-design.md)                                                               |
| Reusable caller, profiles                     | [loop-caller-reusable-design.md](loop-caller-reusable-design.md)                                                                 |
| Caller `with:` keys                           | [workflows/loop-caller-inputs-reference.md](workflows/loop-caller-inputs-reference.md)                                           |
| Per-loop behavior                             | [Workflow Design Documents](multi-branch-loops-design.md#workflow-design-documents) (`workflows/loop-<name>-workflow-design.md`) |
| PR body contract                              | [loop-pr-body-skill-contract.md](loop-pr-body-skill-contract.md)                                                                 |

## Trigger: when to update loop docs

Update affected canonical docs in the **same change** when modifying:

| Changed path pattern                                                                                     | Update                                                                                                                                              |
| -------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- |
| `.github/workflows/on-loop-*.yaml`                                                                       | `loop-event-matrix.md` if a trigger, a schedule or the job `if` changes; matching `loop-<name>-workflow-design.md`; inputs reference if keys change |
| `.github/workflows/ci-loop-caller*.yaml`, `ci-loop-agent.yaml`                                           | `loop-caller-workflows-design.md`, `loop-caller-reusable-design.md`                                                                                 |
| `.github/actions/loop-detect/lib/internal/admission.sh`, `detect_*.sh` of a loop skill                   | `loop-event-matrix.md` if a condition changes; `loop-engineering-design.md` if a rule for every loop changes                                        |
| `.github/actions/loop-*`                                                                                 | [specification.md](../../reference/specification.md) if I/O changes; `loop-engineering-design.md` if phase contract changes                         |
| `.apm/packages/<pkg>/.apm/skills/<loop-skill>/`                                                          | Skill `references/` + matching per-loop workflow design                                                                                             |
| `scripts/self/apm/check_loop_pr_body_contract.sh`                                                        | `loop-pr-body-skill-contract.md`                                                                                                                    |
| `.apm/packages/.../skills/<loop-skill>/references/category-pr-body-links.md`                             | Matching per-loop workflow design if link behavior changes; contract doc if structural rules change                                                 |
| `.apm/packages/.../skills/<loop-skill>/assets/pr-body-template*.md` or `category-automation-envelope.md` | Matching per-loop workflow design if behavior changes; contract doc if structural rules change                                                      |

## Reject (do not leave in docs)

- Duplicate job graphs — link to [loop-engineering-design.md — Workflow Architecture Diagram](loop-engineering-design.md#workflow-architecture-diagram) instead
- Stale `env:` / `LOOP_*` caller config without mapping to `ci-loop-caller` `with:` inputs
- `pull_requests` input name — canonical is `detect_pr_enabled`
- Semantic `findings[]` attributed to detect scripts — detect emits mechanical facts only ([CONTEXT.md](CONTEXT.md))
- Separate finalize matrix job under caller — finalize runs inside `ci-loop-agent`
- "SHA advances on REJECT" — `last_sha` uses `metadata` mode on REJECT; see Retry Policy in [loop-engineering-design.md](loop-engineering-design.md)

## Architecture diagram rule

Draw the full stack once in [loop-engineering-design.md — Workflow Architecture Diagram](loop-engineering-design.md#workflow-architecture-diagram). Other docs link to that section instead of redrawing ASCII or mermaid graphs. The [Overview](loop-event-matrix.md#overview) of the event matrix is a different graph: it shows which event leads to which loop, not the jobs of a run.
