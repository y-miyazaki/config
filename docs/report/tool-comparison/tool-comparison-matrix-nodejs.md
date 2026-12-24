# Tool Comparison Matrix (Node.js)

Node.js / フロントエンド開発に特化したツール選定の判断材料。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-24 | リポジトリ中立化: 特定リポジトリの採用状況・ファイル名・固定バージョン等の記述を削除または条件の形に一般化した (推奨ツールは変更なし。外部情報の再確認はしていない)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| 2026-12-20 | 定期更新: 各表に `最新版` 行を追加 (GitHub タグ / npm registry で確認)。pnpm 12 (Rust 書き直し、12.0.0 は 2026-08-26、npm `latest` は 12.30.1) と破壊的変更を pnpm.io の 12.0 リリースノートで確認し追記。npm 12 (2026-07-08 GA) の install scripts 既定無効を GitHub Changelog で確認し、Package Manager 表に「依存のインストールスクリプト」行を追加 (yarn は未確認)。Biome のライセンスを MIT / Apache-2.0 のデュアルに訂正 (リポジトリの LICENSE-MIT / LICENSE-APACHE と npm で確認)。Oxlint のルール数 885+ と型認識 Lint の tsgolint / tsrs、Oxfmt の対応言語と Prettier 一致率 約 99% を oxc.rs で更新。Vite+ 1.0 (2026-09-28) を npm で確認。本リポジトリが Biome ではなく Prettier を使用、pnpm 11 を固定している点を追記。pnpm 12 の Node.js 要否、pnpm 11 のサポート期間、Bun 1.5 の変更内容は未検証。判断 (Linter / Formatter / Package Manager) は維持 |
| 2026-11-18 | 全般最新化: Biome v2.6 の Markdown/YAML/SCSS 対応を反映。Oxlint (Linter) / Oxfmt (Formatter) / Bun (Package Manager) を追加。pnpm 11 の既定値変更を追記。yarn の提供元表記を公式サイトに合わせて修正                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| 2026-08-23 | Biome HTML/SVG Formatter が実験的である点を公式 Language support に合わせて訂正 (Lint は ✅、Format は 🟡)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| 2026-06-17 | 全般最新化: Biome v2.5.0 HTML/SVG 対応反映、Formatter 推奨を Biome に変更                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| 2026-05-21 | History セクション追加                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| 2026-05-11 | 初版作成。Linter / Formatter / Package Manager を比較                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |

## Linter: Biome vs deno lint vs ESLint vs Oxlint

| 比較項目           | Biome                                             | deno lint                                         | ESLint                                            | Oxlint                                                    |
| ------------------ | ------------------------------------------------- | ------------------------------------------------- | ------------------------------------------------- | --------------------------------------------------------- |
| 提供元             | Biome                                             | Deno                                              | ESLint                                            | Oxc                                                       |
| リポジトリ         | [biomejs/biome](https://github.com/biomejs/biome) | [denoland/deno](https://github.com/denoland/deno) | [eslint/eslint](https://github.com/eslint/eslint) | [oxc-project/oxc](https://github.com/oxc-project/oxc)     |
| ドキュメント       | [biomejs.dev](https://biomejs.dev)                | [docs.deno.com](https://docs.deno.com)            | [eslint.org](https://eslint.org)                  | [oxc.rs](https://oxc.rs/docs/guide/usage/linter.html)     |
| ライセンス         | MIT / Apache-2.0 (選択可)                         | MIT                                               | MIT                                               | MIT                                                       |
| 最新版             | 2.6.11 (2026-12-12)                               | Deno 2.9.9 (2026-12-08)                           | v10.17.0 (2026-12-11)                             | 1.98.0 (2026-12-14)                                       |
| 実装言語           | Rust                                              | Rust                                              | JavaScript                                        | Rust                                                      |
| プラグインシステム | ⚠️ 限定的 (JS プラグインは Developer preview)     | ❌                                                | ✅ 豊富 (エコシステム最大)                        | ⚠️ 限定的 (JS プラグインは alpha、ESLint プラグイン互換)  |
| TypeScript 対応    | ✅ 組み込み                                       | ✅ 組み込み                                       | ✅ (typescript-eslint)                            | ✅ 組み込み (型認識 Lint は tsgolint / tsrs バックエンド) |
| 実行速度           | 非常に高速                                        | 非常に高速                                        | 低速                                              | 非常に高速 (公式: ESLint 比 50〜100x)                     |
| フォーマッター統合 | ✅ 組み込み                                       | ✅ 組み込み                                       | ❌ (Prettier 併用)                                | ❌ (Oxfmt 併用)                                           |

### Guidelines

**→ 新規プロジェクトは Biome、既存プロジェクトは ESLint を採用する。**

- Biome: Lint + Format を一つのツールで高速に完結させたい新規プロジェクトに最適
- ESLint: プラグインエコシステム (React, Vue, a11y 等) が必要な場合 / 既存プロジェクトで移行コストが高い場合
- Oxlint: ESLint 互換ルール (公式記載 885+ ルール、Features 節では 889) を高速に実行したい場合。型認識 Lint は TypeScript 7.0 (Go 実装) ベースの tsgolint と TypeScript 7.1 ベースの Rust 移植 tsrs の 2 バックエンドを提供 (成熟度の表記なし)。ESLint との併用 (高速チェックを Oxlint、プラグイン依存ルールを ESLint) も可能。Format は別ツール (Oxfmt / Prettier / Biome)
- deno lint: Deno ランタイムを採用している場合のみ
- 選定方針 / 採用・不採用条件: 必要なプラグイン (React / Vue / a11y 等) が揃うかを最優先し、揃うなら速度と単一ツール化で Biome / Oxlint を選ぶ。必須プラグインが Biome / Oxlint にない場合は ESLint を採用し、Biome / Oxlint は採用しない
- 併用条件: Oxlint (高速チェック) + ESLint (プラグイン依存ルール) の併用のみ。Biome と Oxlint の併用はルールが重複するため行わない
- 更新条件: Biome / Oxlint の JS プラグインが alpha・preview を抜けた時点、ESLint のメジャーリリース時に再評価する

## Formatter: Biome vs dprint vs Oxfmt vs Prettier

| 比較項目   | Biome                                                               | dprint                                            | Oxfmt                                                                                                    | Prettier                                                  |
| ---------- | ------------------------------------------------------------------- | ------------------------------------------------- | -------------------------------------------------------------------------------------------------------- | --------------------------------------------------------- |
| 提供元     | Biome                                                               | dprint                                            | Oxc                                                                                                      | Prettier                                                  |
| リポジトリ | [biomejs/biome](https://github.com/biomejs/biome)                   | [dprint/dprint](https://github.com/dprint/dprint) | [oxc-project/oxc](https://github.com/oxc-project/oxc)                                                    | [prettier/prettier](https://github.com/prettier/prettier) |
| ライセンス | MIT / Apache-2.0 (選択可)                                           | MIT                                               | MIT                                                                                                      | MIT                                                       |
| 最新版     | 2.6.11 (2026-12-12)                                                 | 0.67.1 (2026-12-12)                               | 0.83.0 (2026-12-14)                                                                                      | 3.10.3 (2026-12-14)                                       |
| 実装言語   | Rust                                                                | Rust                                              | Rust                                                                                                     | JavaScript                                                |
| 対応言語   | JS/TS/JSON/CSS/SCSS/GraphQL/Markdown/YAML。HTML/SVG Format は実験的 | JS/TS/JSON/MD/TOML 等                             | JS/TS/JSON/CSS/SCSS/Less/YAML/TOML/HTML/Angular/Vue/Svelte/Markdown/MDX/GraphQL/Handlebars 等 (公式記載) | JS/TS/CSS/HTML/JSON/YAML/MD 等                            |
| 実行速度   | 非常に高速                                                          | 非常に高速                                        | 非常に高速 (公式: Prettier 比 約 30x、Biome 比 約 2x)                                                    | 低速                                                      |
| Lint 統合  | ✅                                                                  | ❌                                                | ❌ (Oxlint 併用)                                                                                         | ❌                                                        |

### Guidelines

**→ Biome を採用する。** Lint + Format 統合により JS/TS/CSS/SCSS/JSON/GraphQL に加え Markdown/YAML (v2.6 で追加) を高速にカバー。Node.js 不要。HTML/SVG の Lint は対応済みだが Formatter は実験的 (公式 Language support、opt-in 要)。

- Biome: Lint と統合して一つのツールで完結させたい場合。安定 Format が必要な HTML は Prettier 併用を検討。Markdown の Prettier 互換は約 92%、YAML は 100% (v2.6 公式ブログ)
- Prettier: 安定した HTML フォーマットが必要な場合 / プラグイン言語対応が必要な場合
- Oxfmt: Prettier 出力との互換を重視しつつ高速化したい場合。Prettier の出力を基準とし、実コードの conformance suite で約 99% のファイルが Prettier と一致 (公式記載、差分は divergence として記録)。import 整列・Tailwind クラス整列を内蔵。公式 docs に安定版/ベータの区分記載はなく、バージョンは 0.x (0.83.0) のため、採用前に Release を確認する
- dprint: Prettier 互換の出力で高速化したい / プラグインで対応言語を拡張したい場合
- 選定方針 / 採用・不採用条件: 対象言語の Format が安定版で提供されることを必須とし、Lint と統合できるなら Biome、Prettier 出力との一致を最優先するなら Prettier / Oxfmt を選ぶ。対象言語が実験的扱いのツールはその言語には採用しない
- 併用条件: 安定した HTML 整形が必要な場合のみ Biome + Prettier を言語ごとに分けて併用する
- 更新条件: Biome の HTML Format / Markdown 互換、Oxfmt の 1.0 到達時に再評価する
- Vite+ (MIT) は Vite / Vitest / Oxlint / Oxfmt を `vp` コマンドで統合する開発ツールチェーン。npm の `vite-plus` は 1.0.0 (2026-09-28) で正式版となり、最新は 1.11.1 (2026-12-18)。Oxlint + Oxfmt を採用する場合は選択肢になる
- JS/TS アプリがなく Markdown が大半を占めるリポジトリ: Biome の Markdown 整形は Prettier 互換 約 92% のため、Prettier を使っている場合は継続する。Biome への置き換えは Markdown 互換の向上を確認してから再評価する

## Package Manager: Bun vs npm vs pnpm vs yarn

| 比較項目                     | Bun                                                      | npm                                       | pnpm                                      | yarn (v4+)                                        |
| ---------------------------- | -------------------------------------------------------- | ----------------------------------------- | ----------------------------------------- | ------------------------------------------------- |
| 提供元                       | Bun (Anthropic 傘下)                                     | npm Inc (GitHub)                          | pnpm                                      | Yarn Contributors                                 |
| リポジトリ                   | [oven-sh/bun](https://github.com/oven-sh/bun)            | [npm/cli](https://github.com/npm/cli)     | [pnpm/pnpm](https://github.com/pnpm/pnpm) | [yarnpkg/berry](https://github.com/yarnpkg/berry) |
| ドキュメント                 | [bun.com/docs](https://bun.com/docs/pm/cli/install)      | [docs.npmjs.com](https://docs.npmjs.com)  | [pnpm.io](https://pnpm.io)                | [yarnpkg.com](https://yarnpkg.com)                |
| ライセンス                   | MIT (JavaScriptCore 等は LGPL-2)                         | Artistic-2.0                              | MIT                                       | BSD-2-Clause                                      |
| 最新版                       | 1.5.0 (2026-12-18)                                       | 12.2.3 (2026-11-18)                       | 12.30.1 (2026-12-17) / 11 系 11.29.1      | 4.19.0 (2026-11-21)                               |
| ディスク効率                 | 高い (hardlink / clonefile、isolated linker)             | 低い (node_modules 肥大化)                | 高い (content-addressable store)          | 中程度 (PnP)                                      |
| インストール速度             | 高速 (公式: npm 比 最大 25x)                             | 中程度                                    | 高速                                      | 高速                                              |
| Monorepo 対応                | ✅ workspaces                                            | ✅ workspaces                             | ✅ workspaces (高機能)                    | ✅ workspaces                                     |
| 厳格な依存解決               | ⚠️ isolated linker (monorepo 新規は既定、単一は hoisted) | ❌ (hoisting)                             | ✅ (デフォルトで厳格)                     | ✅ (PnP)                                          |
| Node.js 同梱                 | ❌ (独自ランタイム。`bun install` 単体でも利用可)        | ✅                                        | ❌                                        | ❌ (corepack)                                     |
| 依存のインストールスクリプト | ✅ 既定で無効 (`trustedDependencies` で許可)             | ✅ v12 で既定無効 (`allowScripts` で許可) | ✅ 許可制 (`allowBuilds`、pnpm 11〜)      | 未確認                                            |

### Guidelines

**→ pnpm を採用する。** ディスク効率・速度・厳格な依存解決 (幽霊依存の防止) で優位。Monorepo にも最適。

- pnpm 12 (12.0.0 は 2026-08-26) は Rust で書き直した stable 版。公式は「一部の差分を除き pnpm 11 のコマンド・フラグ・設定・lockfile 形式を維持」とし、主な破壊的変更は `--frozen-lockfile false` の廃止 (`--no-frozen-lockfile` を使用)、`--resolution-only` の廃止 (`pnpm peers check`)、Git 依存の HTTPS 解決、`sudo` 下のグローバルコマンド拒否、循環依存を含む lockfile の初回差分。npm registry の dist-tag `latest` は 2026-12-20 時点で 12.30.1 (11 系は `latest-11` = 11.29.1)。pnpm 11 のサポート期間は公式ページに記載がなく未確認
- pnpm 11 の変更点: Node.js 22 以上が必須。`minimumReleaseAge` 既定 1440 (1 日)、`blockExoticSubdeps` / `strictDepBuilds` 既定 true、依存のビルドスクリプトは `allowBuilds` による許可制 (pnpm 10 から `pnpm-v10-to-v11` codemod で移行可能)
- 追加セットアップ不要で始めたい小規模プロジェクトでは npm でも可。npm 12 (2026-07-08 GA) は依存のライフサイクルスクリプトと暗黙の `node-gyp` ビルドを既定で無効化し (`allowScripts`、`npm approve-scripts`)、Git / リモート URL 依存も既定で拒否 (`--allow-git` / `--allow-remote`) するため、サプライチェーン対策の既定値で pnpm との差が縮まった
- PnP による Zero-Install を活用したい場合は yarn (v4+) を検討
- pnpm 11 から 12 への更新: 設定互換は高いが、lockfile の初回差分と mise / Renovate 側の 12 系対応を試験環境で確認してから上げる
- Bun: インストール高速化を優先する / Bun ランタイムを採用する場合。依存のライフサイクルスクリプトは既定で無効 (`trustedDependencies` で許可)、`minimumReleaseAge` に対応。単一オーナー (Anthropic) の依存となる点に留意
- 選定方針 / 採用・不採用条件: 厳格な依存解決とサプライチェーン対策の既定値 (スクリプト許可制・リリース待機) を優先する。厳格な依存解決が不要で追加導入を避けたい場合のみ npm を選び、PnP を前提にできない既存ツールが多い場合は yarn を採用しない
- 併用条件: なし (1 リポジトリ 1 パッケージマネージャ)。mise の npm バックエンドを使う場合も同じものに揃える
- 更新条件: pnpm 11 系のサポート終了告知、mise / Renovate の pnpm 12 対応状況が変わった場合に再評価する
