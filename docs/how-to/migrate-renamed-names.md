# Migrate to the renamed workflows, actions and scripts

The release after v1.10.5 renames public workflows, composite actions, example templates and scripts so that every name states its domain first (domain first, then verb). No alias is kept for an old name: a caller that still uses one fails to resolve it when it moves to the new commit SHA. Change the name and the SHA in the same commit.

## Reusable workflows

| Old name (v1.10.5)                 | New name                                | Interface change                                              |
| ---------------------------------- | --------------------------------------- | ------------------------------------------------------------- |
| `ci-vsix-audit.yaml`               | `ci-vscode-extensions-audit.yaml`       | None (same inputs)                                            |
| `ci-vscode-extensions-update.yaml` | `ci-vscode-extensions-update-pins.yaml` | `config_files` is optional; empty uses the standard locations |

Example:

```yaml
# before
uses: y-miyazaki/config/.github/workflows/ci-vsix-audit.yaml@<old SHA>
# after
uses: y-miyazaki/config/.github/workflows/ci-vscode-extensions-audit.yaml@<new SHA>
```

## Composite actions

| Old name (v1.10.5)                    | New name                                |
| ------------------------------------- | --------------------------------------- |
| `actions/detect-codeql-support`       | `actions/codeql-detect-support`         |
| `actions/detect-sarif-upload-support` | `actions/sarif-upload-detect-support`   |
| `actions/install-github-release`      | `actions/github-release-install`        |
| `actions/vscode-extensions-update`    | `actions/vscode-extensions-update-pins` |

Inputs and outputs of these actions are unchanged. The new `actions/vscode-extensions-audit` holds the audit logic that was inline in `ci-vsix-audit.yaml`.

## Example templates (`.github/workflows/example/`)

Copy the new file and delete the old one. The workflow `name:` changes with the file name, so update anything that refers to it (`workflow_run` lists, branch protection checks, badges).

| Old name                                                                                                                                                            | New name                                   |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------ |
| `on-ci-push-<x>.yaml` (`apm-audit`, `aqua-update-checksum`, `github-actions-workflow`, `go`, `markdown`, `mise-update-lock`, `nodejs`, `shell-script`, `terraform`) | `on-ci-<x>.yaml`                           |
| `on-ci-vscode-extensions-update.yaml`                                                                                                                               | `on-ci-vscode-extensions-update-pins.yaml` |
| `on-cd-wd-application-ecs-dev.yaml`                                                                                                                                 | `on-cd-aws-ecs.yaml`                       |
| `on-cd-wd-go-releaser.yaml`                                                                                                                                         | `on-cd-go-releaser.yaml`                   |

A caller whose `name:` was `on-ci-push-markdown` and is listed in a `workflow_run` trigger (for example the ci-sweeper loop) must list `on-ci-markdown` instead. The `push` segment is gone because the trigger is stated in the `on:` block, not in the name.

## Scripts

Scripts that are called by path (for example from a Makefile or a deploy job) moved into `scripts/terraform/aws/` and `scripts/db/`:

| Old path                                                 | New path                                                 |
| -------------------------------------------------------- | -------------------------------------------------------- |
| `scripts/terraform/aws_architecture_generate_diagram.sh` | `scripts/terraform/aws/generate_architecture_diagram.sh` |
| `scripts/terraform/aws_<name>.sh` (all other `aws_*`)    | `scripts/terraform/aws/<name>.sh`                        |
| `scripts/terraform/files/aws_init_state/`                | `scripts/terraform/aws/files/init_state/`                |
| `scripts/db/aws_schemaspy.sh`                            | `scripts/db/run_schemaspy.sh`                            |

`<name>` is the old file name without the `aws_` prefix: `delete_quicksight_namespace`, `deploy_ecs_scheduled_task`, `deploy_ecs_service`, `deploy_sam`, `get_ecs_container_sights`, `get_sqs_dlq_info`, `get_version`, `get_vpc_info`, `init_state`, `upload_ecr`. Options and behavior are unchanged.

## Behavior changes to check

- **VS Code extension update and audit read entries through one shared reader.** An entry that is not `publisher.name` or `publisher.name@version` (for example `${localEnv:X}`) now fails the run instead of being skipped.
- **The update workflow only reads `customizations.vscode.extensions` and `recommendations`.** A pin under another key is no longer updated.
- **Several entries on one line cannot be rewritten.** The update reports `could not rewrite` and exits with the unresolved-pins failure; put one entry per line.
- **The update action now needs Node.js on the runner** (GitHub-hosted runners have it).

## New in the same release

- `example/` now has a template for every reusable `ci-*` / `cd-*` workflow except `ci-loop-agent`, which only the loop callers use.
- `on-ci-*` callers gained `workflow_dispatch`, except the ones that write to branches they did not create.
