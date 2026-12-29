# Tool Comparison Matrix (Go)

Go 開発に特化したツール選定の判断材料。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-29 | gremlins を v0.10.2 (2026-12-24) に更新し、スコアが変わる既定値の変更 (v0.9.0 / v0.10.0) と閾値フラグの改名を公式 Upgrading と Releases で確認して追記。差分実行のフラグ名を `--diff` に訂正。採用判断は変更なし。goreleaser v2.20.7 (2026-12-22) と go-swagger v0.38.0 (2026-12-20) のリリースを確認 (変更内容の全文は未検証)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| 2026-12-24 | リポジトリ中立化: 特定リポジトリの採用状況・ファイル名・固定バージョン等の記述を削除または条件の形に一般化した (推奨ツールは変更なし。外部情報の再確認はしていない)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| 2026-12-20 | 定期更新。golangci-lint を `mise.toml` 実値 v2.16.0 (2026-12-09) に同期し、v2.13.0〜v2.16.0 の変更 (exhaustruct → exhaustruct_v5、govet modernize の analyzer 削除・改名、exhaustive の設定キー置換) を公式 changelog で確認して追記。gofumpt v0.12.0 (2026-09-07) と extra ルールを追記。API Documentation に OpenAPI 3.x 対応行を追加 (go-swagger / oapi-codegen / swag の README・Releases で確認) し、oapi-codegen v2.9.0 (2026-11-21) の破壊的変更を追記。kaniko の Chainguard フォーク (保守のみ・新機能なし) を追記。mockery を `mise.toml` 実値 v3.9.2 (2026-11-23) に同期。`mise.toml` / `ci-go-mutation.yaml` で採用済みの gremlins に対応する Mutation Testing 節 (gremlins / go-mutesting / ooze) を新設。goreleaser v2.18.1 の v3 予告 (署名未出力の警告) を更新条件に記載。全節の Guidelines に 5 項目 (選定方針・採用条件・不採用条件・併用条件・更新条件) を追加 (既存の採否判断は変更なし)。未検証: gomock の v0.6.0 以降のリリース有無 (確認できた Releases は 2026-10-19 時点)、go-mutesting / ooze の最新リリース日、staticcheck / BuildKit / semantic-release / buf / air / govulncheck の 2026-11 以降の変更、ko (v0.19.1) / goreleaser (v2.18.2) の 2026-11 以降のリリース有無 (確認できた Releases はそれぞれ 2026-11-10 / 2026-10-01 時点) |
| 2026-11-18 | Mock 最新バージョン更新 (mockery v3.9.1 は `mise.toml` 実値 / moq v0.8.1)。golangci-lint v2 の変更点 (fmt / migrate / linter 統合) を Guidelines に追記。gomock v0.6.0 は最新を確認。新規ツール (gotestsum / ginkgo 等) は対応セクションがないため追加せず。moq v0.8.1 のリリース日を GitHub Releases で確認し 2026-10-14 に確定                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| 2026-10-10 | mockery のバージョンを `mise.toml` 実値 (v3.8.0) に同期 (#911)。gomock / moq は検証手段 (外部アクセス) が未許可のため据え置き                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| 2026-08-23 | Mock 最新バージョン更新 (gomock v0.6.0 / mockery v3.7.3 / moq v0.7.1)。kaniko アーカイブ済みを反映し BuildKit rootless へ誘導                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| 2026-05-21 | History セクション追加                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| 2026-05-12 | 初版作成。Formatter / Linter / Container Build / Release / API Doc / Mock 等を比較                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |

## Formatter: gofumpt vs gofmt vs goimports

| 比較項目           | gofumpt                                           | gofmt                                     | goimports                                       |
| ------------------ | ------------------------------------------------- | ----------------------------------------- | ----------------------------------------------- |
| 提供元             | mvdan                                             | Go 公式                                   | Go 公式                                         |
| リポジトリ         | [mvdan/gofumpt](https://github.com/mvdan/gofumpt) | [golang/go](https://github.com/golang/go) | [golang/tools](https://github.com/golang/tools) |
| ライセンス         | BSD-3-Clause                                      | BSD-3-Clause                              | BSD-3-Clause                                    |
| 位置づけ           | gofmt の厳格版                                    | 標準フォーマッター                        | gofmt + import 整理                             |
| gofmt 互換         | ✅ (上位互換)                                     | -                                         | ✅                                              |
| 追加ルール         | 空行削除、グルーピング強制等                      | なし                                      | import のみ                                     |
| import 整理        | ❌                                                | ❌                                        | ✅                                              |
| golangci-lint 統合 | ✅                                                | ✅                                        | ✅                                              |

### Guidelines

**→ gofumpt を採用する。** gofmt の上位互換で、より厳格なルールによりチーム内のスタイルが統一される。golangci-lint 経由で実行可能。

- goimports は import 整理に特化しており、gofumpt と併用可能
- gofumpt v0.12.0 (2026-09-07): Go 1.27 の gofmt ベースで、ビルドに Go 1.26+ が必要。v0.10.0 以降は `-extra` がルール名のカンマ区切りを受け付け、`clothe-returns` (naked return の明示化) と `balance_calls` (複数行呼び出し、v0.11.0 でデフォルト無効の extra ルールへ移行) が extra ルールとして選べる
- golangci-lint v2.13.0 (2026-08-19) 以降は `formatters.settings.gofumpt.extra` で `group-params` / `clothe-returns` / `balance-calls` を指定できる

- 選定方針: gofmt 互換を保ったうえで、より厳格なスタイル統一ができるものを優先する
- 採用条件: gofumpt は Go プロジェクト全般。goimports は import のグルーピング・整理が必要な場合
- 不採用条件: gofmt 単体は gofumpt を導入できない環境 (ツール追加不可) に限る
- 併用条件: gofumpt と goimports は責務が異なるため、golangci-lint の `formatters` で併用する
- 更新条件: gofumpt のメジャー/マイナー更新 (ベースの gofmt や必要 Go バージョンの変更、extra ルールの追加・既定値変更) 時

## Linter: go vet vs golangci-lint vs staticcheck

| 比較項目         | go vet                                    | golangci-lint                                                       | staticcheck                                               |
| ---------------- | ----------------------------------------- | ------------------------------------------------------------------- | --------------------------------------------------------- |
| 提供元           | Go 公式                                   | golangci                                                            | Dominik Honnef                                            |
| リポジトリ       | [golang/go](https://github.com/golang/go) | [golangci/golangci-lint](https://github.com/golangci/golangci-lint) | [dominikh/go-tools](https://github.com/dominikh/go-tools) |
| ライセンス       | BSD-3-Clause                              | GPL-3.0                                                             | MIT                                                       |
| 位置づけ         | Go 標準ツール                             | メタリンター (複数リンター統合)                                     | 単体リンター                                              |
| 内蔵リンター数   | 1                                         | 100+                                                                | 1 (多数のチェック含む)                                    |
| 設定ファイル     | なし                                      | `.golangci.yaml`                                                    | `staticcheck.conf`                                        |
| 自動修正         | ❌                                        | ✅ (一部リンター)                                                   | ❌                                                        |
| CI 向け最適化    | ✅                                        | ✅ (差分チェック、キャッシュ)                                       | ⚠️ 限定的                                                 |
| staticcheck 含む | ❌                                        | ✅                                                                  | -                                                         |
| go vet 含む      | -                                         | ✅                                                                  | ❌                                                        |

### Guidelines

**→ golangci-lint を採用する。** staticcheck・go vet を含む 100+ のリンターを一括管理でき、差分チェック・キャッシュ・自動修正に対応。これ一つで十分。

- v2 系 (v2.0.0: 2025-03、本節は v2.16.0 まで確認): 設定ファイルは `version: "2"` が必須。`golangci-lint fmt` でフォーマッター (gofumpt / goimports 等) を実行でき、`golangci-lint migrate` で v1 設定から移行できる。staticcheck / stylecheck / gosimple は `staticcheck` に統合された
- 直近の変更 ([公式 changelog](https://golangci-lint.run/docs/product/changelog/)):
  - v2.12.0 (2026-05-01): `clickhouselint` 追加。`gomodguard_v2` が 2.1.0 へメジャー更新 (新設定形式)
  - v2.13.0 (2026-08-19): go1.27 対応。`exhaustruct` は非推奨となり `exhaustruct_v5` (新設定形式) へ置換。govet `modernize` で `fmtappendf` が削除、`waitgroup` が `waitgroupgo` へ改名
  - v2.15.0 (2026-10-16): `exhaustive` の設定キーが置換 (`explicit-exhaustive-switch` / `explicit-exhaustive-map` → `explicit-exhaustive`、`check` の `map` → `mapliteral`、`ignore-enum-members` → `ignore-constants`、`ignore-enum-types` → `ignore-types`)。旧キーは部分的に動作するが非推奨
  - v2.16.0 (2026-12-09): 依存リンターの更新とキャッシュ等の不具合修正のみ。新規リンター・非推奨化の記載なし
- `_v2` / `_v5` のような置換リンターや設定キーの改名はバージョン更新のたびに発生するため、`.golangci.yaml` の追従手順は [golangci-lint Maintenance Workflow](../go/golangci-lint-maintenance-policy.md) に従う

- 選定方針: 単体リンターを個別管理せず、1 つの設定ファイル・1 回の実行で必要なチェックを網羅できるものを優先する
- 採用条件: golangci-lint は Go プロジェクト全般 (CI・pre-commit・エディタ連携)
- 不採用条件: staticcheck / go vet の単体運用は golangci-lint を導入できない環境に限る (golangci-lint に内包されるため)
- 併用条件: なし (staticcheck・go vet は golangci-lint 経由で実行する)
- 更新条件: golangci-lint のマイナー更新ごと (リンターの追加・非推奨化・設定キー改名の有無を changelog で確認する)

## Container Build: Docker vs kaniko vs ko

| 比較項目        | Docker (BuildKit)                                 | kaniko (アーカイブ済み)                                                       | ko                                            |
| --------------- | ------------------------------------------------- | ----------------------------------------------------------------------------- | --------------------------------------------- |
| 提供元          | Docker Inc                                        | Google (upstream 終了)                                                        | Google (OSS)                                  |
| リポジトリ      | [moby/buildkit](https://github.com/moby/buildkit) | [GoogleContainerTools/kaniko](https://github.com/GoogleContainerTools/kaniko) | [ko-build/ko](https://github.com/ko-build/ko) |
| ライセンス      | Apache 2.0                                        | Apache 2.0                                                                    | Apache 2.0                                    |
| 現在の状態      | アクティブ                                        | ⚠️ 2025-06-03 にアーカイブ (read-only)。新規採用非推奨                        | アクティブ                                    |
| 対応言語        | 任意                                              | 任意                                                                          | Go 専用                                       |
| Dockerfile 不要 | ❌                                                | ❌                                                                            | ✅                                            |
| ビルド速度      | 中程度〜高速 (cache/並列依存)                     | 中程度                                                                        | 非常に高速                                    |
| CI での特権不要 | ⚠️ rootless BuildKit なら可能                     | ✅ (ただし未メンテ)                                                           | ✅                                            |
| イメージサイズ  | Dockerfile 依存                                   | Dockerfile 依存                                                               | 最小 (distroless ベース)                      |

### Guidelines

**→ Go アプリケーションには ko を採用する。** Dockerfile 不要で高速・最小イメージ・CI で特権不要。

- Go 以外の言語を含む / 複雑なビルドステップが必要な場合は Docker (BuildKit) を使用
- 特権なしで任意の Dockerfile をビルドしたい場合は BuildKit rootless (`moby/buildkit:rootless`) を検討。kaniko upstream はアーカイブ済みのため新規採用しない
- kaniko は Chainguard がフォーク ([chainguard-dev/kaniko](https://github.com/chainguard-dev/kaniko)) で保守を継続しているが、README 上「大きな機能追加の予定なし」・コンテナイメージ等のバイナリ成果物は非公開 (自前ビルドか Chainguard の有償イメージ) のため、新規採用しない判断は変えない

- 選定方針: Dockerfile の要否と CI での特権要否で選ぶ。Go 単体アプリは Dockerfile 不要・特権不要を優先する
- 採用条件: ko は Go 単体のアプリケーション。Docker (BuildKit) は Go 以外を含む / 複雑なビルドステップが必要な場合
- 不採用条件: kaniko (upstream アーカイブ済み、フォークは保守のみ) は新規採用しない
- 併用条件: Go サービスは ko、それ以外のイメージは BuildKit と、イメージ単位で使い分ける
- 更新条件: ko / BuildKit のメジャー更新、kaniko フォークの保守方針の変化、ベースイメージ方針の変更時

## Release Automation: GitHub Releases vs goreleaser vs semantic-release

| 比較項目         | GitHub Releases (手動) | goreleaser                                                        | semantic-release                                                                          |
| ---------------- | ---------------------- | ----------------------------------------------------------------- | ----------------------------------------------------------------------------------------- |
| 提供元           | GitHub                 | goreleaser                                                        | semantic-release                                                                          |
| リポジトリ       | - (GitHub 組み込み)    | [goreleaser/goreleaser](https://github.com/goreleaser/goreleaser) | [semantic-release/semantic-release](https://github.com/semantic-release/semantic-release) |
| ライセンス       | 商用 (GitHub に含む)   | MIT                                                               | MIT                                                                                       |
| 対応言語         | 任意                   | Go 中心 (他言語も可)                                              | 任意                                                                                      |
| クロスコンパイル | 手動                   | ✅ 自動                                                           | ❌                                                                                        |
| Changelog 生成   | 手動                   | ✅ 自動                                                           | ✅ 自動                                                                                   |
| バージョニング   | 手動                   | 手動 (Git tag)                                                    | ✅ 自動 (Conventional Commits)                                                            |
| バイナリ配布     | 手動アップロード       | ✅ (tar.gz, zip, deb, rpm)                                        | ❌                                                                                        |
| Docker イメージ  | 別途設定               | ✅ ビルド+プッシュ                                                | 別途設定                                                                                  |
| Homebrew 連携    | ❌                     | ✅                                                                | ❌                                                                                        |

### Guidelines

**→ Go プロジェクトには goreleaser を採用する。** クロスコンパイル + マルチプラットフォーム配布 + Docker イメージ + Homebrew を一括管理できる。

- Go 以外の言語で Conventional Commits ベースの自動バージョニングが欲しい場合は semantic-release を検討

- 選定方針: Go バイナリのクロスコンパイル・配布・イメージ公開を 1 つの設定で完結できるものを優先する
- 採用条件: goreleaser は Go のバイナリ / イメージを配布するプロジェクト。semantic-release は Conventional Commits から自動でバージョンを決めたい場合
- 不採用条件: GitHub Releases の手動運用は配布物が少なく自動化の利益が小さい場合に限る
- 併用条件: バージョン決定 (semantic-release 等) と成果物ビルド (goreleaser) を分ける場合のみ併用する
- 更新条件: goreleaser のメジャー更新 (v3 で失敗扱いになる警告が v2.18.1 で予告済み) や配布先 (Homebrew 等) の要件変更時

## API Documentation: go-swagger vs oapi-codegen vs swag

| 比較項目         | go-swagger                                                        | oapi-codegen                                                              | swag                                          |
| ---------------- | ----------------------------------------------------------------- | ------------------------------------------------------------------------- | --------------------------------------------- |
| 提供元           | go-swagger                                                        | oapi-codegen                                                              | swaggo                                        |
| リポジトリ       | [go-swagger/go-swagger](https://github.com/go-swagger/go-swagger) | [oapi-codegen/oapi-codegen](https://github.com/oapi-codegen/oapi-codegen) | [swaggo/swag](https://github.com/swaggo/swag) |
| ライセンス       | Apache 2.0                                                        | Apache 2.0                                                                | MIT                                           |
| アプローチ       | OpenAPI ↔ コード (双方向)                                         | OpenAPI → コード                                                          | コード → OpenAPI (アノテーション)             |
| 入力             | OpenAPI spec / Go コード                                          | OpenAPI spec (YAML/JSON)                                                  | Go コメント (アノテーション)                  |
| 出力             | Go サーバー/クライアントコード                                    | Go サーバー/クライアントコード                                            | OpenAPI JSON/YAML + Swagger UI                |
| 型安全性         | 高い                                                              | 高い                                                                      | 中程度 (アノテーション依存)                   |
| スキーマ駆動開発 | ✅                                                                | ✅ (スキーマファースト)                                                   | ❌ (コードファースト)                         |
| OpenAPI 3.x 対応 | ❌ (OpenAPI 2.0 のみ)                                             | ✅ (3.0。3.1 は v2.8.0 で初期対応、3.2 は v2.9.0 で一部対応)              | ⚠️ v1 系は Swagger 2.0。3.1 は v2.0.0 RC のみ |

### Guidelines

**→ oapi-codegen を採用する (スキーマファースト)。** API 設計を先に行い、型安全なコードを自動生成する。spec が Single Source of Truth となりチーム開発に最適。

- 既存コードからドキュメントを生成したい (コードファースト) 場合は swag を検討
- oapi-codegen v2.9.0 (2026-11-21) の破壊的変更: ジェネレーターと生成コードに Go 1.26 が必要、生成コードは runtime v1.9.0 以上が必要、リモート `$ref` (http(s)) は `allow-remote-refs-from` に列挙したホスト以外を既定で拒否 (`["*"]` で従来動作)。`schema-merging-behavior: v3` は v2.10.0 で既定化予定
- go-swagger は README 上 OpenAPI 3.x 非対応。swag の OpenAPI 3.1 対応は v2.0.0 RC (rc6) のみで正式版は未リリース (Releases で確認)

- 選定方針: OpenAPI spec を Single Source of Truth にでき、OpenAPI 3.x に対応するものを優先する
- 採用条件: oapi-codegen はスキーマファーストで API を設計する場合。swag は既存コードのアノテーションから spec を生成したい場合
- 不採用条件: go-swagger は OpenAPI 2.0 を前提とする既存資産がある場合を除き新規採用しない (3.x 非対応)
- 併用条件: 原則なし (同一 API で生成方向が逆になるため)。既存のコードファースト API を段階移行する間のみ swag と oapi-codegen を並走させる
- 更新条件: oapi-codegen のマイナー更新 (破壊的変更・既定値変更が多い)、swag v2 正式版リリース、go-swagger の OpenAPI 3 対応時

## Protocol Buffers: buf

| 比較項目             | buf                                                               |
| -------------------- | ----------------------------------------------------------------- |
| 提供元               | Buf Technologies                                                  |
| リポジトリ           | [bufbuild/buf](https://github.com/bufbuild/buf)                   |
| ライセンス           | Apache 2.0                                                        |
| 用途                 | protobuf の Lint / Format / Breaking Change 検出 / コード生成管理 |
| Lint                 | ✅ (スタイル・命名規則)                                           |
| Format               | ✅                                                                |
| Breaking Change 検出 | ✅                                                                |
| BSR (レジストリ)     | ✅ (Buf Schema Registry)                                          |
| protoc 代替          | ✅ (`buf generate`)                                               |

### Guidelines

**→ buf を採用する。** protobuf 開発のオールインワンツール。Lint・Format・Breaking Change 検出・コード生成を統一管理でき、protoc を直接使うより開発体験が大幅に向上する。

- 選定方針: protobuf の Lint・Format・破壊的変更検出・コード生成を 1 ツールで統一できるものを優先する
- 採用条件: protobuf / gRPC を扱うプロジェクト
- 不採用条件: protobuf を使わないプロジェクト。BSR (Buf Schema Registry) は外部レジストリ利用が要件に合わない場合は使わない
- 併用条件: `buf generate` から protoc プラグイン (protoc-gen-go / protoc-gen-go-grpc 等) を呼び出す形で併用する
- 更新条件: buf のメジャー更新、BSR の料金・利用条件の変更時

## Live Reload: air

| 比較項目               | air                                                                   |
| ---------------------- | --------------------------------------------------------------------- |
| 提供元                 | air-verse                                                             |
| リポジトリ             | [air-verse/air](https://github.com/air-verse/air)                     |
| ライセンス             | GPL-3.0                                                               |
| 用途                   | Go アプリケーションのライブリロード (ファイル変更検知 → 自動リビルド) |
| 設定ファイル           | `.air.toml`                                                           |
| カスタムビルドコマンド | ✅                                                                    |
| ファイル除外           | ✅ (glob パターン)                                                    |
| ログカラー             | ✅                                                                    |

### Guidelines

**→ air を採用する。** Go のローカル開発でファイル変更時に自動リビルド・再起動を行うデファクトツール。設定が `.air.toml` で宣言的に管理でき、チームで統一しやすい。

- 選定方針: 設定ファイルで宣言的に管理でき、チームで挙動を統一できるものを優先する
- 採用条件: ローカル開発でサーバー等を頻繁に再ビルド・再起動する Go アプリケーション
- 不採用条件: CLI / ライブラリなど常駐プロセスがないプロジェクト。GPL-3.0 は開発時ツールとしての利用に限る (配布物に含めない)
- 併用条件: なし (ローカル開発専用)
- 更新条件: air のメジャー更新、ライセンス変更、メンテナンス停止時

## Vulnerability Scanning (Go): govulncheck

| 比較項目       | govulncheck                                   |
| -------------- | --------------------------------------------- |
| 提供元         | Go 公式                                       |
| リポジトリ     | [golang/vuln](https://github.com/golang/vuln) |
| ライセンス     | BSD-3-Clause                                  |
| 用途           | Go モジュールの既知脆弱性検出                 |
| 脆弱性 DB      | Go Vulnerability Database (公式)              |
| 到達可能性分析 | ✅ (実際に呼ばれるコードパスのみ報告)         |
| JSON 出力      | ✅                                            |
| CI 統合        | ✅ (`go install` で導入可能)                  |

### Guidelines

**→ govulncheck を採用する。** Go 公式の脆弱性スキャナー。到達可能性分析により誤検知が少なく、実際に影響のある脆弱性のみを報告する。Trivy と併用することで多層防御を実現。

- 選定方針: Go 公式の脆弱性 DB を使い、到達可能性分析で誤検知を抑えられるものを優先する
- 採用条件: Go モジュールを含むすべてのプロジェクト (CI で実行)
- 不採用条件: なし (Go モジュールがない場合は対象外)
- 併用条件: コンテナイメージ・OS パッケージ・IaC の検査は Trivy 等と併用する
- 更新条件: govulncheck の出力形式・CI 統合方法の変更、Go Vulnerability Database の運用変更時

## Mock Generation: gomock vs mockery vs moq

| 比較項目           | gomock (uber-go/mock)                           | mockery                                             | moq                                           |
| ------------------ | ----------------------------------------------- | --------------------------------------------------- | --------------------------------------------- |
| 提供元             | Uber (golang/mock から移行)                     | vektra                                              | Mat Ryer                                      |
| リポジトリ         | [uber-go/mock](https://github.com/uber-go/mock) | [vektra/mockery](https://github.com/vektra/mockery) | [matryer/moq](https://github.com/matryer/moq) |
| ライセンス         | Apache 2.0                                      | BSD-3-Clause                                        | MIT                                           |
| 最新バージョン     | v0.6.0 (2025-08)                                | v3.9.2 (2026-11-23)                                 | v0.8.1 (2026-10-14)                           |
| アプローチ         | コード生成 + DSL                                | コード生成 (testify/mock ベース)                    | コード生成 (関数フィールド)                   |
| コード生成ツール   | `mockgen`                                       | `mockery`                                           | `moq`                                         |
| go generate 対応   | ✅                                              | ✅                                                  | ✅                                            |
| Generics 対応      | ✅                                              | ✅                                                  | ✅                                            |
| 呼び出し順序検証   | ✅ (`InOrder`, `gomock.InOrder`)                | ✅ (`.On().After()`)                                | ❌                                            |
| 呼び出し回数検証   | ✅ (`Times`, `MinTimes`, `MaxTimes`)            | ✅ (`.Times()`)                                     | ❌ (手動で実装)                               |
| 引数マッチャー     | ✅ (豊富: `Any`, `Eq`, カスタム)                | ✅ (testify の `mock.Anything` 等)                  | ❌ (関数内で自前検証)                         |
| 外部依存           | なし                                            | testify                                             | なし                                          |
| 生成コードの複雑さ | 中程度 (Controller + Recorder)                  | 中程度 (testify/mock 埋め込み)                      | 低い (シンプルな struct)                      |
| 学習コスト         | 中程度                                          | 低い (testify 利用者なら容易)                       | 非常に低い                                    |

### Guidelines

**→ mockery を採用する (testify 利用プロジェクト)。** testify/mock ベースのコード生成により、既に testify を使っているプロジェクトでは学習コストが最小。v3 で設定が `packages` ベースに統一され、`go generate` との統合も改善。

- testify に依存したくない / よりシンプルな mock が欲しい場合は moq を検討。関数フィールドベースで IDE 補完が効きやすく、生成コードが読みやすい
- 呼び出し順序・回数の厳密な検証が必要な場合は gomock を検討。DSL が最も表現力が高い
- `golang/mock` はアーカイブ済み。gomock を使う場合は必ず `go.uber.org/mock` を使用すること

- 選定方針: 既存のテストライブラリ (testify の有無) と、検証の厳密さ (呼び出し順序・回数) の必要度で選ぶ
- 採用条件: mockery は testify を使うプロジェクト。moq は外部依存なしでシンプルな mock が欲しい場合。gomock は呼び出し順序・回数を DSL で厳密に検証したい場合
- 不採用条件: `golang/mock` (アーカイブ済み) は使わない
- 併用条件: 原則なし (1 プロジェクトで mock 生成方式を統一する)。mockery は `template: matryer` で moq 形式も生成できるため、方式の混在は mockery の設定で吸収する
- 更新条件: 各ツールのメジャー更新、新しい Go バージョン対応のリリース時 (mockery / moq は Go のリリースごとに `golang.org/x/tools` 追従版を出している)

## Mutation Testing: gremlins vs go-mutesting vs ooze

| 比較項目       | gremlins                                                           | go-mutesting                                                          | ooze                                                    |
| -------------- | ------------------------------------------------------------------ | --------------------------------------------------------------------- | ------------------------------------------------------- |
| 提供元         | go-gremlins                                                        | Avito (zimmski/go-mutesting のフォーク)                               | gtramontina (個人)                                      |
| リポジトリ     | [go-gremlins/gremlins](https://github.com/go-gremlins/gremlins)    | [avito-tech/go-mutesting](https://github.com/avito-tech/go-mutesting) | [gtramontina/ooze](https://github.com/gtramontina/ooze) |
| ドキュメント   | [gremlins.dev](https://gremlins.dev/)                              | README                                                                | README                                                  |
| ライセンス     | Apache-2.0                                                         | MIT                                                                   | MIT                                                     |
| 提供形態       | CLI                                                                | CLI                                                                   | Go テストとして実行 (`ooze.Release(t)` + build tag)     |
| 最新バージョン | v0.10.2 (2026-12-24)。0.x のため互換性保証なし                     | 未確認                                                                | 未確認                                                  |
| 設定           | `.gremlins.yaml` (v0.8.0 で未知キーはエラー)                       | YAML 設定ファイル                                                     | Go コード (オプション関数)                              |
| 閾値で失敗     | ✅ `--threshold-efficacy` / `--threshold-mutant-coverage`          | 未確認                                                                | ✅ `WithMinimumThreshold`                               |
| 抑制コメント   | ✅ `//nomutant` (v0.7.0)                                           | ✅ `// mutator-disable-func` 等                                       | ⚠️ ファイル単位 (`IgnoreSourceFiles`)                   |
| 実行の高速化   | ✅ `--test-selection` (v0.10.0 で既定) / `--schemata`              | 未確認                                                                | ⚠️ `Parallel()`                                         |
| CI 向け出力    | ✅ `--ci-output` (key=value)、安定した mutant ID                   | ✅ JSON / HTML レポート                                               | ⚠️ 終了コードのみ (閾値未達で非 0)                      |

### Guidelines

**→ gremlins を採用する。** CLI として既存の Go テストに対して実行でき、テスト効力 (efficacy) とミューテーターカバレッジの閾値を CI の品質ゲートにできる。v0.7.0 / v0.8.0 (2026-12) で閾値の有効化・`//nomutant`・テスト選択による高速化・CI 向け出力が入り、CI 運用に必要な機能が揃った。

- v0.7.0 (2026-12-01) で閾値が実際に効くようになったため、従来通過していた実行が終了コード 10 / 11 で失敗し得る。ビルド・インストールに Go 1.27 が必要
- v0.8.0 (2026-12-06) の破壊的変更: `testdata/` と `vendor/` は変異対象外、`.gremlins.yaml` の未知キーはエラー、Docker イメージのタグは `X.Y.Z` と `latest` のみ。新しい終了コード 19 / 20 / 130 が追加された
- v0.9.0 (2026-12-14) と v0.10.0 (2026-12-21) は既定値の変更でスコアが変わり得るため、更新時に閾値を見直す。v0.9.0 は 4 つの mutator (`invert-logical` 等) を既定で有効にし、`mutants_total` を全ミュータントの数へ変更した。v0.10.0 はテスト選択を既定で有効にした (`--test-selection=false` で戻せる)。`--threshold-mcover` は `--threshold-mutant-coverage` へ改名され、旧名は 2.0 まで警告付きで動く ([Upgrading](https://gremlins.dev/latest/upgrading/))
- v0.10.0 の `--schemata` はテストのビルドを実行ごとに 1 回へ減らす (既定は無効)。v0.10.2 (2026-12-24) は `GOFLAGS` にカバレッジ指定があるときの誤った LIVED 判定を修正した ([Releases](https://github.com/go-gremlins/gremlins/releases))
- 大規模モジュールでは実行に数時間かかり得る (README) ため、PR ごとではなく定期実行や差分 (`--diff`) に限定する

- 選定方針: 既存の `go test` をそのまま使え、閾値で CI の品質ゲートにできるものを優先する
- 採用条件: gremlins はテストの効力を CI で継続的に計測したい場合。ooze はテストコード内で完結させたい (追加 CLI を入れたくない) 場合
- 不採用条件: go-mutesting は最新リリース・保守状況を確認できない (GitHub の Releases に情報なし、未確認) ため新規採用しない。0.x のツールに後方互換を求める運用 (設定の長期固定) には向かない
- 併用条件: なし (同一責務のため)
- 更新条件: gremlins のマイナー更新ごと (0.x のため設定・終了コードが変わり得る)、v1.0 リリース時
