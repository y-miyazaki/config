# Dependency PR Merge Checklist

## Scope (SCOPE)

- SCOPE-01 (MUST): The author is Renovate; every other PR is out of scope, including chore PRs of other bots
- SCOPE-02 (MUST): The branch is in the target repository and the PR is not a draft

## Mechanical Checks (GATE)

- GATE-01 (MUST): Every check run and commit status has finished and succeeded; a PR without checks is held
- GATE-02 (MUST): No commit comes from a person
- GATE-03 (MUST): No major update, including any one member of a grouped PR
- GATE-04 (MUST): No update that a consumer hold rule forbids
- GATE-05 (MUST): No change to CODEOWNERS, branch protection, agent settings, workflow permissions or triggers, secrets handling, or executed scripts

## Merge (MERGE)

- MERGE-01 (MUST): The merged head is the reviewed head
- MERGE-02 (MUST): The PR is mergeable without bypassing any protection
