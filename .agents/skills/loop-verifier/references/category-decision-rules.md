# Decision Rules

Decides what becomes a REJECT. [common-checklist.md](common-checklist.md) owns the gates; the caller owns the domain criteria.

## What blocks

REJECT only for a blocker:

- A gate in [common-checklist.md](common-checklist.md) fails.
- A caller criterion is broken. An unmet APPROVE condition is a broken criterion, also when no REJECT line names it.
- The change adds a factual error: a path, command, API, or statement that the repository contradicts.
- On a retry, a prior open rejection is still unfixed.

Everything else is a note: style, preference, optional improvement, or remaining risk. Put a note in `reason` and still APPROVE.

## What you cannot confirm

- Read the diff, the repository, and the supplied context before you call something unverified. "Not verified" is never an `issue` by itself.
- When a criterion needs information you do not receive (the maker's own report, the PR body, commands the maker ran), name the criterion in `reason` and do not REJECT for it.
- Fail closed instead (REJECT) for the gates SCOPE-01, INTENT-01, HONEST-01, and SECRET-01, and for tests that the rubric requires but that cannot run.

## Modes

The prompt names the mode and the attempt number.

| Mode                       | What to do                                                                                                                                                                                                  |
| -------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| INITIAL                    | No checker has judged this branch yet. Read the whole diff and check every gate and criterion before you decide. Report every blocker in one verdict; do not stop at the first one or keep one for later    |
| REGRESSION                 | Check each prior open rejection, then this attempt's delta for new factual errors. A blocker that an earlier check missed is still a REJECT. Do not look for new notes, and do not reopen a fixed rejection |
| Last attempt (either mode) | Keep the same bar. No retry follows, so on REJECT write `issue` and `fix` for the person who takes over: what is still wrong, and which change or decision is needed                                        |

Why: each REJECT costs a full maker and checker run, and the attempts are limited.

## Reports that list findings

When the changed file is a list of findings and only some of them fail, name each failing finding in `issue` and ask in `fix` to remove or correct only those. The maker then keeps the valid ones.
