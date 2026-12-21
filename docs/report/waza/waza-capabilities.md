# Waza Capabilities In This Repository

本書は、Waza にできること、Waza 単体ではできないこと、このリポジトリでの効果的な使い方をまとめる。
内容は、Waza 公式ドキュメントと、このワークスペースで確認したコマンドの挙動に基づく。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 2026-12-21 | 本文を日本語化 (見出しは英語のまま、事実・判断の変更なし)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| 2026-12-20 | v0.42.5 (mise 固定版、[CLI リファレンス](https://microsoft.github.io/waza/reference/cli/) 2026-12-10 時点の最新) に合わせて更新: スキルのパスを `.claude/skills` に修正、executor を `--engine` (`copilot-sdk` / `mock` / `harbor`) で上書き可能になった点、eval 探索 (`.waza.yaml` の `paths.evals` 優先、スキル直下 `eval.yaml` は legacy fallback)、v0.38〜v0.42 の追加機能 (`waza preflight` / `gate` / `adversarial` / `assure` / `runner`、署名付き実行 provenance など。[v0.40.0](https://microsoft.github.io/waza/releases/v0-40-0/) 2026-11-04、[v0.41.0](https://microsoft.github.io/waza/releases/v0-41-0/) 2026-11-13、[0.42.x 解説](https://techcommunity.microsoft.com/blog/azuredevcommunityblog/waza-0-42-x-making-agent-evaluations-easier-to-trust/4578750) 2026-12-03) を追記。未検証: GitHub の CHANGELOG.md は取得制限で未読、v0.42.3〜v0.42.5 の個別変更 |
| 2026-05-16 | 初版作成 (git 履歴上の作成日)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |

## Overview

Waza は AI エージェントスキルの評価フレームワークである。
スキルが意図どおりに呼び出されるか、出力が客観的な品質チェックを満たすかを検証できる。

主な価値:

- スキルの品質チェックを、繰り返し実行できる YAML ベースの評価にする。
- 決定的なチェックと主観的なチェックを分離する。
- `mock` で評価ループを素早く回し、その後に実 executor で検証する。

## Prerequisites

- Waza CLI がインストール済みで PATH 上にある (`mise.toml` で `github:microsoft/waza` v0.42.5 に固定)。
- `SKILL.md` を含むスキルディレクトリがある。
- 評価ファイル:
  - `eval.yaml`
  - `evals/tasks/*.yaml`
  - 任意で `evals/fixtures/` 配下のフィクスチャ

推奨するバージョン管理:

- 評価の実行前にバージョンを確認する:

```bash
waza --version
```

## Architecture And Design

Waza は 3 層でスキルを評価する。

1. Inputs:

- `eval.yaml`: スイート全体の設定、メトリクス、グレーダー、タスクの glob。
- task files: シナリオ単位の入力と期待値。
- fixtures: 任意のテスト入力。

2. Executor:

- `mock`: グレーダーとタスクを設計するための高速なフィードバックループ。
- `copilot-sdk`: 実モデルでの実行 (v0.42.1 以降は Copilot SDK v2 とバンドル済みランタイムを使用。モデル/プロバイダーの課金が発生する場合がある)。
- `harbor`: エクスポートしたデータセットを Harbor ジョブとして実行し、取り込んだ証跡を eval 本来のグレーダーで採点する (`waza run --engine harbor`)。
- エンジンは `eval.yaml` の `config.executor` で決まり、`waza run --engine <engine>` で上書きできる。

3. Outputs:

- タスクごとのグレーダー結果。
- 集計スコアと合否サマリー。

記事とドキュメントからの設計指針:

- 客観的なグレーダー (テキスト/ファイル/diff/挙動) を中核に置く。
- プロンプトベースの主観的採点は、客観的チェックでは足りない箇所に限って使う。

## What Waza Can Do

- `waza check` でスキルパッケージの準備状況を検証する。
- 準備状況の出力でトークン予算と仕様準拠を強制する。
- `eval.yaml` の存在とスキーマの妥当性を検出する。
- `waza run eval.yaml` で評価スイートを実行する。
- 設定したグレーダーとメトリクスでタスクを採点する。
- スキル品質の反復改善ループを支援する。
- トークン分析と最適化のヒントを提供する (`waza tokens ...`)。
- 有料実行の前に eval ファイルをオフラインで検証する (`waza preflight`)、ベースライン結果ファイルに対して回帰ポリシーを強制する (`waza gate`)、adversarial / assurance コマンドを実行する (`waza adversarial`, `waza assure`) — v0.38〜v0.39 で追加。
- 署名付きの実行 provenance バンドルを出力し、リソース予算 (実行時間、モデルのターン数、ツール呼び出し数) を強制する — v0.42.0 で追加。

便利なコマンド:

```bash
# Readiness and static quality checks
waza check <skill-path>

# Execute evaluation suite
waza run eval.yaml

# Token analysis helpers
waza tokens count <path>
waza tokens suggest <path>
```

このリポジトリのワークフローでは、次のチェックを既定とする。

- 必須: `waza check <skill-path>`、`waza run eval.yaml`、`waza tokens count <SKILL.md>`
- 任意: 助言的な内容フィードバックには `waza quality <skill-path>`
- 任意: 保存済みの実行成果物を採点する場合のみ `waza grade eval.yaml --results <results.json>`

## What Waza Does Not Do Alone

- 不十分な要件から、良いタスクファイルを自動で作ることはない。
- ドメイン固有の lint/test/build パイプラインの代わりにはならない。
- 適切に設計されたグレーダーがなければ、ビジネス上の正しさは保証されない。
- executor を自動選択することはない。`waza run --engine` で上書きしない限り、エンジンは `eval.yaml` の `config.executor` で決まる (v0.42.5)。
- glob パターンが何にも一致しない場合に、欠けているタスクファイルを推測することはない。

> NOTE: スキルの評価スイート (`eval.yaml` と `evals/tasks/`) は、まだ CI ワークフローでは実行していない。Waza 単体ではゲートとして不十分と判断しており、CI への組み込みは見送っている。将来再検討する可能性がある。

このリポジトリで見られた失敗パターンの例:

- `no test files matched patterns: [evals/tasks/*.yaml]`
- 対処: `evals/tasks/` 配下に有効なタスク YAML を少なくとも 1 つ作成する。

## Implementation Details In This Repository

`agent-skills-review` まわりの現在の使い方:

スキルは `.apm/packages/<package>/.apm/skills/` 配下で作成し、APM が `.claude/skills/` と `.agents/skills/` に展開する。現在 10 個のスキルが `eval.yaml` を持つ (例: `agent-skills-review`、`go-review`、`terraform-review`、`docs-updater`)。

- スキルの準備状況:

```bash
cd .claude/skills
waza check agent-skills-review
```

- eval の実行:

```bash
cd .claude/skills/agent-skills-review
waza run eval.yaml
```

- 空スイートのエラーを避けるために必要な構成:
- `eval.yaml` に有効なタスク glob を含める。
- その glob が少なくとも 1 つのタスクファイルに一致する。
- eval の探索: `waza check` は `.waza.yaml` (`paths.evals` / `files.evalFile`) を優先し、スキル直下の `eval.yaml` は legacy fallback として扱う。このリポジトリには `.waza.yaml` がなく、スキル直下の `eval.yaml` に依存している。

推奨する作業ループ:

1. `waza check` でパッケージ/準備状況の問題を確認する。
2. ハードエラー (スキーマ、欠落ファイル、トークン上限) を先に直す。
3. `waza run eval.yaml` を実行し、タスクごとの結果を確認する。
4. グレーダーとタスクデータを反復して絞り込む。

## Testing And Validation

ドキュメントとワークフローの検証コマンド:

```bash
# Validate markdown docs in this repository
bash .claude/skills/markdown-validation/scripts/validate.sh

# Validate target skill readiness
cd .claude/skills
waza check agent-skills-review

# Run target evaluation suite
cd .claude/skills/agent-skills-review
waza run eval.yaml
```

## Troubleshooting

よくある問題と対処:

1. 評価スイートは見つかるが、実行がすぐに失敗する。

- 原因: `eval.yaml` のタスク glob が 0 件のファイルに一致している。
- 対処: 設定したパス配下にタスクファイルを追加する。

2. `waza check` は仕様を通過するが、準備スコアが低いままである。

- 原因: `SKILL.md` に助言的/内容品質の指摘がある。
- 対処: description のトリガー、ルーティングの明確さ、例、トークン予算への適合を改善する。

3. `eval.yaml` でスキーマエラーが出る。

- 原因: 必須セクションが欠けている (例: 現行ツールチェーンの期待するメトリクス)。
- 対処: 公式の eval 仕様の例に合わせて再実行する。

## References

- Waza repository: https://github.com/microsoft/waza
- Waza docs site: https://microsoft.github.io/waza/

## Related Docs In This Repository

- [waza-quickstart.md](./waza-quickstart.md)
- [waza-eval-templates.md](./waza-eval-templates.md)
