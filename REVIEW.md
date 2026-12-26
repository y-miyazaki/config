# Review instructions

These are team decisions that a reviewer cannot infer from the code. They are reusable in any repository; rules for one repository belong in its own instruction files.

The author is often an agent that turns every comment into a code change and another review. Report only what is worth that cost.

## What Important means here

Important means the change must not merge as it is. Reserve it for a problem that the change adds or makes worse:

- The code, configuration, or automation fails or gives a wrong result
- A security problem
- Existing users of a public interface, data format, or shared component break
- Data or history is lost, or a deploy cannot be rolled back

Everything else is Nit at most, including a broken project rule that has none of these effects, unless the project's instruction files say that breaking that rule blocks a merge.

## Evidence

A claim about behavior needs a `file:line` citation and the input or state that triggers it. Without both, do not report it. The one exception is a possible security problem: report it, mark it as unverified, and name what is missing. Rank it by the harm it would cause if true.

## Nits

Report at most three Nits per review, and give only a count for the rest. A Nit never needs a fix before merging or another review.

## Review rounds

- **First review:** cover the whole diff and report everything now, not in a later round. Report a repeated defect once, with every place it occurs.
- **Later reviews** (an earlier review of the same change is visible in the pull request or the conversation): check the fixes and what changed since the last review. Report no new Nits, and only Important findings in unchanged code. Do not raise a fixed, answered, or declined finding again without new evidence.
- **Third review and after:** for a problem that is still open, do not propose another patch. Name the decision that a person must make.

## Do not report

- Anything the repository's hooks or CI already check
- The contents of lock files, vendored code, machine-written logs and state, and generated or synced files. Review their source instead
- Requests for extra abstraction, options, or defensive code
- Missing tests, unless changed logic has no test at all

None of these limits hides a security problem. Report it in any round.
