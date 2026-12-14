# Tool Comparison Matrix (MCP Server)

MCP Server の選定・比較の判断材料。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| ---------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-11 | トークン削減ツールの節 (Performance / Token Optimization) を [Tool Comparison Matrix (AI Token Optimization)](tool-comparison-matrix-ai-token-optimization.md) へ移設。Web Fetch 節からトークン削減ツール (lean-ctx / context-mode / mcp-rtk / Cloudflare MCP Portal) も移設し、Markdown 変換サーバーのみに再編 (節名を Web Fetch & Markdown Conversion に変更)。全カテゴリの Guidelines に 5 項目 (選定方針・採用条件・不採用条件・併用条件・更新条件) を追加 (既存の採否判断は変更なし。内容は各節の既存記述から整理)                                          |
| 2026-11-18 | 全般最新化 (lean-ctx の判断・Guidelines は変更なし): AWS MCP Server の GA (2026-05-06) と認証方式 (OAuth / SigV4)、AWS Labs Terraform MCP の非推奨 (HashiCorp 版へ移行)、AWS Knowledge MCP のリモート化、公式 Postgres / SQLite / Slack MCP のアーカイブ (Slack は公式ホスト型へ差し替え)、Postgres MCP Pro (MIT)・Sentry MCP (FSL-1.1-Apache-2.0)・GitMCP (Apache-2.0)・Serena (GPL-3.0-or-later) のライセンス訂正、Brave / Exa / Context7 / Linear / GitHub MCP の認証・Transport・料金、Headroom のリポジトリ移管、rtk のライセンス、各 stars・ツール数を更新 |
| 2026-11-18 | lean-ctx を不採用に変更。本リポジトリで rtk と実測比較し、lean-ctx のシェル出力は無損失（削減 0%）、rtk は 37〜71% 削減するが `git diff` の変更行を省略することを確認。実測結果と判断を Guidelines に追記                                                                                                                                                                                                                                                                                                                                                        |
| 2026-07-16 | AWS API 操作は `aws-mcp` に統一。`awslabs-aws-api-mcp-server` を削除。認証は OAuth（`streamable-http` + `?oauth=initialize`）をデフォルト採用し `NoCredentialsError` を回避                                                                                                                                                                                                                                                                                                                                                                                      |
| 2026-07-09 | rtk (rtk-ai/rtk) と lean-ctx の Hook 層比較・併用非推奨理由を追記。mcp-rtk は成熟度不足のため現時点では未採用と明記                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| 2026-06-28 | Performance カテゴリに mcp-rtk 追加。導入形態（Proxy/Hook 型 vs MCP Server 型）による効果発動条件の違いを整理。Headroom の利用形態別評価を追記                                                                                                                                                                                                                                                                                                                                                                                                                   |
| 2026-06-17 | Headroom を Performance / Token Optimization カテゴリに追加                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| 2026-06-17 | 全般最新化: Terraform MCP v1.0.0 GA 反映、GitHub MCP v1.1.0 機能追加、codebase-memory-mcp LSP エンジン追加、lean-ctx WebSocket 対応、Context7 OAuth 対応                                                                                                                                                                                                                                                                                                                                                                                                         |
| 2026-06-02 | Web Fetch & Markdown Compression MCP Servers カテゴリ追加                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| 2026-05-27 | Local Filesystem & Git / Database & Data Stores / SaaS & Collaboration カテゴリ追加。Performance と Code Intelligence の重複解消。提供元表記を統一                                                                                                                                                                                                                                                                                                                                                                                                               |
| 2026-05-21 | History セクション追加                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| 2026-05-17 | 初版作成。AWS / Terraform / Common / Performance / Code Intelligence / Knowledge MCP を比較                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |

## AWS MCP Servers

| 比較項目            | AWS MCP (マネージド)                                                                                 | AWS API MCP                                                               | AWS Knowledge MCP                                                               | AWS Documentation MCP                                                               | AWS Pricing MCP                                                               |
| ------------------- | ---------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------- | ------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------- | ----------------------------------------------------------------------------- |
| 提供元              | AWS                                                                                                  | AWS Labs                                                                  | AWS                                                                             | AWS Labs                                                                            | AWS Labs                                                                      |
| リポジトリ          | -                                                                                                    | [GitHub](https://github.com/awslabs/mcp)                                  | -                                                                               | [GitHub](https://github.com/awslabs/mcp)                                            | [GitHub](https://github.com/awslabs/mcp)                                      |
| ドキュメント        | [AWS Docs](https://docs.aws.amazon.com/aws-mcp/latest/userguide/getting-started-aws-mcp-server.html) | [README](https://github.com/awslabs/mcp/tree/main/src/aws-api-mcp-server) | [README](https://github.com/awslabs/mcp/tree/main/src/aws-knowledge-mcp-server) | [README](https://github.com/awslabs/mcp/tree/main/src/aws-documentation-mcp-server) | [README](https://github.com/awslabs/mcp/tree/main/src/aws-pricing-mcp-server) |
| ライセンス          | 商用 (AWS)                                                                                           | Apache-2.0                                                                | 商用 (AWS)                                                                      | Apache-2.0                                                                          | Apache-2.0                                                                    |
| ホスティング        | リモート (AWS 管理)                                                                                  | ローカル                                                                  | リモート                                                                        | ローカル                                                                            | ローカル                                                                      |
| Transport           | streamable-http (OAuth / SigV4)                                                                      | stdio                                                                     | streamable-http                                                                 | stdio                                                                               | stdio                                                                         |
| インストール        | OAuth URL（リモート）                                                                                | `uvx awslabs.aws-api-mcp-server`                                          | URL: `https://knowledge-mcp.global.api.aws`                                     | `uvx awslabs.aws-documentation-mcp-server`                                          | `uvx awslabs.aws-pricing-mcp-server`                                          |
| 認証                | OAuth（ブラウザサインイン） / SigV4（mcp-proxy-for-aws）                                             | AWS CLI credentials                                                       | 不要                                                                            | 不要                                                                                | 不要                                                                          |
| ツール数            | 多数                                                                                                 | 少数                                                                      | 少数                                                                            | 少数                                                                                | 少数                                                                          |
| mcp-compressor 推奨 | ✅                                                                                                   | ❌                                                                        | ❌                                                                              | ❌                                                                                  | ❌                                                                            |
| 主な用途            | 全 AWS サービス API 操作 + ドキュメント                                                              | AWS CLI 経由のリソース操作                                                | 最新 AWS コンテンツ・コードサンプル                                             | 最新 AWS ドキュメント参照                                                           | デプロイ前コスト見積もり                                                      |
| CloudTrail 監査     | ✅                                                                                                   | ❌                                                                        | ❌                                                                              | ❌                                                                                  | ❌                                                                            |
| オフライン利用      | ❌                                                                                                   | ✅ (credentials 必要)                                                     | ❌                                                                              | ✅ (キャッシュ後)                                                                   | ✅ (キャッシュ後)                                                             |
| 本リポジトリ採用    | ✅ (`aws-mcp`)                                                                                       | ❌ (廃止)                                                                 | ✅                                                                              | 任意                                                                                | 任意                                                                          |

### Guidelines

**→ AWS API 操作は `aws-mcp` のみを採用する。** AWS 公式が `awslabs-aws-api-mcp-server` から統合 AWS MCP Server への移行を推奨しており、本リポジトリの `config-aws` パッケージ（`.apm/packages/aws/apm.yml`）でも AWS API MCP を削除済み。`aws-mcp` は GA 済みで全サービスをカバーし CloudTrail 監査付き。**認証は OAuth をデフォルトとする**（`streamable-http` + `?oauth=initialize`）。Cursor からローカル AWS 認証情報（SSO セッション等）が参照できない `NoCredentialsError` を回避できる。SigV4（`mcp-proxy-for-aws` + `bash -lc`）はマルチアカウント切替や read-only モードが必要な場合のみ検討する。

**→ 補助 MCP として AWS Knowledge MCP を採用する。** Knowledge MCP は最新ドキュメント・コードサンプルの参照に有用。`mcp-compressor` で AWS MCP をラップしてトークン消費を抑える。

- **AWS API MCP (`awslabs-aws-api-mcp-server`) は非採用。** AWS MCP と機能が重複し、公式も superseded と明記。オフライン専用環境など AWS MCP が使えない場合のみ個別検討する。
- Documentation MCP は Knowledge MCP がドキュメントを包含するため採用しない。Pricing MCP は必要に応じて追加。Pricing MCP はコスト見積もりが頻繁な場合に有用。

- 選定方針: AWS 公式の統合版を優先し、機能が重複するサーバーは増やさない。
- 採用条件: `aws-mcp` は AWS API 操作が必要なとき (OAuth)。AWS Knowledge MCP は最新ドキュメント・コードサンプルを参照するとき。
- 不採用条件: `awslabs-aws-api-mcp-server` は採用しない。オフライン専用環境など `aws-mcp` が使えない場合のみ個別に検討する。
- 併用条件: `aws-mcp` と Knowledge MCP は併用できる。`aws-mcp` はツール数が多いため `mcp-compressor` でラップする。
- 更新条件: AWS 公式が MCP の構成 (統合・非推奨) や認証方式を変えたとき。

## Terraform MCP Servers

| 比較項目            | AWS Labs Terraform MCP (非推奨)                                                    | HashiCorp Terraform MCP                                            |
| ------------------- | ---------------------------------------------------------------------------------- | ------------------------------------------------------------------ |
| 提供元              | AWS Labs                                                                           | HashiCorp                                                          |
| リポジトリ          | [GitHub](https://github.com/awslabs/mcp)                                           | [GitHub](https://github.com/hashicorp/terraform-mcp-server)        |
| ドキュメント        | [移行ガイド](https://github.com/awslabs/mcp/blob/main/docs/migration-terraform.md) | [README](https://github.com/hashicorp/terraform-mcp-server#readme) |
| ライセンス          | Apache-2.0                                                                         | MPL-2.0                                                            |
| インストール        | `uvx awslabs.terraform-mcp-server`                                                 | `npx terraform-mcp-server`                                         |
| ランタイム          | Python (uvx)                                                                       | Node.js (npx)                                                      |
| 主な用途            | Terraform ベストプラクティス・コード生成                                           | Registry からプロバイダースキーマ・ドキュメント取得                |
| プロバイダー情報    | ⚠️ (内蔵知識ベース)                                                                | ✅ (Registry 直接参照)                                             |
| HCP Terraform 連携  | ❌                                                                                 | ✅                                                                 |
| Stacks 対応         | ❌                                                                                 | ✅ (list_stacks / get_stack_details)                               |
| Plan/Apply 操作     | ❌                                                                                 | ✅ (get_plan_json_output, get_apply_logs 等)                       |
| Policy Sets         | ❌                                                                                 | ✅ (list/attach)                                                   |
| ツールセット選択    | ❌                                                                                 | ✅ (`--toolsets` / `--tools` フラグ)                               |
| OpenTelemetry       | ❌                                                                                 | ✅                                                                 |
| バージョン          | -                                                                                  | v1.4.1 (2026-10-23)                                                |
| ツール数            | 少数                                                                               | 多数                                                               |
| mcp-compressor 推奨 | ❌                                                                                 | ⚠️ (ツール数増加のため検討)                                        |

### Guidelines

**→ HashiCorp Terraform MCP を採用する。AWS Labs Terraform MCP は非推奨のため新規採用しない。** AWS Labs 版は PyPI の全リリース (最新 1.0.18) が yanked され「Superseded by HashiCorp terraform-mcp-server」と記載、awslabs/mcp の移行ガイド (`docs/migration-terraform.md`) も HashiCorp 版への移行を案内している (2026-11-18 時点)。移行ガイドによると、ローカル Terraform CLI 実行・AWSCC プロバイダー優先・AWS ベストプラクティス同梱・AWS-IA GenAI モジュール curation は HashiCorp 版にない。

- HashiCorp 版は Registry から最新スキーマを直接取得するため、リソース定義の正確性が高い。
- AWS Labs 版は AWS に特化した Terraform パターンを提供していたが、上記の通り非推奨。既存利用は HashiCorp 版へ移行する。

- 選定方針: Registry から最新スキーマを取得できる HashiCorp 版を優先する。
- 採用条件: Terraform のリソース定義を正確に参照したいとき (HashiCorp 版)。
- 不採用条件: AWS Labs 版は非推奨 (PyPI の全リリースが yanked) のため新規採用しない。
- 併用条件: 両版は置き換え関係にあるため併用しない。
- 更新条件: HashiCorp 版にない機能 (ローカル Terraform CLI 実行、AWSCC プロバイダー優先、AWS ベストプラクティス同梱) が必要になったとき。

## Common / General Purpose MCP Servers

| 比較項目            | GitHub MCP                                                   | Context7                                      | Playwright MCP                                               | Fetch MCP                                                                            |
| ------------------- | ------------------------------------------------------------ | --------------------------------------------- | ------------------------------------------------------------ | ------------------------------------------------------------------------------------ |
| 提供元              | GitHub (Microsoft)                                           | Upstash                                       | Microsoft                                                    | Anthropic                                                                            |
| リポジトリ          | [GitHub](https://github.com/github/github-mcp-server)        | [GitHub](https://github.com/upstash/context7) | [GitHub](https://github.com/microsoft/playwright-mcp)        | [GitHub](https://github.com/modelcontextprotocol/servers)                            |
| ドキュメント        | [README](https://github.com/github/github-mcp-server#readme) | [context7.com](https://context7.com)          | [README](https://github.com/microsoft/playwright-mcp#readme) | [README](https://github.com/modelcontextprotocol/servers/tree/main/src/fetch#readme) |
| ライセンス          | MIT                                                          | MIT                                           | Apache-2.0                                                   | MIT                                                                                  |
| Transport           | HTTP (リモート)                                              | stdio                                         | stdio                                                        | stdio                                                                                |
| インストール        | URL 直接                                                     | `npx @upstash/context7-mcp`                   | `npx @playwright/mcp`                                        | `uvx mcp-server-fetch`                                                               |
| 主な用途            | GitHub 操作 (PR, Issue, Repo, commit 検索)                   | ライブラリドキュメント参照                    | ブラウザ操作・E2E テスト                                     | Web ページ取得                                                                       |
| ツール数            | 90+ (v1.1.0)                                                 | 少数                                          | 多数                                                         | 少数                                                                                 |
| mcp-compressor 推奨 | ✅ 強く推奨                                                  | ❌                                            | ✅                                                           | ❌                                                                                   |
| 認証                | Copilot 認証 (自動)                                          | 不要                                          | 不要                                                         | 不要                                                                                 |
| オフライン利用      | ❌                                                           | ❌                                            | ✅                                                           | ❌                                                                                   |

### Guidelines

**→ GitHub MCP + Context7 + Fetch を採用する。** GitHub MCP は PR/Issue 操作に必須（`mcp-compressor` でラップ）。Context7 は API キー不要で最新ライブラリドキュメントを取得。Fetch は特定 URL の参照に有用。

- Playwright MCP は E2E テストやブラウザ操作が必要なプロジェクトでのみ追加。常時有効にするとツール数が多くトークンを消費する。mcp-compressor は `--config` / `--multi-server` で複数サーバーを 1 つのプロキシにまとめられる（0.34.0 で GitHub と stdio サーバーの同時ラップを確認）ため、Playwright を追加する場合は同じプロキシに加える。

- 選定方針: API キー不要で導入しやすいものを優先し、ツール数が多いものは `mcp-compressor` でラップする。
- 採用条件: GitHub MCP は PR / Issue 操作、Context7 は最新ライブラリドキュメント、Fetch は特定 URL の参照が必要なとき。
- 不採用条件: Playwright MCP は E2E テストやブラウザ操作が不要なプロジェクトでは追加しない (ツール数が多くトークンを消費する)。
- 併用条件: GitHub MCP は `mcp-compressor` でラップする。Playwright を追加する場合は同じプロキシに加える。
- 更新条件: E2E テストやブラウザ操作が必要になったとき。

## Code Intelligence MCP Servers

コード構造理解・リファクタリング能力に特化した比較。トークン削減ツールは [Tool Comparison Matrix (AI Token Optimization)](tool-comparison-matrix-ai-token-optimization.md) を参照。

| 比較項目                      | codebase-memory-mcp                                              | jCodeMunch                                                                      | Serena                                                   |
| ----------------------------- | ---------------------------------------------------------------- | ------------------------------------------------------------------------------- | -------------------------------------------------------- |
| 提供元                        | DeusData                                                         | jgravelle                                                                       | Oraios                                                   |
| リポジトリ                    | [GitHub](https://github.com/deusdata/codebase-memory-mcp)        | [GitHub](https://github.com/jgravelle/jcodemunch-mcp)                           | [GitHub](https://github.com/oraios/serena)               |
| ドキュメント                  | [README](https://github.com/deusdata/codebase-memory-mcp#readme) | [README](https://github.com/jgravelle/jcodemunch-mcp#readme)                    | [README](https://github.com/oraios/serena#readme)        |
| ライセンス                    | MIT                                                              | 商用 (個人無料)                                                                 | Apache-2.0                                               |
| 言語                          | C                                                                | Python                                                                          | Python                                                   |
| インストール                  | バイナリ / aqua                                                  | `uvx --from git+https://github.com/jgravelle/jcodemunch-mcp.git jcodemunch-mcp` | `uvx --from git+https://github.com/oraios/serena serena` |
| 主な用途                      | ナレッジグラフ構築・構造クエリ                                   | シンボルレベルのコード検索・取得                                                | IDE 的セマンティック検索・編集                           |
| コード構造理解                | ✅ (ナレッジグラフ)                                              | ✅ (シンボルインデックス)                                                       | ✅ (LSP 連携)                                            |
| 呼び出しグラフ                | ✅                                                               | ✅ (AST-derived)                                                                | ✅ (LSP references)                                      |
| デッドコード検出              | ✅                                                               | ✅ (`find_dead_code`)                                                           | ❌                                                       |
| 影響分析 (blast radius)       | ✅                                                               | ✅ (`get_blast_radius`)                                                         | ⚠️ (references 経由)                                     |
| シンボル検索                  | ✅ (regex + BM25)                                                | ✅ (BM25 + fuzzy + semantic)                                                    | ✅ (LSP symbols)                                         |
| クラス階層                    | ❌                                                               | ✅ (`get_class_hierarchy`)                                                      | ✅ (LSP type hierarchy)                                  |
| セマンティック編集            | ❌                                                               | ❌                                                                              | ✅ (シンボル単位の編集)                                  |
| PR リスク分析                 | ❌                                                               | ✅ (`get_pr_risk_profile`)                                                      | ❌                                                       |
| git diff → シンボルマッピング | ✅ (`detect_changes`)                                            | ✅ (`get_changed_symbols`)                                                      | ❌                                                       |
| LSP 連携                      | ❌                                                               | ❌                                                                              | ✅ (Language Server 必須)                                |
| セマンティック検索            | ✅ (BM25 + embeddings)                                           | ✅ (BM25 + opt-in embeddings)                                                   | ⚠️ (LSP 依存)                                            |
| LSP エンジン (ハイブリッド)   | ✅ (Java/Kotlin/Rust/C/C++/Python/TS/Go/C#/PHP 9 言語)           | ❌                                                                              | ✅ (LSP 連携)                                            |
| 対応言語数                    | 155 (tree-sitter) + 9 (LSP hybrid)                               | 70+                                                                             | LSP 対応言語                                             |
| インデックス速度              | 3 分 (Linux kernel, 4.8M ノード)                                 | 未公開 (tree-sitter)                                                            | LSP 起動時間に依存                                       |
| クエリ速度                    | <1ms                                                             | 未公開                                                                          | LSP 応答速度に依存                                       |
| 3D 可視化 UI                  | ✅ (オプション)                                                  | ❌                                                                              | ❌                                                       |
| 依存関係                      | なし (単一バイナリ)                                              | Python (uv)                                                                     | Python (uv) + Language Server                            |
| 商用利用                      | ✅ 無料                                                          | 有料 (\$79〜)                                                                   | ✅ 無料                                                  |

### Guidelines

**→ codebase-memory-mcp を採用する。** 無料・単一バイナリ・155 言語対応・ゼロ依存で導入が最も容易。ナレッジグラフによる構造クエリ（Cypher 対応）と 3D 可視化 UI も備える。

- Serena は LSP 連携によるセマンティック編集（リネーム等）が可能な唯一のサーバー。リファクタリング主体のワークフローでは追加を検討。ただし LSP の起動・設定が必要で導入コストが高い。
- jCodeMunch は機能最多だが商用有料。OSS で統一する方針では不採用。

- 選定方針: 無料・単一バイナリ・ゼロ依存で、OSS で統一できるものを優先する。
- 採用条件: コード構造の理解・検索が必要なとき (codebase-memory-mcp)。
- 不採用条件: jCodeMunch は商用有料のため採用しない。
- 併用条件: リファクタリング主体のワークフローでは Serena を追加できる (LSP の起動・設定が必要)。codebase-memory-mcp のラップ方針は [Tool Comparison Matrix (AI Token Optimization)](tool-comparison-matrix-ai-token-optimization.md) を参照。
- 更新条件: リファクタリング主体のワークフローになったとき、または jCodeMunch のライセンス条件が変わったとき。

## Knowledge / Search MCP Servers

| 比較項目         | Context7                                      | Brave Search MCP                                                  | Exa MCP                       | Fetch MCP                                                                            |
| ---------------- | --------------------------------------------- | ----------------------------------------------------------------- | ----------------------------- | ------------------------------------------------------------------------------------ |
| 提供元           | Upstash                                       | Brave                                                             | Exa                           | Anthropic                                                                            |
| リポジトリ       | [GitHub](https://github.com/upstash/context7) | [GitHub](https://github.com/brave/brave-search-mcp-server)        | -                             | [GitHub](https://github.com/modelcontextprotocol/servers)                            |
| ドキュメント     | [context7.com](https://context7.com)          | [README](https://github.com/brave/brave-search-mcp-server#readme) | [exa.ai](https://exa.ai/mcp)  | [README](https://github.com/modelcontextprotocol/servers/tree/main/src/fetch#readme) |
| ライセンス       | OSS                                           | MIT                                                               | 商用                          | MIT                                                                                  |
| Transport        | stdio                                         | stdio                                                             | HTTP (リモート)               | stdio                                                                                |
| インストール     | `npx @upstash/context7-mcp`                   | `npx -y @brave/brave-search-mcp-server`                           | URL: `https://mcp.exa.ai/mcp` | `uvx mcp-server-fetch`                                                               |
| 主な用途         | ライブラリドキュメント参照                    | Web 検索                                                          | セマンティック Web 検索       | Web ページ取得                                                                       |
| API キー必要     | ❌                                            | ✅ (Brave API)                                                    | ✅ (Exa API)                  | ❌                                                                                   |
| リアルタイム情報 | ✅ (最新ドキュメント)                         | ✅ (Web 検索)                                                     | ✅ (Web 検索)                 | ✅ (URL 指定)                                                                        |
| ローカル検索     | ❌                                            | ✅                                                                | ❌                            | ❌                                                                                   |
| プライバシー     | ✅                                            | ✅ (Brave)                                                        | ⚠️                            | ✅                                                                                   |
| ツール数         | 少数                                          | 少数                                                              | 少数                          | 少数                                                                                 |

### Guidelines

**→ Context7 + Fetch を採用する。** 両方とも API キー不要で導入が容易。Context7 はライブラリの最新ドキュメント取得、Fetch は特定 URL の内容取得に特化し、開発用途を十分にカバーする。

- Brave Search / Exa は API キーが必要。Web 検索が頻繁に必要な場合のみ追加を検討。
- Brave Search はプライバシー重視で無料枠あり。Exa はセマンティック検索に強いが有料。

- 選定方針: API キー不要で導入できるものを優先する。
- 採用条件: ライブラリの最新ドキュメント取得は Context7、特定 URL の内容取得は Fetch。
- 不採用条件: Brave Search / Exa は API キーが必要なため、Web 検索が頻繁に必要でない限り追加しない。
- 併用条件: Context7 と Fetch は用途が分かれるため併用する。
- 更新条件: Web 検索が頻繁に必要になったとき。

## Local Filesystem & Git MCP Servers

開発ワークフローのベースラインとなるローカルファイル操作・Git 操作ツール。

| 比較項目            | Filesystem MCP                                                                               | Git MCP (公式)                                                                        | GitMCP (idosal)                                    |
| ------------------- | -------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------- | -------------------------------------------------- |
| 提供元              | Anthropic                                                                                    | Anthropic                                                                             | idosal (コミュニティ)                              |
| リポジトリ          | [GitHub](https://github.com/modelcontextprotocol/servers/tree/main/src/filesystem)           | [GitHub](https://github.com/modelcontextprotocol/servers/tree/main/src/git)           | [GitHub](https://github.com/idosal/git-mcp)        |
| ドキュメント        | [README](https://github.com/modelcontextprotocol/servers/blob/main/src/filesystem/README.md) | [README](https://github.com/modelcontextprotocol/servers/blob/main/src/git/README.md) | [README](https://github.com/idosal/git-mcp#readme) |
| ライセンス          | MIT                                                                                          | MIT                                                                                   | MIT                                                |
| Transport           | stdio                                                                                        | stdio                                                                                 | HTTP (リモート)                                    |
| インストール        | `npx @modelcontextprotocol/server-filesystem`                                                | `uvx mcp-server-git`                                                                  | URL 直接                                           |
| 主な用途            | ファイル読み書き・ディレクトリ操作                                                           | Git 操作 (diff, log, commit, branch)                                                  | リモートリポジトリのドキュメント参照               |
| ローカル操作        | ✅                                                                                           | ✅                                                                                    | ❌ (リモート専用)                                  |
| ファイル読み書き    | ✅                                                                                           | ❌                                                                                    | ❌                                                 |
| Git diff/log        | ❌                                                                                           | ✅                                                                                    | ❌                                                 |
| Git commit/branch   | ❌                                                                                           | ✅                                                                                    | ❌                                                 |
| サンドボックス      | ✅ (許可ディレクトリ制限)                                                                    | ⚠️ (リポジトリ単位)                                                                   | ✅ (読み取り専用)                                  |
| 認証                | 不要                                                                                         | 不要                                                                                  | 不要                                               |
| ツール数            | 少数                                                                                         | 少数                                                                                  | 少数                                               |
| mcp-compressor 推奨 | ❌                                                                                           | ❌                                                                                    | ❌                                                 |

### Guidelines

**→ Filesystem MCP + Git MCP を採用する。** 両方とも Anthropic 公式で安定性が高く、ローカル開発の基本操作をカバーする。多くの AI エージェント（Claude Code, Kiro 等）は同等機能を内蔵しているため、内蔵ツールがない環境でのみ追加が必要。

- GitMCP (idosal) はリモートリポジトリのドキュメント参照に特化。ローカル Git 操作には使えないため、用途が異なる。
- Claude Code / Kiro 等はファイル操作・Git 操作を内蔵しているため、これらの環境では明示的な追加は不要。

- 選定方針: Agent の内蔵機能を優先し、内蔵がない環境でのみ MCP を追加する。
- 採用条件: 内蔵のファイル・Git 操作がない Agent を使うとき (Filesystem MCP + Git MCP)。
- 不採用条件: Claude Code / Kiro 等は内蔵しているため、これらの環境では追加しない。
- 併用条件: GitMCP はリモートリポジトリの参照用で、ローカル操作の Filesystem / Git MCP とは用途が異なるため併用できる。
- 更新条件: 利用する Agent を変更し、内蔵機能がなくなったとき。

## Database MCP Servers

バックエンド開発・データ分析・デバッグ時に LLM が直接 DB スキーマ確認や SQL 発行を行うためのツール。DB 種別ごとに選択肢を整理する。

### PostgreSQL MCP Servers

| 比較項目             | Postgres MCP (公式)                                              | Postgres MCP Pro                                            |
| -------------------- | ---------------------------------------------------------------- | ----------------------------------------------------------- |
| 提供元               | Anthropic                                                        | Crystal DBA                                                 |
| リポジトリ           | [GitHub](https://github.com/modelcontextprotocol/servers)        | [GitHub](https://github.com/crystaldba/postgres-mcp)        |
| ドキュメント         | [README](https://github.com/modelcontextprotocol/servers#readme) | [README](https://github.com/crystaldba/postgres-mcp#readme) |
| ライセンス           | MIT                                                              | AGPL-3.0                                                    |
| インストール         | `npx @modelcontextprotocol/server-postgres`                      | `uvx postgres-mcp`                                          |
| 主な用途             | スキーマ参照・読み取りクエリ                                     | 読み書き + パフォーマンス分析                               |
| スキーマ参照         | ✅                                                               | ✅                                                          |
| SELECT 実行          | ✅                                                               | ✅                                                          |
| INSERT/UPDATE/DELETE | ❌ (読み取り専用)                                                | ✅ (設定可能)                                               |
| EXPLAIN / 実行計画   | ❌                                                               | ✅                                                          |
| インデックス提案     | ❌                                                               | ✅                                                          |
| 接続プール           | ❌                                                               | ✅                                                          |
| ツール数             | 少数                                                             | 多数                                                        |
| 商用利用             | ✅ 無料                                                          | ⚠️ (AGPL-3.0)                                               |

### SQLite MCP Servers

| 比較項目             | SQLite MCP (公式)                                                |
| -------------------- | ---------------------------------------------------------------- |
| 提供元               | Anthropic                                                        |
| リポジトリ           | [GitHub](https://github.com/modelcontextprotocol/servers)        |
| ドキュメント         | [README](https://github.com/modelcontextprotocol/servers#readme) |
| ライセンス           | MIT                                                              |
| インストール         | `uvx mcp-server-sqlite`                                          |
| 主な用途             | ローカル DB 操作・テストデータ管理                               |
| スキーマ参照         | ✅                                                               |
| SELECT 実行          | ✅                                                               |
| INSERT/UPDATE/DELETE | ✅                                                               |
| EXPLAIN / 実行計画   | ❌                                                               |
| インデックス提案     | ❌                                                               |
| 接続プール           | N/A                                                              |
| ツール数             | 少数                                                             |
| 商用利用             | ✅ 無料                                                          |

### Guidelines

**→ Postgres MCP (公式) を採用する。** MIT ライセンスで読み取り専用のため本番 DB への接続も安全。スキーマ確認と SELECT で開発・デバッグ用途を十分にカバーする。

- Postgres MCP Pro は EXPLAIN やインデックス提案が必要なパフォーマンスチューニング用途で検討。AGPL-3.0 ライセンスのため商用利用時は注意。
- SQLite MCP はローカル DB 操作・テストデータ投入に追加。
- 本番 DB への接続は読み取り専用ユーザーで行い、書き込み操作は開発環境に限定することを推奨。

- 選定方針: 読み取り専用で安全に使えるものを優先し、書き込みは開発環境に限定する。
- 採用条件: スキーマ確認と SELECT が必要な開発・デバッグ用途 (Postgres MCP)。ローカル DB 操作・テストデータ投入には SQLite MCP を追加する。
- 不採用条件: Postgres MCP Pro は AGPL-3.0 のため、商用利用では採用前にライセンスを確認する。
- 併用条件: 本番 DB は読み取り専用ユーザーで接続する。性能チューニングが必要なときだけ Postgres MCP Pro を併用する。
- 更新条件: 公式 Postgres / SQLite MCP はアーカイブ済み (2026-11-18 の History 参照) のため、採否を再確認する。性能チューニングが必要になったときも再評価する。

## SaaS & Collaboration MCP Servers

エラー解析・タスク管理・チーム通知を連携し、開発周辺タスクを自動化するためのツール。

| 比較項目            | Sentry MCP                                                | Linear MCP (公式)                                        | Slack MCP (公式)                                                 |
| ------------------- | --------------------------------------------------------- | -------------------------------------------------------- | ---------------------------------------------------------------- |
| 提供元              | Sentry (getsentry)                                        | Linear                                                   | Anthropic                                                        |
| リポジトリ          | [GitHub](https://github.com/getsentry/sentry-mcp)         | -                                                        | [GitHub](https://github.com/modelcontextprotocol/servers)        |
| ドキュメント        | [Sentry Docs](https://docs.sentry.io/product/sentry-mcp/) | [Changelog](https://linear.app/changelog/2025-05-01-mcp) | [README](https://github.com/modelcontextprotocol/servers#readme) |
| ライセンス          | MIT                                                       | 商用 (Linear 提供)                                       | MIT                                                              |
| Transport           | HTTP (リモート)                                           | HTTP (リモート)                                          | stdio                                                            |
| インストール        | URL 直接 (OAuth)                                          | URL 直接 (OAuth)                                         | `npx @modelcontextprotocol/server-slack`                         |
| 主な用途            | エラー・Issue 解析・デバッグ支援                          | タスク管理 (Issue 作成・更新・検索)                      | チャンネル・メッセージ操作                                       |
| 認証                | OAuth (Sentry)                                            | OAuth (Linear)                                           | Bot Token (Slack API)                                            |
| リアルタイム情報    | ✅ (エラーイベント)                                       | ✅ (タスク状態)                                          | ✅ (メッセージ)                                                  |
| 読み取り            | ✅                                                        | ✅                                                       | ✅                                                               |
| 書き込み            | ⚠️ (Issue 操作)                                           | ✅ (Issue 作成・更新)                                    | ✅ (メッセージ送信)                                              |
| AI 分析機能         | ✅ (Seer 連携)                                            | ❌                                                       | ❌                                                               |
| ツール数            | 多数                                                      | 多数                                                     | 少数                                                             |
| mcp-compressor 推奨 | ⚠️                                                        | ⚠️                                                       | ❌                                                               |
| 無料利用            | ✅ (Sentry 無料枠内)                                      | ❌ (Linear 有料プラン必要)                               | ✅ (Slack 無料枠内)                                              |

### Guidelines

**→ Sentry MCP を採用する。** エラー解析とデバッグ支援に直結し、開発効率への貢献度が高い。OAuth 認証でリモートホスト型のため導入も容易。Seer（AI 分析）連携により根本原因の特定を支援。

- Linear MCP は Linear を利用しているチームでのみ有用。GitHub Issues で管理している場合は GitHub MCP で代替可能。
- Slack MCP はチーム通知の自動化に有用だが、誤送信リスクがあるため書き込み操作には注意が必要。必要に応じて追加。
- GitHub MCP と組み合わせることで「Sentry エラー解析 → GitHub Issue/PR 作成」のワークフローが実現可能。

- 選定方針: 利用している SaaS に合わせて追加する。
- 採用条件: エラー解析とデバッグ支援が必要なとき (Sentry MCP。OAuth のリモートホスト型)。
- 不採用条件: Linear MCP は Linear を使っていない場合は不要。GitHub Issues で管理している場合は GitHub MCP で代替する。
- 併用条件: Sentry MCP と GitHub MCP を併用し、「エラー解析 → Issue / PR 作成」を行える。Slack MCP は誤送信リスクがあるため書き込み操作に注意する。
- 更新条件: 利用する SaaS を変更したとき。

## Web Fetch & Markdown Conversion MCP Servers

Web ページを Markdown に変換して取得するサーバーの比較。トークン削減ツール全般 (lean-ctx / context-mode / mcp-rtk / Cloudflare MCP Portal 等) は [Tool Comparison Matrix (AI Token Optimization)](tool-comparison-matrix-ai-token-optimization.md) を参照。

| 比較項目             | Markdownify MCP                                              | mcp-read-website-fast                                                |
| -------------------- | ------------------------------------------------------------ | -------------------------------------------------------------------- |
| 提供元               | zcaceres (コミュニティ)                                      | just-every (コミュニティ)                                            |
| リポジトリ           | [GitHub](https://github.com/zcaceres/markdownify-mcp)        | [GitHub](https://github.com/just-every/mcp-read-website-fast)        |
| ドキュメント         | [README](https://github.com/zcaceres/markdownify-mcp#readme) | [README](https://github.com/just-every/mcp-read-website-fast#readme) |
| ライセンス           | MIT                                                          | MIT                                                                  |
| 言語                 | TypeScript (Bun/Node.js)                                     | TypeScript (Node.js)                                                 |
| インストール         | `node dist/index.js`                                         | `npx @just-every/mcp-read-website-fast`                              |
| アーキテクチャ       | MCP Server (単体)                                            | MCP Server (単体)                                                    |
| 変換方式             | markitdown による変換                                        | Mozilla Readability + Turndown                                       |
| トークン削減率       | 50-80% (HTML→MD)                                             | 50-80% (HTML→MD + Readability)                                       |
| キャッシュ           | ❌                                                           | ✅ (インメモリ)                                                      |
| PDF/画像/音声対応    | ✅ (PDF/画像 OCR/音声文字起こし)                             | ❌                                                                   |
| 対応プラットフォーム | 全 stdio MCP 対応                                            | 全 stdio MCP 対応                                                    |
| ツール数             | 10                                                           | 1 (read_website)                                                     |
| 依存関係             | Node.js + Python (markitdown)                                | Node.js                                                              |
| 商用利用             | ✅ 無料                                                      | ✅ 無料                                                              |
| GitHub Stars         | 2.4k                                                         | 150                                                                  |

### Guidelines

**→ Web 取得は既存の Fetch MCP を継続して使う。** 本カテゴリのツールは追加しない。

- 選定方針: 取得対象が通常の Web ページだけなら Fetch MCP で足りる。Markdown 品質やトークン量が問題になった場合にだけ追加する。
- 採用条件: Markdownify MCP は PDF / 画像 / 音声の Markdown 変換が必要なとき。mcp-read-website-fast は Readability による本文抽出で、Fetch MCP の出力が冗長なとき。
- 不採用条件: Web 取得のみで Fetch MCP の出力に不満がない場合は追加しない。ツールを増やすと定義のトークンも増える。
- 併用条件: 両者は役割が重なるため併用しない。Web 取得のみなら mcp-read-website-fast の方が軽量 (ツール数 1)。ツール定義の圧縮は mcp-compressor が担当し、本カテゴリのツールとは補完関係にある ([Tool Comparison Matrix (AI Token Optimization)](tool-comparison-matrix-ai-token-optimization.md) を参照)。
- 更新条件: Fetch MCP の出力品質が問題になったとき、または Markdownify MCP の PDF / 画像変換が必要になったとき。
