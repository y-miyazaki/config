# Dependency PR Merge Checklist

## Scope (SCOPE)

- SCOPE-01 (MUST): The PR author is the Renovate app (`app/renovate`) or the bot account the repository runs Renovate as; a branch name, label or title that looks like Renovate does not count. Every other PR is out of scope, including chore PRs of other bots
- SCOPE-02 (MUST): The branch is in the target repository and the PR is not a draft

## Mechanical Checks (GATE)

- GATE-01 (MUST): Every check run and commit status has finished; each concluded success, neutral or skipped, and at least one succeeded. On a head pushed a moment ago the checks may not have started: wait until every check that ran on the previous head is present on the new one. A PR without checks is held
- GATE-02 (MUST): No commit comes from a person
- GATE-03 (MUST): No major update, judged from the old and new versions in the diff, including any one member of a grouped PR. Report it for the user to decide, and never merge or automerge it
- GATE-04 (MUST): No update that a consumer hold rule forbids
- GATE-05 (MUST): No change to CODEOWNERS, branch protection, agent settings, workflow permissions or triggers, secrets handling, or executed scripts. The version, digest or checksum value that the update itself replaces is not such a change, wherever it sits

## Merge (MERGE)

- MERGE-01 (MUST): The merged head is the reviewed head: pass the reviewed commit SHA to the merge command (`gh pr merge --match-head-commit <sha>`). An approval names the same SHA (`commit_id` of the create-review API: `gh api repos/{owner}/{repo}/pulls/<number>/reviews -f event=APPROVE -f commit_id=<sha>`), because `gh pr review --approve` approves whatever the head is at that moment
- MERGE-02 (MUST): The PR is mergeable without bypassing any protection (no `--admin`) and merges now, not later (no `--auto`). While the forge still reports mergeability as unknown, re-read it within the wait limit instead of deciding. A PR that only lacks a required approval, in a run without `approve`, is held with that reason
- MERGE-03 (MUST): The checks ran on a base that includes every earlier merge of this run; commits that reached the base branch any other way do not count. Otherwise, unless the PR body says Renovate rebases whenever the PR is behind the base branch, tick the rebase/retry checkbox in the PR body (change nothing else in the body; never update the branch yourself, a commit that is not Renovate's fails GATE-02), then wait for a Renovate head that contains the new base and for its checks to finish. Waiting costs nothing, so wait up to the limit before holding the PR
