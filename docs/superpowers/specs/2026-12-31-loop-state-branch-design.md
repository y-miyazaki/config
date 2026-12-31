# Loop State Branch Design

Status: draft, waiting for approval. Nothing in this document is implemented.

## Intent

Loop state and the run log live in `.loop/` on `main`. Every run commits there: about 390 commits from 2026-12-02 to 2026-12-31 touch `.loop/`. They hide the real history, move `main` under open work, and need a bot that bypasses the pull request rule of `main`.

After this change the state lives on its own branch, `loop-state`. Nobody merges it, and only the loops write to it.

## Goals

- `main` receives no state, run log or ledger commit.
- The branch needs no upkeep after it is created.
- Code that runs with a write token still comes from a trusted branch.

## Non-goals

- Changing the format of the state files, the run log or the ledgers.
- Compacting the history of the branch. The run log already drops entries after 30 days.
- Removing the state PR fallback for blocked pushes. It stays for consumers that keep the state on a protected branch.

## Approaches

| Approach                                      | Trade-off                                                                                                                                             | Decision |
| --------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| Orphan branch `loop-state` with only `.loop/` | No shared history with `main`, so it cannot be merged by accident and holds no stale code. The code checkout must stop using the state branch         | Chosen   |
| Branch cut from `main`                        | Works without a code change at first. It keeps a copy of all code that gets older every day, and privileged jobs of PR events would run that old code | Rejected |
| Actions cache or artifacts                    | No commits at all. Entries expire, and losing a cursor or a failure counter is not acceptable                                                         | Rejected |

## Design

- **Code and state are separate.** On a `pull_request*` event the jobs with a write token check out `inputs.state_branch` today, because it is also the trusted code branch. An orphan branch has no detect scripts. These checkouts use `github.event.repository.default_branch` instead. Other events keep their current ref.
- **No new input.** `state_branch` keeps its name and now means only where the state lives. Its description, the trusted ref section of the multi-branch design and the rule in `.github/workflows/CLAUDE.md` change in the same commit.
- **A consumer that keeps the state on its default branch sees no difference.** A consumer whose `state_branch` is another branch gets the code of the default branch on PR events. The release notes state this.
- **The loop actions stay as they are.** `state_snapshot.sh` already reads `origin/<state_branch>`, and `write_state.sh`, `append.sh` and `loop-state-promote` already fetch and push the branch they are given.
- **One script reads the checked-out run log.** `scripts/self/loop/list_triage_issues.sh`, run by the `list` job of `on-loop-github-issue-triage.yaml`, reads `.loop/loop-run-log.md` from the working tree and skips a missing file without a message. On `loop-state` that would turn off its `TRIAGE_FAIL_MAX` cap. The job reads the log from `origin/loop-state` instead, and a log that cannot be read stops the job.
- **Missing branch.** The snapshot treats a branch that does not exist as a first run. A wrong name would therefore reset every cursor and failure counter without an error. The branch is created before any caller points to it, and a Bats case pins that all callers and `on-loop-state-promote.yaml` name the same branch.
- **Protection.** A ruleset for `loop-state` blocks deletion and force pushes. Direct pushes stay allowed, so the state push no longer needs a bypass.

## Rollout

1. Release the checkout change, and make the triage `list` job read the log from the state branch. State still lives on `main`, so nothing else changes.
2. Create `loop-state` as an orphan branch from the `.loop/` files of `main`, then add the ruleset.
3. In one commit, point the callers and `on-loop-state-promote.yaml` to `loop-state` and delete the `.loop/` state files from `main`. The Bats case that compares the committed state files with the callers changes in the same commit.

No loop may write between the copy in step 2 and the push of step 3: the update would stay on `main` and be lost. Disable the `on-loop-*` workflows for that time, wait until running ones finish, and compare `.loop/` of both branches before the push. To roll back, copy `.loop/` back and revert the commit of step 3.

## To verify during the build

- A step that runs after the state write must not need repository files: the write switches the working tree to the state branch, which then holds only `.loop/`.
- The finalize hook and the ledgers (`finalize_commit_paths`) work when the state branch has no other file. Existing Bats fixtures use a state branch that also holds code.
- A `pull_request_target` close event promotes a pending cursor on the orphan branch.
