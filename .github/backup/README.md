# .github/backup

GitHub does not read this directory. It keeps ready-to-use configuration files that this repository does not enable, so that users of this repository can copy them into `.github/` when they need them.

| File             | Copy to                  | Why it is kept                                                                                                               |
| ---------------- | ------------------------ | ---------------------------------------------------------------------------------------------------------------------------- |
| `dependabot.yml` | `.github/dependabot.yml` | This repository updates dependencies with Renovate. Dependabot is kept for users who cannot use Renovate.                    |
| `mergeable.yml`  | `.github/mergeable.yml`  | Pull request title validation for the Mergeable GitHub App. It is kept for users who turn that app on; it is off by default. |

Do not delete these files only because nothing in this repository references them.
