# Tool Comparison Matrix (Terraform)

Terraform / IaC に特化したツール選定の判断材料。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-29 | OpenTofu の採用条件に最小版 1.13.14 / 1.12.16 を追加 (`tofu init` 時のファイル読み取り、GHSA-9jm2-7fph-28cr / GHSA-3mc8-9hxh-qf8w を公式アドバイザリで確認)。推奨ツールは変更なし。Terraform は 1.17.3 (2026-12-02) が最新。tflint v0.66.0 (2026-11-08) は Terraform 1.17 対応と確認。未検証: Pulumi v3.283.0 の変更内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| 2026-12-20 | 定期更新。Terraform 1.17.0 (2026-10-21) の変更 (Terraform Policy の GA、`mock_provider` の ephemeral resource 対応、provider requirements での変数・locals 利用、`-minimal-refresh`) を GitHub Releases で確認して追記 (`mise.toml` 実値は 1.17.2)。OpenTofu 1.13.0 (2026-09-30) を追記。HCP Terraform の料金を公式ドキュメント (Free / Essentials / Standard / Premium) に合わせて修正し、公式ページで確認できなくなった従来の per-resource 単価 (\$0.10 / \$0.47 / \$0.99) を削除。Pulumi の無料プラン名を Individual → Free に訂正 (公式料金ページ)。Atlantis v0.49.0 (2026-10-25) の破壊的変更 (イメージに Terraform / OpenTofu を同梱しない) を追記。tfsec README (Trivy への移行推奨) と checkov 3.x 系の継続を再確認。全節の Guidelines に 5 項目 (選定方針・採用条件・不採用条件・併用条件・更新条件) を追加 (既存の採否判断は変更なし)。新規候補 Terraform Policy (tfpolicy) は Terraform CLI 単体での強制可否・ライセンスを確認できず比較表には追加せず。未検証: tflint v0.66.0 (`mise.toml` 実値) の変更内容 (確認できた Releases は v0.65.0、2026-10-22 時点)、tfcmt / tfnotify / terraform-docs / Terratest / tftest の 2026-11 以降の変更 |
| 2026-11-18 | tflint ライセンスを BUSL 1.1 混在に合わせて訂正。tfnotify を README / 直近コミット (2026-09) に合わせ「アクティブ」へ訂正。tftest の提供元・リポジトリ・ライセンスを GoogleCloudPlatform/terraform-python-testing-helper (Apache-2.0) に訂正。IaC 比較に料金行を追加 (Pulumi / HCP Terraform)。tfsec は Trivy 統合の README 記載を再確認                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| 2026-05-21 | History セクション追加                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| 2026-05-11 | 初版作成。Lint / IaC 比較 / Plan Comment / Documentation / Testing を比較                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |

## Lint / Security: checkov vs tflint vs tfsec

| 比較項目         | checkov                                                         | tflint                                                                  | tfsec (非推奨 →Trivy 統合)                                  |
| ---------------- | --------------------------------------------------------------- | ----------------------------------------------------------------------- | ----------------------------------------------------------- |
| 提供元           | Bridgecrew (Palo Alto)                                          | terraform-linters                                                       | Aqua Security                                               |
| リポジトリ       | [bridgecrewio/checkov](https://github.com/bridgecrewio/checkov) | [terraform-linters/tflint](https://github.com/terraform-linters/tflint) | [aquasecurity/tfsec](https://github.com/aquasecurity/tfsec) |
| ライセンス       | Apache 2.0                                                      | MPL-2.0 (一部ファイルは BUSL 1.1)                                       | MIT                                                         |
| 主な用途         | セキュリティ・コンプライアンス                                  | Lint (構文・命名・非推奨検出)                                           | セキュリティスキャン                                        |
| カスタムルール   | ✅ Python/YAML                                                  | ✅ プラグイン                                                           | ✅ Rego/YAML                                                |
| プロバイダー対応 | マルチクラウド                                                  | AWS/Azure/GCP プラグイン                                                | マルチクラウド                                              |
| 自動修正         | ❌                                                              | ✅ `--fix`                                                              | ❌                                                          |
| 現在の状態       | アクティブ                                                      | アクティブ                                                              | Trivy に統合済み                                            |

### Guidelines

**→ tflint + Trivy を併用する。** tflint で構文・スタイル・非推奨リソースを検出し、Trivy でセキュリティスキャンをカバーする。tfsec は Trivy に統合済みのため新規採用は不要。

- コンプライアンスポリシーを Python/YAML で独自定義したい場合は checkov を検討
- tfsec の README は引き続き Trivy への移行を推奨 (「当面は利用可能」の記載のみ)。tflint v0.65.0 (2026-10-22) で自動インストールスクリプトが削除されたため、導入は mise / aqua 等のパッケージマネージャー経由にする
- Terraform 1.17.0 (2026-10-21) で Terraform Policy (HCL で記述する policy-as-code) が GA となり、`plan` / `apply` / `query` の `-policies` フラグが実験ビルド不要になった。公式ドキュメント上はローカルでは `tfpolicy` CLI でのテスト、組織的な強制は HCP Terraform での評価と説明されており、OSS CLI 単体での運用可否は 未確認 のため比較対象には加えず候補として扱う

- 選定方針: 構文・命名・非推奨検出 (Lint) とセキュリティ設定検査を責務で分け、それぞれ 1 ツールに絞る
- 採用条件: tflint は Terraform を扱うすべてのリポジトリ。Trivy はセキュリティ設定検査 (IaC misconfiguration) が必要な場合。checkov は Python/YAML で独自コンプライアンスポリシーを定義したい場合
- 不採用条件: tfsec は新規採用しない (Trivy への移行が推奨されているため)
- 併用条件: tflint と Trivy を併用する (責務が異なる)。checkov は Trivy と検査範囲が重なるため、独自ポリシーが必要な場合にのみ追加する
- 更新条件: tflint / Trivy のメジャー更新、Terraform Policy を HCP Terraform なしで強制できるようになった場合、tfsec の README の方針変更時

## IaC: OpenTofu vs Pulumi vs Terraform

| 比較項目              | OpenTofu                                                  | Pulumi                                                                                                                           | Terraform                                                                                                                                                   |
| --------------------- | --------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 提供元                | Linux Foundation                                          | Pulumi Corp                                                                                                                      | HashiCorp                                                                                                                                                   |
| リポジトリ            | [opentofu/opentofu](https://github.com/opentofu/opentofu) | [pulumi/pulumi](https://github.com/pulumi/pulumi)                                                                                | [hashicorp/terraform](https://github.com/hashicorp/terraform)                                                                                               |
| ライセンス            | MPL 2.0                                                   | Apache 2.0                                                                                                                       | BSL 1.1 (v1.6+)                                                                                                                                             |
| 設定言語              | HCL (互換)                                                | TypeScript/Python/Go 等                                                                                                          | HCL                                                                                                                                                         |
| State 管理            | S3, 互換バックエンド                                      | Pulumi Cloud, S3 等                                                                                                              | S3, Terraform Cloud 等                                                                                                                                      |
| Provider エコシステム | Terraform 互換                                            | 独自 + Terraform Bridge                                                                                                          | 最大 (3,000+)                                                                                                                                               |
| モジュール互換性      | ✅ Terraform モジュール利用可                             | ❌                                                                                                                               | -                                                                                                                                                           |
| 移行コスト            | 低い (ほぼ互換)                                           | 高い (書き直し)                                                                                                                  | -                                                                                                                                                           |
| CI ツール連携         | Terraform 互換ツール利用可                                | 独自 CI 統合                                                                                                                     | tfcmt, Atlantis 等豊富                                                                                                                                      |
| 料金                  | 無料                                                      | Free 無料 (1 ユーザー) / Essentials \$40/月 (40 credits、管理 500 リソースまで) / Pro \$400/月 (400 credits、2,000 リソースまで) | CLI 無料 / HCP Terraform Free (管理 500 リソースまで) / Essentials は管理リソース・時間単位の従量課金 (単価は公式価格表) / Standard・Premium は要問い合わせ |

### Guidelines

**→ Terraform を採用する。** エコシステムが最も成熟しており、Provider 数・周辺ツール (tfcmt, tflint 等) の充実度で優位。

- OSS ライセンスが必須要件の場合は OpenTofu を採用 (Terraform からの移行は容易)
- プログラミング言語で IaC を書きたい / ユニットテスト・型安全性を重視する場合は Pulumi を検討
- Terraform 1.17.0 (2026-10-21): provider requirements で変数・locals が使えるようになり、変更予定のリソースのみ refresh する `-minimal-refresh` が追加された。HashiCorp の価格ページは IBM の PAYG 価格表へ誘導しており、HCP Terraform の単価は公式ドキュメントに記載がない
- OpenTofu 1.13.0 (2026-09-30): Windows on ARM64 の公式ビルド、`assume...` / `convert` 関数、実験的な `-lint` フラグを追加。WinRM provisioner 接続の削除、32 bit 公式ビルドの終了などの互換性変更あり
- OpenTofu は 1.13.14 / 1.12.16 (2026-12-28) 以降を使う。1.8.0 以降のそれより前の版は、`tofu init` の時点で第三者モジュールがディスク上の任意のファイルを読み取り、外部へ送信できる (Medium、[GHSA-9jm2-7fph-28cr](https://github.com/opentofu/opentofu/security/advisories/GHSA-9jm2-7fph-28cr))。2026-12-22 の修正 (1.13.13 / 1.12.15、[GHSA-3mc8-9hxh-qf8w](https://github.com/opentofu/opentofu/security/advisories/GHSA-3mc8-9hxh-qf8w)) では不十分だった

- 選定方針: Provider・周辺ツールのエコシステムの成熟度を優先し、ライセンス要件で OSS 版を選ぶ
- 採用条件: Terraform は既存の HCL 資産・周辺ツール (tflint / tfcmt / terraform-docs 等) を活かす場合。OpenTofu は OSI 承認ライセンスが必須要件の場合 (1.13.14 / 1.12.16 以降)。Pulumi は汎用言語での記述・型安全性を重視する場合
- 不採用条件: Pulumi は既存 HCL 資産の書き直しコストが利益を上回る場合は採用しない
- 併用条件: 原則なし (State を二重管理しない)。Terraform と OpenTofu は同一 State を両方のバイナリで操作しない
- 更新条件: Terraform / OpenTofu のマイナー更新ごとの互換性差分、ライセンス変更、HCP Terraform / Pulumi Cloud の料金改定時

## Plan Comment: Atlantis vs tfcmt vs tfnotify

| 比較項目         | Atlantis                                                        | tfcmt                                                             | tfnotify                                                |
| ---------------- | --------------------------------------------------------------- | ----------------------------------------------------------------- | ------------------------------------------------------- |
| 提供元           | runatlantis                                                     | suzuki-shunsuke                                                   | mercari                                                 |
| リポジトリ       | [runatlantis/atlantis](https://github.com/runatlantis/atlantis) | [suzuki-shunsuke/tfcmt](https://github.com/suzuki-shunsuke/tfcmt) | [mercari/tfnotify](https://github.com/mercari/tfnotify) |
| ライセンス       | Apache 2.0                                                      | MIT                                                               | MIT                                                     |
| 位置づけ         | plan + apply の自動化サーバー                                   | plan 結果の PR コメント                                           | plan 結果の PR コメント                                 |
| 設定の簡易さ     | ⚠️ サーバー運用が必要                                           | ✅ CLI 一つで完結                                                 | ✅ CLI 一つで完結                                       |
| コメント品質     | 高い                                                            | 高い (差分ハイライト、折りたたみ)                                 | 中程度                                                  |
| apply 実行       | ✅ (PR コメントから apply)                                      | ❌ (plan コメントのみ)                                            | ❌                                                      |
| メンテナンス状況 | アクティブ                                                      | アクティブ                                                        | アクティブ                                              |
| 運用コスト       | サーバー運用コスト                                              | なし (CI ジョブ内実行)                                            | なし                                                    |

### Guidelines

**→ tfcmt を採用する。** CI ワークフロー内で軽量に plan 結果を PR コメントでき、サーバー運用不要。tfnotify の後継的位置づけでアクティブにメンテナンスされている。

- PR コメントから apply まで自動化したい / 複数環境の plan/apply をチームで統制したい場合は Atlantis を検討
- Atlantis v0.49.0 (2026-10-25) は破壊的変更を含み、Docker イメージに Terraform / OpenTofu を同梱しなくなった (既定の TF バージョン設定が必須)。同リリースで 12 件のセキュリティアドバイザリを修正しており、サーバー運用時は追従が必要

- 選定方針: サーバー運用なしで CI ジョブ内に完結し、アクティブに保守されているものを優先する
- 採用条件: tfcmt は GitHub Actions 等の CI で plan 結果を PR コメントしたい場合。Atlantis は PR コメントからの apply まで統制したい場合
- 不採用条件: tfnotify は tfcmt と同責務で、コメントの表現力で劣るため新規採用しない。Atlantis はサーバーの運用・セキュリティ追従の体制がない場合は採用しない
- 併用条件: なし (同一責務のため)
- 更新条件: tfcmt / Atlantis のメジャー更新、セキュリティアドバイザリの公開時

## Documentation: terraform-docs

| 比較項目        | terraform-docs                                                                    |
| --------------- | --------------------------------------------------------------------------------- |
| 提供元          | terraform-docs                                                                    |
| リポジトリ      | [terraform-docs/terraform-docs](https://github.com/terraform-docs/terraform-docs) |
| ライセンス      | MIT                                                                               |
| 用途            | Terraform モジュールの入出力ドキュメント自動生成                                  |
| 出力形式        | Markdown / JSON / YAML / AsciiDoc 等                                              |
| pre-commit 対応 | ✅                                                                                |
| README 自動更新 | ✅ (マーカーコメント間を自動置換)                                                 |

### Guidelines

**→ terraform-docs を採用する。** Terraform モジュールの variables / outputs / providers を自動でドキュメント化する唯一のデファクトツール。pre-commit と組み合わせて README を常に最新に保てる。

- 選定方針: モジュールの入出力をコードから自動生成し、README と実装の乖離をなくすものを優先する
- 採用条件: Terraform モジュールを複数管理・公開するリポジトリ
- 不採用条件: モジュールを持たない単一ルート構成で、README に入出力を載せる必要がない場合
- 併用条件: pre-commit / CI の検証スクリプトから呼び出して併用する
- 更新条件: terraform-docs のメジャー更新、Terraform の新しい構文 (ephemeral 等) への対応状況が変わった時

## Testing: terraform test vs Terratest vs tftest

| 比較項目           | terraform test                                                | Terratest                                                           | tftest (pytest)                                                                                                               |
| ------------------ | ------------------------------------------------------------- | ------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------- |
| 提供元             | HashiCorp                                                     | Gruntwork                                                           | Google Cloud Platform                                                                                                         |
| リポジトリ         | [hashicorp/terraform](https://github.com/hashicorp/terraform) | [gruntwork-io/terratest](https://github.com/gruntwork-io/terratest) | [GoogleCloudPlatform/terraform-python-testing-helper](https://github.com/GoogleCloudPlatform/terraform-python-testing-helper) |
| ライセンス         | BSL 1.1                                                       | Apache 2.0                                                          | Apache 2.0                                                                                                                    |
| テスト言語         | HCL (`.tftest.hcl`)                                           | Go                                                                  | Python (pytest)                                                                                                               |
| 実リソース作成     | ✅ (plan のみも可)                                            | ✅                                                                  | ✅                                                                                                                            |
| plan のみテスト    | ✅ (`command = plan`)                                         | ⚠️ 自前実装                                                         | ✅                                                                                                                            |
| モック             | ✅ (`mock_provider`)                                          | ❌                                                                  | ⚠️ 限定的                                                                                                                     |
| 追加依存           | なし (terraform 組み込み)                                     | Go 環境必要                                                         | Python 環境必要                                                                                                               |
| 学習コスト         | 低い (HCL で記述)                                             | 高い (Go テストコード)                                              | 中程度                                                                                                                        |
| 柔軟性             | 中程度                                                        | 非常に高い (任意の Go コード)                                       | 中程度                                                                                                                        |
| マルチクラウド検証 | ✅                                                            | ✅ (HTTP, SSH, K8s 等も可)                                          | ✅                                                                                                                            |

### Guidelines

**→ terraform test を採用する。** Terraform 組み込みで追加依存なし、HCL で記述でき学習コストが低い。plan のみのテストやモックにも対応しており、モジュールの単体テストに最適。

- 実リソースに対する複雑な統合テスト (HTTP リクエスト、SSH 接続、K8s 操作等) が必要な場合は Terratest を検討
- Python エコシステムで pytest ベースのテストを書きたい場合は tftest を検討
- Terraform 1.17.0 (2026-10-21) で `mock_provider` が ephemeral resource に対応し、テスト後のクリーンアップの依存順序が決定的になった

- 選定方針: 追加の言語環境なしで書け、plan のみ・モックでの単体テストができるものを優先する
- 採用条件: terraform test はモジュールの単体テスト全般。Terratest は実リソースへの HTTP / SSH / K8s 操作を伴う統合テスト。tftest は pytest で統一したい場合
- 不採用条件: Terratest は Go のテストコードを保守する体制がない場合。tftest は Python 環境を CI に追加したくない場合
- 併用条件: 単体テストは terraform test、実リソースの統合テストは Terratest と、テストレベルで使い分ける
- 更新条件: Terraform のマイナー更新 (`terraform test` の機能追加)、Terratest / tftest のメジャー更新時
