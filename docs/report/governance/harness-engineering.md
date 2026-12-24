# Harness Engineering

本ドキュメントは、開発者がルールを事前に知らなくても、コーディング規約・セキュリティポリシー・運用規約に自動的に準拠できるようにする強制アーキテクチャを定義する。

言語固有のツールチェーンの詳細は以下を参照。

- [Harness Engineering: Go](harness-engineering-go.md)
- [Harness Engineering: Terraform](harness-engineering-terraform.md)

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| ---------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-21 | 本文を日本語化 (見出しの一部に日本語の補足を追加、事実・判断の変更なし)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| 2026-12-20 | リポジトリ実装との差分を修正: common pre-commit hooks に semgrep / ghalint / prettier / mkdocs / renovate-config-validator を追記し、配布設定に存在しない pretty-format-json を削除。commitlint は `pre-commit install --hook-type commit-msg` は実行されるが `.pre-commit-config*.yaml` の commitlint フックがコメントアウトされている (opt-in) ことを明記。Layer 1 の instructions 配置パスを `.apm/packages/<package>/.apm/instructions/` に修正。Layer 4 に `ci-security` / `ci-sast` / `ci-terraform` / `ci-apm-audit` / `ci-renovate-validate` / `ci-nodejs` / `ci-go-mutation` を追記。Pending の `apm audit --ci` を、reusable workflow `ci-apm-audit.yaml` (drift 検査は `check_drift` で opt-in、既定 off) の現状に更新し、APM v1.0.0 (2026-12-18) の評価を追記。リポジトリ定義と APM v1.0.0 リリースノートで確認。未検証: APM v1.0.0 での drift 誤検知の解消有無 |
| 2026-06-23 | 初版作成 (git 履歴上の作成日)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |

## 概要

Harness engineering は、ルールの強制を開発ワークフローの基盤に組み込み、準拠を行動ではなく構造で担保する手法である。目標は、**AI エージェントを使う開発者も手動でコードを書く開発者も、コーディング規約を読まなくても準拠したコードを生成できること**である。

これは 6 層の強制アーキテクチャで実現する。各レイヤーは、前のレイヤーが見逃した違反や開発者が回避した違反を捕捉する。Layer 1–2 は AI 支援開発にのみ適用され、手動開発では Layer 3 (pre-commit) が最初の強制ポイントとなる。

## 強制アーキテクチャ

```
┌─────────────────────────────────────────────────────────────────┐
│  Local Development Loop                                         │
│                                                                 │
│  Developer writes code                                          │
│          │                                                      │
│          ▼                                                      │
│  Layer 1: Agent Instructions  ← Guides AI code generation       │
│  (instructions.md / steering)   (AI-assisted only)              │
│          ▼                                                      │
│  Layer 2: Agent Hooks         ← Auto-format + validate          │
│  (PostToolUse / Stop)           (AI-assisted only)              │
│          ▼                                                      │
│  Layer 3: pre-commit          ← Block non-compliant commits     │
│  (commit-msg + pre-commit)      (all developers)                │
│                                                                 │
└──────────────────────────┬──────────────────────────────────────┘
                           │ push
                           ▼
┌─────────────────────────────────────────────────────────────────┐
│  Remote Verification                                            │
│                                                                 │
│  Layer 4: CI                  ← Block non-compliant merges      │
│  (GitHub Actions reusable)                                      │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────┐
│  Async / Infrastructure (independent lifecycle)                  │
│                                                                 │
│  Layer 5: Renovate            ← Automated dependency governance │
│  (Shared policy presets)        Triggers CI on update PRs       │
│                                                                 │
│  Layer 6: Setup Automation    ← Ensures layers 1-3 are active   │
│  (devcontainer lifecycle)       Runs on creation and start      │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

## Layer 1: Agent Instructions (エージェント指示)

Instructions (`.apm/packages/<package>/.apm/instructions/*.instructions.md`) は、AI エージェントがコード生成時に従うコーディングルールを定義する。APM (Agent Package Manager) がこれらの instruction ファイルと hooks を各プロジェクトへ配布する。これらはソフトな統制であり、誘導はできるが強制はできない。

**役割**: 生成時点で違反を減らす。構造化された評価を行うレビュー skill が補完する。

## Layer 2: Agent Hooks (エージェントフック)

Hooks は AI エージェントの動作中に自動実行される。トリガーポイントは次の 3 つ。

- **UserPromptSubmit** — ユーザーがプロンプトを送信した時に実行 (betterleaks によるシークレット検出)
- **PostToolUse** — エージェントがファイルを書き込み/編集した後に実行 (自動フォーマット)
- **Stop** — エージェントがタスクを完了した時に実行 (検証ゲート)

**プロンプトのシークレット検出**: Claude Code (`UserPromptSubmit`) と Cursor (`beforeSubmitPrompt`) は、プロンプトをブロックしてモデルへ到達させない。Copilot (`userPromptSubmitted`) は設定ファイルの hooks からプロンプトをブロックも書き換えもできない (出力は破棄される) ため、hook は警告のみ行う。検出されたシークレットは漏洩したものとして扱い、ローテーションすべきである。報告するのはルール ID と行番号のみで、一致した値は報告しない。

**マルチエージェント対応**: 各 hook スクリプトは、stdin の JSON から動作中のエージェント (Claude Code、Copilot CLI、Cursor、Kiro CLI、VS Code、Antigravity) を検出し、期待される形式で応答する。Hook の JSON 定義はターゲットごとにパッケージ化されている (`common-hooks-claude`、`common-hooks-copilot`、`common-hooks-cursor`)。

## Layer 3: pre-commit

pre-commit hooks はコミット時に実行される。インストールされるフックタイプは 2 つ。

- **pre-commit** — コミット前にステージ済みファイルに対して実行
- **commit-msg** — コミットメッセージの形式を検証 (フックタイプはインストールされるが、配布する `.pre-commit-config*.yaml` では commitlint のフックエントリがコメントアウトされている。リポジトリごとに有効化する)

### 共通の pre-commit hooks

| カテゴリ       | Hooks                                                                                 |
| -------------- | ------------------------------------------------------------------------------------- |
| 全般           | check-added-large-files, check-merge-conflict, end-of-file-fixer, trailing-whitespace |
| シークレット   | detect-aws-credentials, detect-private-key, betterleaks                               |
| SAST           | semgrep (`--config auto --error`)                                                     |
| シェル         | shellcheck, shfmt                                                                     |
| GitHub Actions | actionlint, ghalint, zizmor                                                           |
| Markdown       | markdownlint-cli2 (--fix), markdown-link-check, mkdocs build --strict (基本設定のみ)  |
| フォーマット   | prettier (`--write`)                                                                  |
| JSON/YAML/TOML | check-json, check-yaml, check-toml, check-xml                                         |
| Renovate       | renovate-config-validator (`--strict`、`renovate/*.json` のプリセットを含む)          |

### commit-msg hooks

| フック     | 目的                                                                                                                                                   |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| commitlint | Conventional Commits 形式 (`type(scope): subject`) を強制する。`.pre-commit-config*.yaml` では既定でコメントアウトされており、コメント解除で有効化する |

**commitlint の設定** (`.commitlintrc.yaml`):

- `@commitlint/config-conventional` を継承
- 許可する type: `build`, `chore`, `ci`, `docs`, `feat`, `fix`, `perf`, `refactor`, `revert`, `style`, `test`
- ヘッダーの最大長: 100 文字
- subject は小文字で始める

## Layer 4: CI (GitHub Actions)

Reusable workflow は、ローカルのセットアップに関係なく push/PR で規約を強制する。workflow の詳細は言語固有のドキュメントを参照。

| Workflow                          | 言語                                                             |
| --------------------------------- | ---------------------------------------------------------------- |
| `ci-go.yaml`                      | [Go](harness-engineering-go.md)                                  |
| `ci-go-mutation.yaml`             | [Go](harness-engineering-go.md) (opt-in)                         |
| `ci-aws-terraform.yaml`           | [Terraform](harness-engineering-terraform.md)                    |
| `ci-terraform.yaml`               | [Terraform](harness-engineering-terraform.md) (AWS 認証情報なし) |
| `ci-nodejs.yaml`                  | Node.js                                                          |
| `ci-security.yaml`                | 共通 (Trivy + SBOM + dependency review)                          |
| `ci-sast.yaml`                    | 共通 (CodeQL + Semgrep)                                          |
| `ci-github-actions-workflow.yaml` | 共通                                                             |
| `ci-markdown.yaml`                | 共通                                                             |
| `ci-shell-script.yaml`            | 共通                                                             |
| `ci-renovate-validate.yaml`       | 共通 (Renovate 設定)                                             |
| `ci-apm-audit.yaml`               | 共通 (`apm install --frozen` + `apm audit --ci`)                 |

## Layer 5: Renovate

共有の Renovate プリセットが依存関係のガバナンスを自動化する。

| ポリシー                     | 効果                                                                                   |
| ---------------------------- | -------------------------------------------------------------------------------------- |
| パッチの automerge           | Go modules、npm、aqua、mise のパッチを自動マージ                                       |
| 最小リリース経過期間         | 採用まで 7 日間待つ (サプライチェーンリスクの低減)                                     |
| ツールバージョンのグループ化 | golangci-lint、terraform、tflint、trivy の更新を mise と CI 入力にまたがってグループ化 |
| 脆弱性アラート               | `security` ラベル付きの OSV アラート                                                   |

## Layer 6: Setup Automation (セットアップ自動化)

`env/common/scripts/` 配下のスクリプトは devcontainer のライフサイクルコマンド (`onCreateCommand` → `updateContentCommand` → `postCreateCommand` → `postStartCommand`、共通ステップは `lib/init_steps.sh`) として実行され、全ての強制レイヤーを有効にする。`updateContentCommand` (`update_content.sh`) は index を除く以下のツールステップを実行し、`postStartCommand` (`post_start.sh`) は起動のたびに `prek install` と index を実行する (ホスト側の install が共有の `.git` の hook を上書きしても戻る)。

| ステップ                              | 効果                                                                                                                                                                                                                 |
| ------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `mise trust + install`                | 固定したツールバージョン (Go、Terraform、linter など) をインストールし、固定した node を mise のグローバル node に設定する (pre-commit は `language_version: system` を使う)                                         |
| `apm install --frozen`                | instructions、hooks、skills、MCP サーバーを展開                                                                                                                                                                      |
| `prek install`                        | pre-commit hooks を有効化                                                                                                                                                                                            |
| `prek install --hook-type commit-msg` | commitlint を有効化                                                                                                                                                                                                  |
| codebase-memory-mcp index             | リポジトリをインデックス化する。ルートが広すぎるとして拒否された場合 (パスの深さが 2 未満、例: `/workspace`) は、git 管理下のトップレベルディレクトリごとに 1 プロジェクトへフォールバックする                       |
| Claude Code plugins                   | `postCreateCommand` 中に、`env/common/claude_plugins.txt` に列挙された marketplace と plugin を user スコープでインストールする (marketplace は `#<ref>` で固定し、ref が変わると再追加)。失敗したエントリは警告のみ |

**結果**: devcontainer を開いた開発者は、手動セットアップなしで全ての強制レイヤーが有効になる。

## 設計判断

| 判断                                                          | 根拠                                                                                                                                                                                         |
| ------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| pre-commit で網羅していても Agent hooks に betterleaks を置く | コミット時より前に、AI 支援開発中に即座にフィードバックを返せる。                                                                                                                            |
| commitlint は pre-commit のみ (Agent hook なし)               | 実行タイミングはコミット時で同一であり、Agent hook を追加してもカバー範囲は増えない。                                                                                                        |
| 共通の lint 設定はリポジトリで配布 (APM では配布しない)       | APM が配布するのはエージェント関連ファイルのみ。`.golangci.yaml`、`ruff.toml`、`.tflint.hcl`、`trivy.yaml` は `install.sh` (`--type go` / `--type python` / `--type terraform`) で配布する。 |

## 既知のギャップと今後の方向性

### リポジトリ間の lint 設定のドリフト

APM はエージェントの instructions と hooks を配布するが、lint 設定ファイル (`.golangci.yaml`、`.tflint.hcl`、`trivy.yaml`) はエージェント固有ではないため配布できない。これらのファイルは、利用側プロジェクトが共有設定のブートストラップのために実行するインストールスクリプト (`install.sh`) で配布する。

**現在の緩和策**: インストールスクリプトが初回セットアップ時に設定をコピーし、Renovate プリセットがツールバージョンの更新をグループ化して全プロジェクトが同時にバージョンアップを受け取れるようにする。ただし、ルール設定の変更 (例: 新しい linter の有効化) には、インストールスクリプトの再実行または手動での展開が必要となる。

**計画中の方針**: repository-files-sync GitHub Action を採用し、この配布元から利用側リポジトリへ設定変更を自動 PR で反映する。プロジェクトの自律性 (PR をレビューできる) を保ちつつ、気付かないドリフトを防ぐ。

### ツールバージョンの単一の情報源

全レイヤー (Agent Hooks、pre-commit、CI) は、同じ情報源からツールのバイナリを解決する。`mise.toml` がバージョンを固定し、`mise install` が devcontainer 内でそれらを導入し、全ての hooks はその環境内で実行される。devcontainer 内で動作する AI エージェントも、`PATH` で解決される同じバイナリを使う。CI workflow は `mise.toml` または Renovate が同期を保つ明示的な action 入力でバージョンを固定する。エージェント環境向けの別個のツールレジストリは存在しない。

### エスケープハッチのガバナンス

本ドキュメントが定義するのは強制アーキテクチャであり、運用ポリシーではない。回避手段 (`--no-verify`、`nolint` ディレクティブ、`[skip ci]`) はチームのコードレビュープロセスで統制する。強制レイヤーを回避する PR にはレビュアーの明示的な承認が必要であり、CI ログはスキップされたチェックを記録する。監査証跡の詳細な要件は、このアーキテクチャドキュメントの対象外とする。

## 保留項目

| 項目                                        | 状態 | 保留理由                                                                                                                                                                                                                                                                                                                                                                                                                 |
| ------------------------------------------- | ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Lint config sync (repository-files-sync)    | 保留 | ブートストラップはインストールスクリプトが担う。継続的な自動同期は未実装                                                                                                                                                                                                                                                                                                                                                 |
| `apm audit --ci` drift check in consumer CI | 一部 | `ci-apm-audit.yaml` は `apm install --frozen` と `apm audit --ci` を実行するが、リポジトリが APM の厳密な drift 一致の範囲外で hooks/skills を追加するため、drift 検出は opt-in (`check_drift`、既定 `false`) である。APM v1.0.0 (2026-12-18) は `--ci` を拡張した (AGENTS.md の陳腐化、marketplace 依存関係、hash-mirror の drift)。固定している v0.40.1 からアップグレードした後に、`check_drift` の有効化を再評価する |
