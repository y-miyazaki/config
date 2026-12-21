# Waza Eval Templates

本書は、`eval.yaml` とタスク YAML ファイルの最小テンプレートを示す。
これらを出発点とし、対象スキルの領域に合わせてグレーダーを絞り込む。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| ---------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-21 | 本文を日本語化 (見出しは英語のまま、事実・判断の変更なし)                                                                                                                                                                                                                                                                                                                                                                                                          |
| 2026-12-20 | v0.42.5 の [CLI リファレンス](https://microsoft.github.io/waza/reference/cli/) (2026-12-10 時点) に合わせてコマンド表を更新: ダッシュボード起動を `waza dashboard` から `waza serve` に修正、`waza preflight` / `waza gate` を追加、`waza run --engine` を追記。スキルのパスを `.claude/skills` に修正。テンプレートはリポジトリの `agent-skills-review/eval.yaml` と一致することを確認。未検証: `waza tokens compare main --threshold 10` のフラグ (サブコマンドの存在のみ確認) |
| 2026-05-16 | 初版作成 (git 履歴上の作成日)                                                                                                                                                                                                                                                                                                                                                                                                                                                    |

## Minimal eval.yaml

```yaml
name: my-skill-eval
skill: my-skill
version: "1.0"

config:
  trials_per_task: 5
  timeout_seconds: 180
  parallel: false
  executor: mock
  model: claude-sonnet-4-20250514

metrics:
  - name: task_completion
    weight: 1.0
    threshold: 0.8
    description: Verify task execution completes successfully.

graders:
  - type: code
    name: has_output
    weight: 1.0
    config:
      assertions:
        - "len(output) > 0"
  - type: text
    name: no_error_markers
    weight: 0.5
    config:
      regex_not_match:
        - "(?i)error|failed|exception"
  - type: behavior
    name: bounded_runtime
    weight: 0.5
    config:
      max_tool_calls: 30
      max_tokens: 120000
      max_duration_ms: 180000

  # Optional LLM-as-Judge (Prompt grader)
  # - type: prompt
  #   name: quality_gate
  #   weight: 0.5
  #   config:
  #     prompt: |
  #       Review the response for correctness, clarity, and completeness.
  #       Call set_waza_grade_pass if acceptable; otherwise set_waza_grade_fail with reasons.
  #     model: claude-sonnet-4-20250514

tasks:
  - "evals/tasks/*.yaml"
```

## Minimal Task File

Path example: `evals/tasks/basic.yaml`

```yaml
id: basic-001
name: Basic trigger test
description: Verify the skill is invoked for an intended request.

tags:
  - trigger
  - positive

inputs:
  prompt: "Review this SKILL.md and report failed checks."

expected:
  output_contains:
    - "Checks"
  outcomes:
    - type: task_completed
```

## Template Notes

1. 高速に反復するため、まず `executor: mock` から始める。
2. `waza run --baseline` で A/B の効果を確認する予定なら、`trials_per_task: 5` に設定する。
3. まず単純なタスクを 1 つ用意し、その後にカバレッジを広げる。
4. 既定のグレーダーには `code` + `text` + `behavior` を使う。
5. `prompt` グレーダーは、専用の品質実行に限って使う (コストと実行時間が増える)。

## Validation Commands

```bash
# Readiness check
waza check <skill-name>

# Run evaluation
cd .claude/skills/<skill-name>
waza run eval.yaml
```

## Waza Command Matrix

この表は、主要な Waza コマンドと、このリポジトリでの使い方をまとめる。

| カテゴリ | Command                                   | 目的                                                                                                            |
| -------- | ----------------------------------------- | --------------------------------------------------------------------------------------------------------------- |
| 生成     | `waza init`                               | プロジェクトワークスペース (`skills/`、`evals/`、CI ワークフロー) を初期化する。                                |
| 生成     | `waza new skill`                          | `SKILL.md` と eval の雛形を作成する (project/standalone モード)。                                               |
| 生成     | `waza new eval`                           | 既存の `SKILL.md` のトリガー定義から eval スイートの雛形を作成する。                                            |
| 生成     | `waza new task from-prompt`               | 実際のプロンプト実行を記録し、タスク YAML を生成する。                                                          |
| 生成     | `waza suggest`                            | LLM でテストケース、グレーダー、フィクスチャを提案する (`--dry-run`/`--apply`)。                                |
| 実行     | `waza preflight`                          | エージェント、モデル、グレーダーを実行せず、eval ファイルをオフラインで検証する。                               |
| 実行     | `waza run`                                | `--engine`、`--parallel`、`--baseline`、`--trials`、`--cache` などのオプションを付けて `eval.yaml` を実行する。 |
| 実行     | `waza grade`                              | バリデーター/グレーダーの更新後に、既存の `results.json` 成果物を再採点する。                                   |
| 分析     | `waza compare`                            | 複数の結果ファイルを比較し、合格率/タスク単位の差分を示す。                                                     |
| 分析     | `waza coverage`                           | スキルと eval のカバレッジグリッドを生成する (Markdown/HTML/JSON)。                                             |
| 分析     | `waza gate`                               | 結果ファイルをベースラインと比較し、回帰ポリシーを強制する (CI 終了コード)。                                    |
| 品質     | `waza check`                              | 提出前の準備状況チェック (トリガー/メタデータ/仕様/トークン/eval のチェック)。                                  |
| 品質     | `waza tokens count`                       | スキルと関連 Markdown ファイルのトークン使用量を計測する。                                                      |
| 品質     | `waza tokens compare main --threshold 10` | `main` に対するトークン予算の差分を比較する。                                                                   |
| 品質     | `waza tokens suggest`                     | トークン削減の機会を提案する。                                                                                  |
| 拡張     | `waza quality`                            | スキル出力に対する、助言的な LLM-as-Judge 品質スコアリング。                                                    |
| 拡張     | `waza serve`                              | 傾向と差分を可視化するローカルダッシュボードサーバーを起動する (オプトインの Lab は `--lab`)。                  |

## Command Policy In This Repository

`agent-skills-review` には次のコマンド方針を適用する。

- 必須チェック: `waza check`, `waza run`, `waza tokens count`
- 任意チェック: `waza quality`, `waza grade`, `waza compare`, `waza coverage`, `waza tokens compare`, `waza tokens suggest`
- ワークフロー補助: `bash .claude/skills/agent-skills-review/scripts/validate_waza.sh <skill-name>` で必須チェックを 1 コマンドで実行する

調査の深さが必要な場合 (回帰分析、カバレッジ計画、助言的な品質スコアリング) に任意チェックを使う。

## Related Docs

- [waza-quickstart.md](./waza-quickstart.md)
- [waza-capabilities.md](./waza-capabilities.md)
