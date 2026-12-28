# Output Format Specification

```markdown
## Merged

| PR | Update | Version | Basis |
| --- | --- | --- | --- |

## Held

| PR | Update | Current -> New | Reason |
| --- | --- | --- | --- |

## Not Confirmed

- <PR>: <what could not be read, or which operation failed>
```

- Put every held PR in `Held`, every run, and mark major updates as such.
- In `survey` mode, title the first table `Safe to Merge`.
- When no PR is in scope, say so instead of empty tables.
