# Harness Engineering: Terraform

[harness engineering](harness-engineering.md) の各レイヤーにまたがる Terraform 固有の強制ツールチェーン。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                       |
| ---------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-21 | 本文を日本語化 (見出しの一部に日本語の補足を追加、事実・判断の変更なし)                                                                                                                                                                                                                                                                                                                                    |
| 2026-12-20 | リポジトリ実装に合わせて更新: Layer 4 の trivy を `ci-aws-terraform.yaml` から `ci-security.yaml` へ移動 (2026-07-24 分離済み、`ci-aws-terraform.yaml` は fmt / validate / tflint / plan のみ)、認証情報不要の `ci-terraform.yaml` (2026-08-07 追加) を追記、pre-commit に terraform-docs (`terraform/` / `modules/` の README 生成) を追記。リポジトリの workflow / pre-commit 定義で確認。未検証項目なし |
| 2026-06-23 | 初版作成 (git 履歴上の作成日)                                                                                                                                                                                                                                                                                                                                                                              |

## レイヤー別構成

### Layer 1: Agent Instructions (エージェント指示)

| パッケージ | 指示      | 対象                                 |
| ---------- | --------- | ------------------------------------ |
| terraform  | terraform | `**/*.tf`, `**/*.tfvars`, `**/*.hcl` |

### Layer 2: Agent Hooks (エージェントフック)

| PostToolUse (自動修正) | Stop (検証) |
| ---------------------- | ----------- |
| terraform fmt          | tflint      |

### Layer 3: pre-commit

| フック            | 動作                                                   |
| ----------------- | ------------------------------------------------------ |
| terraform_fmt     | ステージ済みの `.tf` ファイルのフォーマットチェック    |
| terraform_tflint  | プロジェクトの `.tflint.hcl` 設定で lint               |
| terraform_trivy   | プロジェクトの `trivy.yaml` 設定でセキュリティスキャン |
| terraform-docs-go | `terraform/` と `modules/` 配下の `README.md` を再生成 |

`.pre-commit-config-terraform.yaml` で配布する (`install.sh --type terraform` でインストール)。全フックが有効であり、プロバイダーを考慮した完全なチェックには `terraform init` の実行済みであることが必要となる。

### Layer 4: CI (`ci-aws-terraform.yaml`, `ci-terraform.yaml`, `ci-security.yaml`)

| Workflow                | チェック                          | 目的                                                                       |
| ----------------------- | --------------------------------- | -------------------------------------------------------------------------- |
| `ci-aws-terraform.yaml` | terraform fmt                     | フォーマットの強制                                                         |
| `ci-aws-terraform.yaml` | terraform validate                | 構成の構文と内部整合性                                                     |
| `ci-aws-terraform.yaml` | tflint                            | Terraform 固有の lint                                                      |
| `ci-aws-terraform.yaml` | terraform plan + tfcmt            | plan 出力をレビュー用に PR へ投稿 (`deploy=true` の場合は push 時に apply) |
| `ci-terraform.yaml`     | terraform fmt / validate / tflint | AWS 認証情報やリモートステートなしで同じ静的チェックを実行                 |
| `ci-security.yaml`      | trivy (fs) + SBOM                 | 設定ミス / シークレット / 脆弱性 / ライセンスのスキャンと CycloneDX SBOM   |

**主な動作**:

- Terraform の plan 出力は `tfcmt` でレビュー用に PR へ投稿する
- CI で AWS 認証情報を前提にできない、または前提にすべきでないモジュールやリポジトリには `ci-terraform.yaml` を使う
- trivy は共通の `ci-security.yaml` で実行し (Terraform の workflow では実行しない)、HIGH/CRITICAL の検出でジョブを失敗させる

### Layer 6: Setup Automation (セットアップ自動化)

| ステップ        | 効果                                               |
| --------------- | -------------------------------------------------- |
| `tflint --init` | tflint プラグインを初期化 (プロバイダー固有ルール) |

## カバレッジマトリクス

Layer 1–2 は AI 支援開発の場合のみ適用される。手動開発では Layer 3 (pre-commit) が最初の強制ポイントとなる。

| ルールカテゴリ       | Agent Instructions |    Agent Hooks    | pre-commit |            CI            |
| -------------------- | :----------------: | :---------------: | :--------: | :----------------------: |
| コードフォーマット   |         ✓          | ✓ (terraform fmt) |     ✓      |            ✓             |
| Lint                 |         ✓          |    ✓ (tflint)     |     ✓      |            ✓             |
| セキュリティスキャン |         —          |         —         | ✓ (trivy)  | ✓ (trivy, `ci-security`) |
| 依存関係の更新       |         —          |         —         |     —      |       ✓ (Renovate)       |

## 設計判断

| 判断                                                           | 根拠                                                                                                                                                  |
| -------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| Terraform の pre-commit フックは `terraform init` を必要とする | プロバイダーを考慮した完全なチェックには初期化済みのプラグインが必要。プロジェクトはセットアップ時に `terraform init` と `tflint --init` を実行する。 |
| Agent Hooks の tflint は `terraform init` なしで実行           | 基本ルール (命名、構文、ベストプラクティス) はプロバイダープラグインなしで動作する。AI 支援開発中に即座にフィードバックを返せる。                     |
| `.pre-commit-config-terraform.yaml` を分離                     | `install.sh --type terraform` で配布する。全フックが有効であり、フックをコメントアウトしている基本設定とは異なる。                                    |

## 既知のギャップ

### init なしでのプロバイダー依存チェック

開発者が `terraform init` を実行していない場合、プロバイダー固有のルール (例: `aws_instance` の属性検証) で pre-commit フックが失敗する。基本的な構文と命名のルールは引き続き通る。devcontainer の `update_content.sh` によるセットアップ自動化は、devcontainer 作成時に `tflint --init` を実行してこれを緩和する。

## 保留項目

| 項目                                                           | 状態 | 保留理由                                                                   |
| -------------------------------------------------------------- | ---- | -------------------------------------------------------------------------- |
| Terraform pre-commit の構造的スキップ (`.terraform/` のガード) | 保留 | 設定ファイルの分離で配布の問題は解決済み。ガードスクリプトは将来の DX 改善 |
