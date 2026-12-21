# Waza Quickstart

本書は、Waza でスキルを評価する最小のワークフローを示す。
詳細をすべて読まずに素早くセットアップしたい場合に使う。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                      |
| ---------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-21 | 本文を日本語化 (見出しは英語のまま、事実・判断の変更なし)                                                                                                                                                                                                                                                                                   |
| 2026-12-20 | スキルのパスを実配置に修正 (`.github/skills` → APM の展開先 `.claude/skills`、ソースは `.apm/packages/<package>/.apm/skills/`)。前提に mise 固定版 (v0.42.5、2026-12-20 時点の最新) を追記。[Waza CLI リファレンス](https://microsoft.github.io/waza/reference/cli/) (v0.42.5、2026-12-10 時点) で `waza check` / `waza run` の引数を確認。未検証項目なし |
| 2026-05-16 | 初版作成 (git 履歴上の作成日)                                                                                                                                                                                                                                                                                                                             |

## Overview

目的:

- スキルの準備状況チェックを実行する。
- `eval.yaml` から評価スイートを実行する。

## Prerequisites

- Waza CLI がインストール済みである (`mise.toml` で `github:microsoft/waza` v0.42.5 に固定。初回実行時に遅延インストールされる)。
- 対象スキルに `SKILL.md` がある。
- 評価ファイルがある:
  - `eval.yaml`
  - `evals/tasks/` 内に少なくとも 1 つのファイル

## Quick Steps

1. スキルのルートへ移動する (APM はスキルを `.claude/skills/` と `.agents/skills/` に展開する。編集は `.apm/packages/<package>/.apm/skills/` 配下のソースで行う)。

```bash
cd .claude/skills
```

2. 準備状況を確認する。

```bash
waza check <skill-name>
```

3. 対象スキルへ移動する。

```bash
cd <skill-name>
```

4. 評価を実行する。

```bash
waza run eval.yaml
```

## Minimal Success Criteria

- `waza check` が、仕様が有効でスキーマエラーがないと報告する。
- `waza run eval.yaml` が少なくとも 1 つのタスクを検出し、完了する。

## Common Failures

1. タスクファイルが一致しない。

症状:

- `no test files matched patterns: [evals/tasks/*.yaml]`

対処:

- `evals/tasks/` 配下にタスクファイルを少なくとも 1 つ追加する。
- `eval.yaml` の glob がファイルパスに一致することを確認する。

2. eval のスキーマエラー。

対処:

- `eval.yaml` に必須セクションがあることを確認する。
- [waza-eval-templates.md](./waza-eval-templates.md) の例と比較する。

## Next Reading

- [waza-capabilities.md](./waza-capabilities.md)
- [waza-eval-templates.md](./waza-eval-templates.md)
