# Tool Comparison Matrix (AWS)

AWS に特化したツール選定の判断材料。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 2026-12-20 | 定期更新。ecspresso v3.0.0 (2026-11-14) の破壊的変更 (GitHub Action の `kayac/ecspresso-action` への移動、`ecs:DescribeServiceRevisions` 権限の必須化、`--wait-until` 既定値等) を GitHub Releases で確認して追記 (`mise.toml` 実値は 3.0.1)。SST のリポジトリが `anomalyco/sst` 配下 (MIT、v4 系、最新 v4.17.2: 2026-10-08) であることを確認しリンクを更新。Serverless Framework v4 の料金 (収益 \$2M 超は有料、\$4/Credit、年契約で最安 \$1/Credit) と Secrets Manager 料金 (\$0.40/シークレット/月、\$0.05/1 万 API コール) は公式ページで変更なしを確認。Secret Encryption に Vault の OSS フォーク OpenBao (OpenSSF Sandbox、MPL-2.0) を追加。全節の Guidelines に 5 項目 (選定方針・採用条件・不採用条件・併用条件・更新条件) を追加 (既存の採否判断は変更なし)。未検証: OpenBao のアクセス制御方式・Terraform 連携・最新リリース、AWS CDK / SAM CLI / sops / ecschedule / Vault の 2026-11 以降の変更 |
| 2026-11-18 | Copilot リポジトリのアーカイブ (2026/6/22) を追記。Serverless Framework v4 の料金 (収益 $2M 超は有料、$4/Credit) と Secrets Manager 料金を最新化。SST を Serverless 比較に追加。Serverless Framework の「v4 で AWS 以外のプロバイダー対応を廃止」を公式アップグレードガイドで確認                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| 2026-05-21 | History セクション追加                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| 2026-05-12 | 初版作成。ECS デプロイ / Serverless / Secret 管理を比較。Copilot EOS 警告追加                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |

## ECS Deploy: AWS CDK vs AWS Copilot vs ecspresso

> ⚠️ **AWS Copilot CLI は 2026/6/12 に End of Support (リポジトリは 2026/6/22 にアーカイブ済み)。** 新規採用は非推奨。移行先として ECS Express Mode または AWS CDK を推奨。

| 比較項目            | AWS CDK                                       | AWS Copilot ⚠️ EOS                                    | ecspresso                                             |
| ------------------- | --------------------------------------------- | ----------------------------------------------------- | ----------------------------------------------------- |
| 提供元              | AWS                                           | AWS                                                   | kayac                                                 |
| リポジトリ          | [aws/aws-cdk](https://github.com/aws/aws-cdk) | [aws/copilot-cli](https://github.com/aws/copilot-cli) | [kayac/ecspresso](https://github.com/kayac/ecspresso) |
| ライセンス          | Apache 2.0                                    | Apache 2.0                                            | MIT                                                   |
| 設定形式            | TypeScript/Python 等                          | YAML (独自形式)                                       | JSON/Jsonnet (ECS API 準拠)                           |
| 学習コスト          | 高い                                          | 中程度                                                | 低い (ECS API 知識があれば)                           |
| 柔軟性              | 非常に高い                                    | 中程度 (抽象化)                                       | 高い (ECS API 直接操作)                               |
| スケジュールタスク  | ✅                                            | ✅                                                    | ⚠️ ecschedule で対応                                  |
| Blue/Green デプロイ | ✅                                            | ❌                                                    | ✅ (CodeDeploy 連携)                                  |
| Terraform 連携      | ⚠️ (別管理)                                   | ❌                                                    | ✅ (tfstate 参照可能)                                 |
| CI/CD 統合          | 組み込みパイプライン                          | 組み込みパイプライン                                  | シンプル (CLI 実行のみ)                               |

### Guidelines

**→ ecspresso を採用する。** Terraform でインフラ管理しつつ ECS デプロイのみ軽量に行える。CI パイプラインに CLI を組み込むだけで完結し、学習コストが低い。

- ~~Terraform を使わず ECS の構築からデプロイまで一気通貫で管理したい場合は AWS Copilot を検討~~ → EOS のため非推奨。CDK または ECS Express Mode を検討
- 複雑なデプロイパターン (Blue/Green 等) をプログラミング言語で制御したい場合は CDK を検討
- ecspresso v3.0.0 (2026-11-14) の破壊的変更: GitHub Action は `kayac/ecspresso-action@v3` へ移動 (`kayac/ecspresso@v3` は非推奨のラッパー)、サービスを describe するコマンドに `ecs:DescribeServiceRevisions` 権限が必須、`--wait-until` の既定値が `deployed`、`rollback` はアクティブなデプロイが必要、YAML 設定はテンプレート展開前に正しい YAML であること、`filter_command` 等の削除。v2 からの移行時は IAM ポリシーと CI の Action 参照を合わせて見直す

- 選定方針: インフラ構築 (Terraform) とアプリのデプロイを分離し、ECS API に近い形でデプロイだけを軽量に扱えるものを優先する
- 採用条件: ecspresso は Terraform でインフラを管理し、ECS サービスのデプロイのみを CI から行う場合。CDK は構築からデプロイまでをプログラミング言語で一体管理したい場合
- 不採用条件: AWS Copilot は EOS (2026/6/12) のため新規採用しない
- 併用条件: ECS サービスは ecspresso、スケジュールタスクは ecschedule と併用する
- 更新条件: ecspresso のメジャー更新、ECS の新しいデプロイ方式 (ECS Express Mode 等) の機能拡張時

## Serverless: AWS SAM vs CloudFormation vs Serverless Framework vs SST

| 比較項目            | AWS SAM                                               | CloudFormation (直接) | Serverless Framework                                                                                    | SST                                                                          |
| ------------------- | ----------------------------------------------------- | --------------------- | ------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------- |
| 提供元              | AWS                                                   | AWS                   | Serverless Inc                                                                                          | SST (anomalyco)                                                              |
| リポジトリ          | [aws/aws-sam-cli](https://github.com/aws/aws-sam-cli) | - (AWS 組み込み)      | [serverless/serverless](https://github.com/serverless/serverless)                                       | [anomalyco/sst](https://github.com/anomalyco/sst)                            |
| ライセンス          | Apache 2.0                                            | 商用 (AWS に含む)     | 独自 (個人・小規模は無料、\$2M+ 収益は有料)                                                             | MIT                                                                          |
| 設定形式            | YAML (CloudFormation 拡張)                            | YAML/JSON             | YAML (独自形式)                                                                                         | TypeScript (`sst.config.ts`)                                                 |
| 抽象化レベル        | 中程度 (Lambda 中心の簡略記法)                        | なし (低レベル)       | 高い (プラグインで拡張)                                                                                 | 高い (Component 抽象)                                                        |
| ローカル実行        | ✅ `sam local invoke/start-api`                       | ❌                    | ✅ `serverless invoke local`                                                                            | ✅ `sst dev` (Live)                                                          |
| ホットリロード      | ✅ `sam sync --watch`                                 | ❌                    | ⚠️ プラグイン依存                                                                                       | ✅ `sst dev` (Live)                                                          |
| マルチクラウド      | ❌ AWS のみ                                           | ❌ AWS のみ           | ❌ AWS のみ (v3 まで対応、v4 で廃止)                                                                    | ⚠️ AWS / Cloudflare 組み込み + 150+ プロバイダー (Pulumi/Terraform ブリッジ) |
| CloudFormation 互換 | ✅ (上位互換)                                         | ✅ (そのもの)         | ❌ (独自変換)                                                                                           | ❌ (Pulumi エンジン)                                                         |
| 料金                | 無料                                                  | 無料                  | v4 は収益 \$2M 超の組織は有料サブスクリプション必須 (従量 \$4/Credit、年契約で割引)。個人・小規模は無料 | 無料 (OSS。Console は有料 SaaS、無料枠あり)                                  |

### Guidelines

**→ AWS SAM を採用する。** AWS 公式でローカル実行・ホットリロードに対応し、CloudFormation の上位互換として既存知識を活用できる。Lambda 中心のサーバーレス開発に最適。

- プラグインエコシステムを活用したい場合は Serverless Framework を検討 (v4 以降は有料化・AWS 専用のため注意)
- TypeScript で Lambda を含むフルスタック構成を記述し `sst dev` (Live) で開発したい場合は SST を検討 (CloudFormation ではなく Pulumi エンジンで管理される点に注意)
- SAM/Serverless を使わず Terraform で Lambda を管理する構成も有効 (インフラ全体を Terraform に統一したい場合)
- SST は v4 系 (最新 v4.17.2: 2026-10-08) で、リポジトリは `anomalyco/sst` 配下に移っている

- 選定方針: AWS 公式で CloudFormation 互換を保ち、ローカル実行・ホットリロードが揃うものを優先する
- 採用条件: AWS SAM は Lambda 中心のサーバーレス開発。SST は TypeScript でフルスタック構成を記述したい場合。Serverless Framework は既存のプラグイン資産を活かす場合
- 不採用条件: Serverless Framework は収益 \$2M 超の組織で有料サブスクリプションを許容できない場合、または AWS 以外のプロバイダーが必要な場合は採用しない。CloudFormation の直接記述は抽象化が必要な規模では採用しない
- 併用条件: 共有インフラは Terraform、Lambda アプリケーションは SAM と、責務で分けて併用する
- 更新条件: SAM CLI / SST のメジャー更新、Serverless Framework のライセンス・料金改定時

## Secret Encryption: AWS Secrets Manager vs HashiCorp Vault vs OpenBao vs sops

| 比較項目       | AWS Secrets Manager                                                | HashiCorp Vault                                       | OpenBao                                               | sops                                            |
| -------------- | ------------------------------------------------------------------ | ----------------------------------------------------- | ----------------------------------------------------- | ----------------------------------------------- |
| 提供元         | AWS                                                                | HashiCorp                                             | OpenSSF (Linux Foundation)。Vault のフォーク          | CNCF (旧 Mozilla)                               |
| リポジトリ     | - (AWS 組み込み)                                                   | [hashicorp/vault](https://github.com/hashicorp/vault) | [openbao/openbao](https://github.com/openbao/openbao) | [getsops/sops](https://github.com/getsops/sops) |
| ライセンス     | 商用 (AWS に含む)                                                  | BSL 1.1                                               | MPL-2.0                                               | MPL-2.0                                         |
| 暗号化方式     | AWS KMS                                                            | 独自エンジン                                          | 独自エンジン (Vault 由来)                             | KMS / PGP / age                                 |
| Git 管理       | ❌ (API 経由)                                                      | ❌ (API 経由)                                         | ❌ (API 経由)                                         | ✅ (暗号化ファイルをコミット)                   |
| 運用コスト     | 低い (マネージド、\$0.40/シークレット/月 + \$0.05/1 万 API コール) | 高い (サーバー運用)                                   | 高い (サーバー運用)                                   | なし (CLI のみ)                                 |
| ローテーション | ✅ 自動                                                            | ✅ 自動                                               | ✅ (動的シークレット・リース・失効)                   | 手動                                            |
| アクセス制御   | IAM ポリシー                                                       | 詳細なポリシー                                        | 未確認                                                | KMS ポリシー                                    |
| Terraform 連携 | ✅ (data source)                                                   | ✅ (vault provider)                                   | 未確認                                                | ✅ (sops provider)                              |

### Guidelines

**→ sops + AWS Secrets Manager を併用する。** sops で IaC の変数ファイル (tfvars 等) を Git 管理しつつ暗号化、Secrets Manager でアプリケーション実行時のシークレット取得を行う。

- 動的シークレット生成・詳細な監査ログが必要な大規模組織では Vault を検討
- Vault 相当の機能を OSI 承認ライセンス (MPL-2.0) で使いたい場合は OpenBao を検討 (OpenSSF の Sandbox プロジェクト。Vault との設定・Terraform Provider の互換範囲は 未確認)

- 選定方針: IaC の変数は Git 管理と暗号化を両立でき、実行時のシークレットはマネージドで取得できる組み合わせを優先する
- 採用条件: sops は暗号化したファイルを Git で管理したい場合。AWS Secrets Manager は AWS 上のアプリケーションが実行時にシークレットを取得し、自動ローテーションしたい場合
- 不採用条件: Vault / OpenBao はサーバー運用 (HA・アンシール・監査) の体制がない場合は採用しない。Vault は BSL 1.1 のライセンス条件が要件に合わない場合は採用しない
- 併用条件: sops (IaC 変数) と AWS Secrets Manager (アプリ実行時) を責務で分けて併用する
- 更新条件: Secrets Manager の料金改定、sops のメジャー更新、Vault のライセンス変更、OpenBao の Sandbox からの昇格時

## ECS Scheduled Tasks: ecschedule

| 比較項目       | ecschedule                                                |
| -------------- | --------------------------------------------------------- |
| 提供元         | Songmu                                                    |
| リポジトリ     | [Songmu/ecschedule](https://github.com/Songmu/ecschedule) |
| ライセンス     | MIT                                                       |
| 用途           | ECS Scheduled Tasks (EventBridge + ECS) のデプロイ管理    |
| 設定形式       | YAML                                                      |
| ecspresso 連携 | ✅ (タスク定義を共有可能)                                 |
| Terraform 連携 | ✅ (tfstate 参照)                                         |
| CI/CD 統合     | シンプル (CLI 実行のみ)                                   |

### Guidelines

**→ ecschedule を採用する。** ecspresso と同じ思想で ECS スケジュールタスクを管理する軽量ツール。ecspresso と組み合わせることで ECS サービス + スケジュールタスクを統一的に管理できる。

- 選定方針: ecspresso と同じ思想 (Terraform でインフラ、CLI でデプロイ) でスケジュールタスクを宣言的に管理できるものを優先する
- 採用条件: ECS Scheduled Tasks (EventBridge + ECS) を CI からデプロイする場合
- 不採用条件: スケジュールタスクを Terraform のリソースとして一体管理する方針の場合
- 併用条件: ECS サービスのデプロイは ecspresso と併用する
- 更新条件: ecschedule のメジャー更新、EventBridge Scheduler など ECS のスケジュール実行方式が変わった時
