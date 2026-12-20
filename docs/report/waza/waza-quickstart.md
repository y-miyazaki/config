# Waza Quickstart

This quickstart shows the minimum workflow to evaluate a skill with Waza.
Use this page when you want a fast setup without reading all details.

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                      |
| ---------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-20 | スキルのパスを実配置に修正 (`.github/skills` → APM の展開先 `.claude/skills`、ソースは `.apm/packages/<package>/.apm/skills/`)。前提に mise 固定版 (v0.42.5、2026-12-20 時点の最新) を追記。[Waza CLI リファレンス](https://microsoft.github.io/waza/reference/cli/) (v0.42.5、2026-12-10 時点) で `waza check` / `waza run` の引数を確認。未検証項目なし |
| 2026-05-16 | 初版作成 (git 履歴上の作成日)                                                                                                                                                                                                                                                                                                                             |

## Overview

Goal:

- Run readiness checks for a skill.
- Run an evaluation suite from `eval.yaml`.

## Prerequisites

- Waza CLI is installed (pinned in `mise.toml` as `github:microsoft/waza` v0.42.5; installed lazily on first run).
- Target skill has `SKILL.md`.
- Evaluation files exist:
  - `eval.yaml`
  - at least one file in `evals/tasks/`

## Quick Steps

1. Move to the skills root (APM deploys skills to `.claude/skills/` and `.agents/skills/`; edit the source under `.apm/packages/<package>/.apm/skills/`).

```bash
cd .claude/skills
```

2. Check readiness.

```bash
waza check <skill-name>
```

3. Move to the target skill.

```bash
cd <skill-name>
```

4. Run evaluation.

```bash
waza run eval.yaml
```

## Minimal Success Criteria

- `waza check` reports valid spec and no schema errors.
- `waza run eval.yaml` finds at least one task and completes.

## Common Failures

1. No task files matched.

Symptom:

- `no test files matched patterns: [evals/tasks/*.yaml]`

Fix:

- Add at least one task file under `evals/tasks/`.
- Confirm the glob in `eval.yaml` matches the file path.

2. Eval schema error.

Fix:

- Ensure required sections exist in `eval.yaml`.
- Compare with examples in [waza-eval-templates.md](./waza-eval-templates.md).

## Next Reading

- [waza-capabilities.md](./waza-capabilities.md)
- [waza-eval-templates.md](./waza-eval-templates.md)
