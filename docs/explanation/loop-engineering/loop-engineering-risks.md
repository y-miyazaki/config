# Loop Engineering Risks

Known cross-cutting risks of the self-built Loop Engineering platform: behavior that is accepted on purpose or that can surprise a maintainer. Per-loop gaps live in each workflow design doc's `Unhandled cases`; caller wiring risks live in the [Loop Caller Reusable Workflow Design](loop-caller-reusable-design.md) Risk Register.

**Status:** Maintained. Add a row when a change introduces behavior a maintainer must know about; remove it when the cause is gone.

## How to read this page

| Column      | Meaning                                                                      |
| ----------- | ---------------------------------------------------------------------------- |
| Condition   | When the risk shows up                                                       |
| Effect      | What the loop does                                                           |
| Recovery    | How the platform or a maintainer gets back to normal                         |
| Disposition | `Accepted` (kept by design) or `Open` (a change is possible but not planned) |

## Risks

| Risk                                      | Condition                                                                                                                                                        | Effect                                                                                                                                                                                                   | Recovery                                                                                      | Disposition |
| ----------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------- | ----------- |
| Target ref no longer resolves             | A PR head is force-pushed between `detect` and the agent job, so the commit `detect` recorded cannot be resolved (`target_tree_resolve` returns 2)               | The agent job fails with `Cannot resolve the target ...`; no change is produced. A normal push does not trigger it (`fetch-depth: 0`)                                                                    | The next scan admits the new head through the gate. No manual action                          | Accepted    |
| Fork PRs are never processed              | The PR head repository differs from the base repository (`isCrossRepository`)                                                                                    | `loop-detect` drops it while listing PRs (a named PR logs a notice); on the entity path the gate refuses with `head_untrusted`                                                                           | None by design: a fork PR needs a maintainer to push the branch into the repository           | Accepted    |
| Skip reasons and Bot detection changed    | A run is refused by the admission gate                                                                                                                           | Run log records `actor_untrusted`, `already_reviewed`, `pr_draft`, `pr_wip_title`, `pr_label`, `pr_bot_author`, `head_untrusted`; an actor counts as a Bot by type or by login (`[bot]`, `-bot`, `app/`) | Update any dashboard or query that filters run-log `reason` values                            | Accepted    |
| Run log and state grow the `main` history | A scheduled loop skips every tick (for example an open `circuit_breaker`), and each skip is recorded as a run-log commit on the state branch (`main` by default) | Many `chore(loop): append run log` and `update state` commits; one stuck circuit breaker dominates                                                                                                       | Reset the stuck target's `consecutive_failures`. Recording every skip is the specified design | Accepted    |
| State branch shares the trusted branch    | `state_branch` is the same branch as the code the jobs run                                                                                                       | State writes and code history interleave; moving state to a dedicated branch needs a separate `trusted_ref`                                                                                              | None planned                                                                                  | Open        |

## Related

- [Loop Engineering Design](loop-engineering-design.md) — design invariants (admission gate, trusted ref)
- [Multi-Branch Loops Design](multi-branch-loops-design.md) — trusted ref and data-source ownership
- [Loop Caller Reusable Workflow Design](loop-caller-reusable-design.md) — caller wiring Risk Register
