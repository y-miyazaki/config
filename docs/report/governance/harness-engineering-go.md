# Harness Engineering: Go

[harness engineering](harness-engineering.md) の各レイヤーにまたがる Go 固有の強制ツールチェーン。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                       |
| ---------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-21 | 本文を日本語化 (内容の変更なし)                                                                                                                                                                                                                                                                                                                                                                                            |
| 2026-12-20 | リポジトリ実装に合わせて更新: Agent Hooks の Stop に `go test` (`go-test.json`) を追加、Trivy / SBOM / dependency review を `ci-go.yaml` から `ci-security.yaml` へ移動 (2026-07-24 分離済み)、`ci-go.yaml` の coverage threshold (opt-in、既定 0 = 無効) と `ci-go-mutation.yaml` (gremlins、2026-12-16 追加) を反映、Pending の Dependency review action を解消。リポジトリの workflow / hook 定義で確認。未検証項目なし |
| 2026-06-23 | 初版作成 (git 履歴上の作成日)                                                                                                                                                                                                                                                                                                                                                                                              |

## レイヤー別構成

### Layer 1: Agent Instructions (エージェント指示)

| パッケージ | 指示 | 対象      |
| ---------- | ---- | --------- |
| go         | go   | `**/*.go` |

### Layer 2: Agent Hooks (エージェントフック)

| PostToolUse (自動修正) | Stop (検証)              |
| ---------------------- | ------------------------ |
| —                      | golangci-lint, `go test` |

**設計原則**: golangci-lint は統合フォーマッターで Go のフォーマットを担うため、`gofumpt` 用の PostToolUse フックは別途不要である。`go test` の Stop フックは、変更された Go ファイルを含むパッケージのみをテストする。

### Layer 3: pre-commit

| フック        | 動作                                               |
| ------------- | -------------------------------------------------- |
| golangci-lint | ステージ済みの `.go` ファイルに `--fix` 付きで実行 |

### Layer 4: CI (`ci-go.yaml`, `ci-security.yaml`, `ci-go-mutation.yaml`)

| Workflow              | チェック                  | 目的                                                                                           |
| --------------------- | ------------------------- | ---------------------------------------------------------------------------------------------- |
| `ci-go.yaml`          | go mod tidy               | コミットされていない依存関係の変更を検出                                                       |
| `ci-go.yaml`          | go test -race + coverage  | race detector 付きでテストを実行。任意のカバレッジ閾値 (`coverage_threshold`、既定 `0` = 無効) |
| `ci-go.yaml`          | golangci-lint (reviewdog) | lint 違反を PR のインラインコメントで通知                                                      |
| `ci-go.yaml`          | govulncheck               | 依存関係の既知脆弱性を検出                                                                     |
| `ci-security.yaml`    | trivy (fs)                | 脆弱性 / 設定ミス / シークレット / ライセンスのスキャン                                        |
| `ci-security.yaml`    | SBOM (CycloneDX)          | ソフトウェア部品表 (SBOM) のアーティファクト                                                   |
| `ci-security.yaml`    | dependency review         | PR の依存関係レビュー (`fail-on-severity`、既定 `high`)                                        |
| `ci-go-mutation.yaml` | gremlins                  | 既存の `go test` テストのミューテーションテスト (閾値の既定は `0` = レポートのみ)              |

**主な動作**:

- Go の lint は `reviewdog` を使い、プルリクエストにインラインコメントを付ける
- govulncheck はアーティファクトを生成し、ジョブは失敗させない
- trivy は `ci-security.yaml` で実行し、HIGH/CRITICAL の検出でジョブを失敗させる。結果は SARIF としてもアップロードする
- SBOM は `ci-security.yaml` が生成し、アーティファクトとしてアップロードする
- ライセンス準拠は trivy の `license` スキャナーが担う
- カバレッジとミューテーションの閾値は呼び出し元ごとの opt-in (`warn` または `fail` モード)

### Layer 6: Setup Automation (セットアップ自動化)

`mise install` (Go と golangci-lint を導入する) 以外に Go 固有の初期化手順はない。

## カバレッジマトリクス

Layer 1–2 は AI 支援開発の場合のみ適用される。手動開発では Layer 3 (pre-commit) が最初の強制ポイントとなる。

| ルールカテゴリ     | Agent Instructions |    Agent Hooks    | pre-commit |            CI            |
| ------------------ | :----------------: | :---------------: | :--------: | :----------------------: |
| コードフォーマット |         ✓          | ✓ (golangci-lint) |     ✓      |            ✓             |
| Lint               |         ✓          |         ✓         |     ✓      |            ✓             |
| テスト             |         ✓          |    ✓ (go test)    |     —      |  ✓ (go test, gremlins)   |
| 脆弱性スキャン     |         —          |         —         |     —      |  ✓ (govulncheck, trivy)  |
| ライセンス準拠     |         —          |         —         |     —      |        ✓ (trivy)         |
| 依存関係の更新     |         —          |         —         |     —      | ✓ (Renovate, dep review) |

## 設計判断

| 判断                                 | 根拠                                                                                                                                                           |
| ------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| カバレッジ閾値は opt-in (既定はオフ) | カバレッジ率が目的化し、テストの質が置き去りになる。指示は 80% を目安に誘導し、`ci-go.yaml` は `coverage_threshold` / `coverage_mode` を公開するが既定はオフ。 |
| Trivy / SBOM は `ci-security.yaml`   | リポジトリ単位のセキュリティスキャンは言語非依存のため、Go・Terraform などのスタックで共有する。`ci-go.yaml` は Go 固有の govulncheck のみを保持する。         |
| 共通設定に `depguard` を含めない     | プロジェクトごとにパッケージ構成が大きく異なる。レイヤー違反ルールはプロジェクト固有となる。                                                                   |
| 共通設定に `go-arch-lint` を含めない | Lambda/CLI には過剰であり、大規模なレイヤード構成のサービスでのみ有用。プロジェクトが個別に追加する。                                                          |

## 保留項目

| 項目           | 状態             | 保留理由                                                 |
| -------------- | ---------------- | -------------------------------------------------------- |
| `go-arch-lint` | プロジェクトごと | 共通ハーネスには不向き。プロジェクトが個別に opt in する |
