# Tool Comparison Matrix (AI Token Optimization)

AI Agent のトークン消費を減らすツールの選定・比較の判断材料。MCP Server に限らず、Hook・LLM API Proxy・サンドボックス実行を含めてレイヤー別に整理する。

- コード構造理解のツール (codebase-memory-mcp / jCodeMunch / Serena) は [Tool Comparison Matrix (MCP Server)](tool-comparison-matrix-ai-mcp-server.md) の Code Intelligence で扱う。
- Claude Code 固有の機能 (Code Mode / MCP tool search 等) は [Tool Comparison Matrix (AI Token Optimization: Claude Code)](tool-comparison-matrix-ai-token-optimization-claude.md) で扱う。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| ---------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-20 | 定期更新 (版・リンク・本リポジトリとの照合)。context-mode の「本リポジトリ採用」を ✅ に訂正 (2026-12-11 の採用判断と表が不一致だった)。Headroom のリポジトリ・ドキュメントを headroomlabs-ai / docs.headroomlabs.ai に更新し、本リポジトリの固定版を 0.46.0 に訂正 (2026-12-19 に更新済み)。公称削減率、`headroom wrap cursor` の記載、`HEADROOM_OFFLINE` を PyPI 0.46.0 の説明で確認して追記。最新版を更新 (context-mode v2.2.22、lean-ctx v3.12.25、mcp-compressor 0.40.4、mcp-rtk v1.6.0 は crates.io で MIT を確認)。context-mode v2.2.22 も Cursor に未対応 (README の対応 Agent 11 種)。Headroom の Proxy と Claude Code の MCP tool search・Code Mode の制約を公式ドキュメントで確認し併用条件に追記。比較候補 (squeez、terse-mcp) を補足に記載。採否は変更なし。未検証: mcp-compressor 0.40.4 での GitHub リモート MCP 接続、Headroom の Proxy が tool search のフィールドを転送するか、`headroom wrap cursor` の動作、rtk の v1.3.0 より新しい版、Cloudflare Code Mode / MCP Portal の変更、各 Stars (2026-12-11 の値のまま) |
| 2026-12-20 | context-mode と Headroom の併用を 2×2 (各 n=10、haiku、3,000 行のテスト出力を Bash で実行する課題) で実測し、「実セッション試行」に追記。併用時のみ入力側が約 10% 減ったが有意とは言えず (約 2.3σ、単一課題)、context-mode 単独では差なし。Headroom の経路は未検証、`ctx_resume` は未測定。採否は変更なし (追試待ち)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| 2026-12-11 | context-mode を L2 の採用に変更 (Claude Code のみ、plugin として `env/common/claude_plugins.txt` で導入、`ctx_execute` と `ctx_batch` は許可リストに入れない)。実測では削減を確認できておらず、効果は継続性と大きな出力の隔離に限る                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| 2026-12-11 | context-mode を実セッション (`claude -p`、haiku、n=3) で試行。Agent が Bash を直接使う課題では削減を確認できず、プラグインのツール定義分で入力側が約 2.5K 増えた (採否は変更なし)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| 2026-12-11 | context-mode の README (Why / Use cases / Benchmarks / 長時間セッション / Gateway / Security) を読み直し、削減以外の機能 (compaction 後の復帰、検索、外部送信、対応 Agent、Gateway) を比較表と節に追加。Cursor が対応 Agent にないことを採否の条件に追加                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| 2026-12-11 | context-mode を隔離環境で実測し、検証スクリプト `scripts/self/token/measure_context_mode.sh` を追加。59 KB 以上の出力のみ 96〜99% 削減、フックが大きな Read を拒否することを確認 (採否は変更なし)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| 2026-12-11 | MCP Server 文書の「Performance / Token Optimization」と「Web Fetch & Markdown Compression」から分離して新設。レイヤー別 (ツール定義 / 出力 / LLM API / コード実行) に再編し、context-mode と Cloudflare Code Mode を追加。Headroom を採用に更新し、「Headroom が rtk / lean-ctx を内部利用する」との記述を削除 (v0.34.0 で同梱を廃止、一次情報で確認)。各ツールの版・Stars を 2026-12-11 時点に更新 (削減率は全て提供元の自己申告)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| 2026-12-11 | 初版作成。旧 MCP Server 文書 (2026-06-17〜2026-11-18) の Headroom / mcp-rtk / rtk / lean-ctx の経緯と実測比較を引き継ぐ                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |

## レイヤーと対象

トークンは次の 4 か所で増える。ツールは削減する場所で分かれ、同じ場所を狙うツール同士は併用しない。

| レイヤー                 | 削減対象                                     | ツール                                |
| ------------------------ | -------------------------------------------- | ------------------------------------- |
| L1 ツール定義            | MCP ツールの JSON Schema                     | mcp-compressor、Cloudflare MCP Portal |
| L2 コマンド / ツール出力 | Shell 出力、ファイル読み込み、MCP レスポンス | context-mode、lean-ctx、mcp-rtk、rtk  |
| L3 LLM API リクエスト    | 会話履歴・ツール結果を含むリクエスト全体     | Headroom                              |
| L4 コード実行            | 中間結果をモデルに通さず、コードで絞って返す | Cloudflare Code Mode、context-mode    |

## 比較

| 比較項目                             | Cloudflare Code Mode / MCP Portal                                                                                                                               | context-mode                                                                                                                                | Headroom                                                                                                     | lean-ctx                                            | mcp-compressor                                                    | mcp-rtk                                                   | rtk                                            |
| ------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------ | --------------------------------------------------- | ----------------------------------------------------------------- | --------------------------------------------------------- | ---------------------------------------------- |
| 提供元                               | Cloudflare                                                                                                                                                      | mksglu (コミュニティ)                                                                                                                       | headroomlabs-ai (旧 chopratejas)                                                                             | yvgude                                              | Atlassian Labs                                                    | ThomasTartrau (コミュニティ)                              | rtk-ai                                         |
| リポジトリ                           | -                                                                                                                                                               | [GitHub](https://github.com/mksglu/context-mode)                                                                                            | [GitHub](https://github.com/headroomlabs-ai/headroom)                                                        | [GitHub](https://github.com/yvgude/lean-ctx)        | [GitHub](https://github.com/atlassian-labs/mcp-compressor)        | [GitHub](https://github.com/ThomasTartrau/mcp-rtk)        | [GitHub](https://github.com/rtk-ai/rtk)        |
| ドキュメント                         | [Blog](https://blog.cloudflare.com/code-mode-mcp/) / [MCP Portal](https://developers.cloudflare.com/changelog/post/2026-03-26-mcp-portal-context-optimization/) | [README](https://github.com/mksglu/context-mode#readme)                                                                                     | [Docs](https://docs.headroomlabs.ai/docs)                                                                    | [README](https://github.com/yvgude/lean-ctx#readme) | [README](https://github.com/atlassian-labs/mcp-compressor#readme) | [README](https://github.com/ThomasTartrau/mcp-rtk#readme) | [README](https://github.com/rtk-ai/rtk#readme) |
| ライセンス                           | 商用 (Cloudflare)                                                                                                                                               | ELv2 (source-available)                                                                                                                     | Apache-2.0                                                                                                   | Apache-2.0 (一部 `sdk/` `ee/` は別条件)             | Apache-2.0                                                        | MIT (crates.io 1.6.0 で確認)                              | Apache-2.0 (CLI)。`rtk-engine` は BUSL-1.1     |
| 言語                                 | N/A (SaaS)                                                                                                                                                      | TypeScript (Node.js 24.15+)                                                                                                                 | Python / Rust                                                                                                | Rust                                                | Rust (Python パッケージ)                                          | Rust                                                      | Rust                                           |
| 最新版 (2026-12-20)                  | -                                                                                                                                                               | v2.2.22 (2026-12-18。本リポジトリは v2.2.12 固定)                                                                                           | v0.46.0 (2026-12-09。本リポジトリも 0.46.0)                                                                  | v3.12.25 (2026-12-19)                               | 0.40.4 (2026-12-18。本リポジトリは 0.34.0 固定)                   | v1.6.0 (2026-04-23、crates.io)                            | v1.3.0 (2026-12-11 時点。以降は未確認)         |
| GitHub Stars (2026-12-11)            | N/A                                                                                                                                                             | 35.8k                                                                                                                                       | 81.9k (未照合)                                                                                               | 4.0k                                                | 148                                                               | 1 (2026-06 時点)                                          | 89.4k (未照合)                                 |
| レイヤー                             | L1 / L4                                                                                                                                                         | L2 / L4                                                                                                                                     | L3                                                                                                           | L2                                                  | L1                                                                | L2 (MCP レスポンスのみ)                                   | L2 (Bash 出力のみ)                             |
| 導入形態                             | リモート MCP (OAuth)                                                                                                                                            | Claude Code plugin / npm + Hook + MCP                                                                                                       | `headroom wrap claude` (Proxy) / Library / MCP                                                               | MCP + Shell Hook (Proxy は任意)                     | Proxy (他 MCP をラップ)                                           | Proxy (他 MCP をラップ)                                   | PreToolUse Hook (Bash 書き換え)                |
| 効果発動方式                         | Agent 呼び出し依存                                                                                                                                              | Hook で透過 + Agent 呼び出し                                                                                                                | Proxy / Library は透過。MCP 形態は Agent 呼び出し依存                                                        | Hook は透過                                         | 透過 (Proxy)                                                      | 透過 (Proxy)                                              | 透過 (Hook)                                    |
| 公称削減率 (自己申告)                | 99.9% (Cloudflare API 限定の例)                                                                                                                                 | 中央値 99.4% (10 KB 以上の出力、バイト換算)                                                                                                 | 4 つの Agent シナリオで入力 21〜57%、繰り返しの JSON・ログで 90% 以上                                        | 公称なし (README が旧ベンチ表を撤回)                | 公称なし                                                          | 60-90%                                                    | 60-90% (コマンド出力)                          |
| 可逆性                               | ✅ 無損失                                                                                                                                                       | ⚠️ 原本は SQLite に保存され検索可                                                                                                           | ⚠️ 有損失だが原本をキャッシュし `headroom_retrieve` で復元可                                                 | ⚠️ 読み取りモード依存                               | ✅ 定義のみ圧縮                                                   | ❌ 有損失                                                 | ❌ 有損失 (`git diff` の変更行を省略)          |
| 独立した実測                         | ❌                                                                                                                                                              | ⚠️ 本リポジトリで実測 (59 KB 以上の出力のみ 96〜99%)                                                                                        | ❌                                                                                                           | ⚠️ 本リポジトリで実測 (削減 0%)                     | ❌                                                                | ❌                                                        | ⚠️ 本リポジトリで実測 (37〜71%)                |
| ホスト実行からの分離                 | ✅ (V8 isolate)                                                                                                                                                 | ⚠️ `ctx_execute` がユーザー権限で実行                                                                                                       | -                                                                                                            | -                                                   | -                                                                 | -                                                         | -                                              |
| 対応 Agent                           | MCP クライアント全般                                                                                                                                            | 11 (Claude Code / Codex / Gemini CLI / Qwen Code / Pi / OMP / OpenCode / Copilot CLI / Kiro / VS Code / ZCode)。Cursor は README に記載なし | `headroom wrap` で Claude Code / Codex / Copilot / Cursor など 15 種 (PyPI の説明。Cursor は未検証)          | 未確認                                              | MCP クライアント全般                                              | stdio MCP 全般                                            | 18 Agent (README の記載、未照合)               |
| セッション継続 (compaction 後の復帰) | ❌                                                                                                                                                              | ✅ `ctx_resume` (2,048 B 以下のスナップショット)。README のベンチは 442,893 B → 2,019 B、本リポジトリでは未測定                             | 未確認                                                                                                       | ✅ (CCP: クロスセッションメモリ。旧文書の記載)      | ❌                                                                | ❌                                                        | ❌                                             |
| 全出力の索引・検索                   | ❌                                                                                                                                                              | ✅ SQLite FTS5 (`ctx_search`)。大きな出力の原本が残る                                                                                       | ⚠️ 圧縮した原本のみ `headroom_retrieve`                                                                      | 未確認                                              | ❌                                                                | ❌                                                        | ❌                                             |
| 外部送信                             | ホスト型 (Cloudflare 経由)                                                                                                                                      | ✅ なし (README: zero telemetry、オフライン動作)。有料の Gateway は別製品で、リクエストがそのサーバーを経由する                             | ⚠️ beacon は既定で有効 (`HEADROOM_BEACON=off` で停止。`HEADROOM_OFFLINE=1` は更新確認なども含めて全て止める) | 未確認                                              | ✅ なし (ローカル Proxy)                                          | ✅ なし (ローカル Proxy)                                  | 未確認                                         |
| 本リポジトリ採用                     | ❌                                                                                                                                                              | ✅ (Claude Code のみ、plugin v2.2.12)                                                                                                       | ✅ (mise 固定、0.46.0)                                                                                       | ❌ (2026-11-18 不採用)                              | ✅                                                                | ❌                                                        | ❌ (2026-11-18 不採用)                         |

注意:

- 削減率は全て提供元の自己申告で、測り方 (バイト / トークン、対象、サンプル数) が揃っていない。ツール間で数値を直接比較しない。
- Headroom は v0.34.0 (2026-07-31) で rtk と lean-ctx の同梱を廃止した。rtk と lean-ctx は Headroom 経由では使えないため、個別に評価する。
- Stars は取得時点の値。Headroom と rtk は値が大きく、他の指標との照合は未実施。
- Cloudflare の 99.9% は Cloudflare API 全体を `search()` と `execute()` の 2 ツールで公開した例で、他の MCP サーバーには当てはまらない。

## Hook 型 CLI Proxy: lean-ctx vs rtk

**用語整理:** **rtk** ([rtk-ai/rtk](https://github.com/rtk-ai/rtk)) は PreToolUse Hook で Bash コマンドを書き換え、シェル出力を圧縮する CLI。**mcp-rtk** ([ThomasTartrau/mcp-rtk](https://github.com/ThomasTartrau/mcp-rtk)) は MCP レスポンス JSON を圧縮するプロキシで、別製品・別レイヤー。

| 比較項目            | lean-ctx                                     | rtk                                     |
| ------------------- | -------------------------------------------- | --------------------------------------- |
| 提供元              | yvgude                                       | rtk-ai                                  |
| リポジトリ          | [GitHub](https://github.com/yvgude/lean-ctx) | [GitHub](https://github.com/rtk-ai/rtk) |
| 適用レイヤー        | Shell Hook + MCP Server                      | Shell Hook のみ                         |
| Cursor 統合         | `lean-ctx wrap` / setup (APM hooks なし)     | `rtk init -g --agent cursor`            |
| 削減方針            | 情報保全優先 (passthrough rules)             | 積極的圧縮 (60-90%)                     |
| `git diff` 巨大出力 | 素通し                                       | 高削減 (他者実測 99% 級)                |
| 再読込キャッシュ    | ✅ (~13 tokens / 再読み込み)                 | ❌                                      |
| Read / Grep 置換    | ✅ (`hook redirect` + MCP)                   | ❌ (Bash のみ)                          |
| 本リポジトリ採用    | ❌ (2026-11-18 不採用)                       | ❌ (2026-11-18 不採用)                  |

参考: [rtk vs lean-ctx 実測比較 (Elcamy Tech Blog)](https://blog.elcamy.com/articles/token-killer-bench)

## 実測比較 (2026-11-18、本リポジトリ)

環境は aarch64、見積もりは `bytes / 4`。lean-ctx 3.12.2 と rtk (oss) を比較した。

| ケース                             | raw (tokens)     | lean-ctx | rtk | 備考                                                                  |
| ---------------------------------- | ---------------- | -------- | --- | --------------------------------------------------------------------- |
| `git status`                       | 221              | 0%       | 59% | rtk は書式を変更 (`On branch` 行が消える)                             |
| `git diff HEAD~3`                  | 8,680            | 0%       | 47% | rtk は変更行 685 件のうち約 196 件のみ残す (要約表示。全体は読めない) |
| `git log -n 30`                    | 2,303            | 0%       | 56% | rtk はハッシュ・作者・件名のみ                                        |
| `ls -la`                           | 98               | 0%       | 71% |                                                                       |
| `find scripts -type f`             | 463              | 0%       | 37% | rtk は 1 行に複数ファイルをまとめる                                   |
| `grep -rn` / `git log -p` / `bats` | 724 / 1,794 / 92 | 0%       | 0%  | 両ツールとも素通し                                                    |

- lean-ctx のシェル出力は無損失で、単発の実行では削減されない。効果は同一出力の再実行を `[unchanged …]` に置き換える重複排除に限られ、これは未測定。
- rtk は削減できるが有損失。`git diff` の変更行を省略するため、レビューや原因調査では全体を読めない。
- lean-ctx は導入時の `onboard` が `AGENTS.md`、`.claude/settings.local.json`、`~/.claude/CLAUDE.md` を確認なしに変更し、`postinstall` の無効化方針とも衝突した。権限 4 ファイルの同期と `BASH_ENV` による Bats テストへの影響も維持コストになった。
- 再導入する場合は、同一コマンドの再実行を含む測定で重複排除の効果を確認してから判断する。

## 実測比較: context-mode (2026-12-11、本リポジトリ)

検証スクリプト `scripts/self/token/measure_context_mode.sh` で測定した。npm パッケージ (v2.2.12) を一時ディレクトリに展開し、一時 HOME で MCP サーバーとフックだけを起動する。グローバル導入、plugin 登録、設定ファイルの変更は行わない。実行前後で `~/.claude/settings.json`、`~/.context-mode`、リポジトリの差分・未追跡ファイル・無視パス一覧が変わらないことを同スクリプトが確認する (結果: 変更なし)。既存の無視ファイルの内容変更は検知できない。

| ケース                 | raw (bytes) | context-mode (intent なし) | context-mode (intent あり) |
| ---------------------- | ----------- | -------------------------- | -------------------------- |
| `git status`           | 975         | 975                        | 987                        |
| `git diff HEAD~3`      | 59,482      | 2,225                      | 2,253                      |
| `git log -n 30`        | 6,782       | 6,782                      | 6,739                      |
| `ls -la`               | 3,115       | 3,115                      | 3,131                      |
| `find scripts -type f` | 2,235       | 2,235                      | 2,251                      |
| `grep -rn`             | 2,501       | 2,501                      | 2,517                      |
| `git log -p -n 5`      | 6,643       | 6,643                      | 6,645                      |
| 合成ログ (2,000 行)    | 140,904     | 1,739                      | 1,767                      |

- 6.8 KB 以下の出力は、intent なしでは raw と同じバイト数、intent ありでは -43〜+16 bytes の範囲で、ほぼ素通しになる。削減されたのは 59 KB 以上の出力 (`git diff HEAD~3` で 96%、合成ログで 99%)。素通しと削減の境界は README の `OUTPUT_CAP` (16,384 B) であり、この間のサイズは測っていない。
- 大きな出力の原本は索引に保存され、`ctx_search` で中間の行 (合成ログの 1,500 行目) を取り出せた。無損失ではないが、原本は失われない。
- PreToolUse フックは、サイズが上限を超える Read を拒否し (140,904 B のファイル全体)、`offset` と `limit` 付きの Read は許可した。大きなファイルの全体読みが、Agent に `ctx_execute` などへ誘導される。
- 制限: 測定は `ctx_execute` を直接呼んだもの。実セッションの削減量は、Agent がどれだけ `ctx_execute` を選ぶか、フックが何を差し戻すかで変わる。Headroom との併用効果は測っていない。`git diff HEAD~3` の raw は作業ツリーの状態に依存する。
- 再実行: `bash scripts/self/token/measure_context_mode.sh` (Node 24.15 以上と npm が必要。`--package-dir` で展開済みパッケージを使うと npm を使わない)。

### context-mode の削減以外の機能

README (v2.2.12) の記載を、本リポジトリの実測 (上の表) とは分けて整理する。以下は README の主張で、本リポジトリでは未検証。

- **compaction 後の復帰:** 大きなツール出力は `context.db` に保存され、compaction 時に 2,048 B 以下のスナップショットが残る。復帰後は `ctx_resume` で状態を、`ctx_search` で過去の出力をキーワードで引ける。README のベンチ (`e-long-session`) は 442,893 B の履歴が 2,019 B のブロックになる。
- **データの扱い:** プラグインは全データを `~/.context-mode` (プロジェクトごとの `context.db`) に置き、テレメトリを持たず、インストール後はオフラインで動く。ネットワークを使うのは、Agent が頼んだ URL の取得、`doctor` の版確認、`upgrade` などユーザーが起動した操作のみ。
- **Code Mode 相当:** Agent が短いスクリプトを書き、サンドボックスが出力のうち印字した部分だけを返す。これは Claude Code 固有の Code Mode ([Tool Comparison Matrix (AI Token Optimization: Claude Code)](tool-comparison-matrix-ai-token-optimization-claude.md)) とは別の実装で、Agent を問わない。
- **フックの転送:** 大きな Read、curl、WebFetch を、`ctx_execute` や `ctx_index` + `ctx_search` に差し戻す。README のベンチでは差し戻し (hook redirect) が最も削減率が高い (中央値 99.8%)。フックの遅延は Agent ごとに 7.5〜12.3 ms。
- **Context Mode Gateway:** 有料の別製品 (ホスト型)。全リクエストを対象にし、Recall・Memory・Protect などを持つが、リクエストがそのサーバーを経由する。本リポジトリでは評価対象外 (外部サーバーへの送信になるため別途判断が必要)。
- **未測定:** 本リポジトリでは `ctx_resume` による復帰、WebFetch / curl の差し戻し、実セッションでの Agent の選択を測っていない。

### 実セッション試行 (2026-12-11、haiku、各条件 n=3)

`claude -p` で、フックや CLAUDE.md を持たない合成リポジトリ (4 コミット、`git diff HEAD~3` が 168,373 B) を使い、プラグインなし/ありを比べた。プラグインは `--scope local` で導入し、`ctx_*` ツールの実行を許可した。

| 課題                          | 条件 | 正答 | ターン数 (3 回) | 入力側トークン合計 (3 回) | 費用 USD (3 回)        |
| ----------------------------- | ---- | ---- | --------------- | ------------------------- | ---------------------- |
| 変更行数の集計                | なし | 3/3  | 2, 2, 2         | 61.0K, 60.9K, 60.9K       | 0.0046, 0.0040, 0.0009 |
| 変更行数の集計                | あり | 3/3  | 3, 2, 3         | 94.8K, 63.5K, 94.7K       | 0.0073, 0.0010, 0.0014 |
| diff 全体から最大値の行を探す | なし | 3/3  | 10, 13, 8       | 574K, 344K, 753K          | 0.152, 0.133, 0.132    |
| diff 全体から最大値の行を探す | あり | 3/3  | 11, 10, 10      | 425K, 943K, 874K          | 0.118, 0.127, 0.138    |

- 課題 1 では、どちらも `git diff --numstat` で解き、大きな出力が出なかった。プラグインありは、ツール定義などの分で入力側が約 2.5K 増えた (複合コマンドの許可拒否で 3 ターンになった実行は +34K)。
- 課題 2 では、Bash に `git diff` を指示したため Agent は `ctx_execute` を使わず、出力が切り詰められてファイルに保存され、チャンク読みで解いた。プラグインあり/なしで、トークン・費用に有意な差は出なかった (ばらつきが大きい)。
- 結論: 隔離環境の実測 (上の表) の削減は、Agent が `ctx_execute` を選ぶか、フックが差し戻したときにだけ得られる。Agent が Bash を直接使う課題では、削減効果は確認できなかった。
- 制限: n=3、haiku のみ。ヘッドレス実行でプラグインのフックが読み込まれていたことは、確認していない。`ctx_resume` は未測定。Headroom との併用は次の節。

#### Headroom との併用 (2026-12-20、haiku、各条件 n=10)

合成リポジトリの `run_tests.sh` (約 3,000 行、失敗 2 件が中間に混在) を Bash で実行させ、失敗したテスト名だけを答えさせた。`claude -p --model haiku` で、Headroom の有無は `ANTHROPIC_BASE_URL` (devcontainer の既定、Proxy は 127.0.0.1:8787) の設定有無、context-mode の有無は `--settings` の `enabledPlugins` で切り替えた。他のプラグインは全て無効にした。

| Headroom | context-mode | 正答  | `ctx_execute` を使った回数 | 入力側トークン (平均 ± SD) | 費用 USD (平均) |
| -------- | ------------ | ----- | -------------------------- | -------------------------- | --------------- |
| なし     | なし         | 10/10 | 0                          | 93.8K ± 10.5K              | 0.0040          |
| なし     | あり         | 10/10 | 5                          | 92.8K ± 4.3K               | 0.0039          |
| あり     | なし         | 10/10 | 0                          | 94.0K ± 6.2K               | 0.0044          |
| あり     | あり         | 10/10 | 7                          | 85.0K ± 10.8K              | 0.0029          |

- context-mode 単独 (Headroom なし) では、入力側に差は出なかった (-1%)。Headroom 単独も差なし。
- 併用 (あり/あり) だけ、入力側が約 10% (9K)、費用が約 30% 低かった。差の標準誤差は約 3.9K で、約 2.3σ。単一課題・単一モデルのため、有意とは言えない。
- 入力側の約 93K の大半は、課題と無関係な固定分 (システムプロンプト、ツール定義、ユーザー設定)。出力が 3,000 行でも、Bash ツール自体が長い出力を切り詰めるため、context-mode が削れる幅は小さい。
- 制限: Headroom の経路が実際に使われたことは、この実行では確認していない (`headroom doctor` はシェルの `ANTHROPIC_BASE_URL` が Proxy を向いていることだけを示す)。`ctx_resume` と、compaction を跨ぐ長いセッションは未測定。

## Guidelines

**→ L1 は mcp-compressor、L3 は Headroom、L2 は context-mode (Claude Code のみ) を採用する。rtk、lean-ctx、mcp-rtk とコード実行型 (Cloudflare) は採用しない。**

| レイヤー                 | 採否   | ツール         | 役割                                                                                                                                                                             |
| ------------------------ | ------ | -------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| L1 ツール定義            | 採用   | mcp-compressor | ツール数の多い MCP (GitHub MCP、codebase-memory-mcp) の JSON Schema を要約する                                                                                                   |
| L3 LLM API リクエスト    | 採用   | Headroom       | `headroom wrap claude` の Proxy として、リクエスト全体を圧縮する (原本はキャッシュされ `headroom_retrieve` で復元可)。MCP 形態は併用可                                           |
| L2 コマンド / ツール出力 | 採用   | context-mode   | Claude Code のみ (plugin、`env/common/claude_plugins.txt`)。大きな出力の隔離と SQLite 検索、compaction 後の復帰に使う。rtk、lean-ctx、mcp-rtk の理由は [不採用条件](#不採用条件) |
| L4 コード実行            | 未採用 | -              | Cloudflare は Cloudflare 環境前提。context-mode の理由は [不採用条件](#不採用条件)。Claude Code の Code Mode は別文書で扱う                                                      |

### 選定方針

- 先に削減できる場所を特定する。ツール定義が支配的なら L1、会話全体が膨らむなら L3、特定コマンドの巨大出力なら L2 を選ぶ。
- 有損失の圧縮は、レビューや原因調査で全体を読む必要があるリポジトリでは避ける。可逆なもの (Headroom の原本キャッシュ、context-mode の SQLite 保存) を優先する。
- 公称削減率は自己申告のため、採否の根拠にしない。本リポジトリで測定できたものだけを根拠にする。
- 削減率以外も比べる。compaction 後の継続、出力の検索、外部送信の有無、対応 Agent を、比較表の同名の行で確認する。

### 採用条件

- **mcp-compressor:** ツール数が多い MCP サーバーがある。ツール数が 1〜2 の MCP (context7、fetch) は包まない。0.35.0 以降は GitHub のリモート MCP への接続に失敗していた (0.40.1 でも再現) が、0.40.4 (2026-12-18) では接続と tools/list を確認できたため (2026-12-20)、本リポジトリは 0.40.4 に更新した。
- **context-mode:** Claude Code で使う。Cursor は対応 Agent にないため対象外。ELv2 (SaaS 再配布不可) と、`ctx_execute` がホスト上でユーザー権限のコードを実行する点を受け入れる。コード実行系ツール (`ctx_execute`、`ctx_batch`) は許可リストに入れず、毎回確認する。本リポジトリの実測 ([実測比較: context-mode](#実測比較-context-mode-2026-12-11本リポジトリ)) では 6.8 KB 以下の出力は削減されず、Agent が Bash を直接使う課題では削減を確認できなかった。効果は大きな出力の隔離と継続性にあり、トークン削減の保証ではない。
- **Headroom:** Proxy として Agent と LLM API の間に置ける環境。Apache-2.0、原本の復元が可能。
  - 外部送信 (Headroom Labs への匿名サマリー、beacon) は既定で有効。`HEADROOM_BEACON=off` で止める。ローカル集計 (`/stats` 用、外部へは出ない) は既定で無効のため `HEADROOM_TELEMETRY=on` で有効にする。どちらも devcontainer の `containerEnv` で設定する (0.45.0 のソースで確認)。`HEADROOM_TELEMETRY=off` は beacon も止めるが、ローカル集計も無効のままになる。
  - 0.46.0 の PyPI の説明でも、beacon は Proxy と MCP サーバーで既定で有効とされる。`HEADROOM_OFFLINE=1` は beacon に加えて更新確認・モデルと料金表のダウンロードも止める。
  - PyPI の説明には `headroom wrap cursor` があるが、本リポジトリでは未検証。Proxy を使えない環境では MCP 形態になり、Agent が `headroom_compress` を呼んだときしか効かない。

### 不採用条件

- **rtk:** 有損失で `git diff` の変更行を省略する。全体を読む必要があるリポジトリでは採用しない。
- **lean-ctx:** 単発の出力は削減されず (0%)、導入時に設定ファイルを無断変更する。重複排除の効果を測定するまで採用しない。
- **mcp-rtk:** Stars 1 (2026-06 時点) で成熟度が不足している。最終リリースは v1.6.0 (2026-04-23、crates.io) で、以降の更新がない。
- **Cloudflare Code Mode / MCP Portal:** Cloudflare 環境が前提で、対象は Cloudflare API。
- **LLMLingua:** 補助モデルが必要で、コーディング Agent 向けではない。

### 併用条件

- 同じレイヤーのツールは併用しない。rtk、lean-ctx、context-mode は全て Shell 出力を狙うため、どれか 1 つだけにする。rtk と lean-ctx の併用は、同一の PreToolUse 層で二重ラップと競合が起き、何が削られたか監査できなくなるため非推奨。
- 異なるレイヤーは併用できる。mcp-compressor (L1) と Headroom (L3) は別の場所を削るため併用してよい。
- Headroom は rtk / lean-ctx を同梱しない。Shell 出力の圧縮が必要な場合は別途導入し、Headroom と併用する。
- Headroom の Proxy (`ANTHROPIC_BASE_URL`) は、Claude Code からは LLM gateway に当たる。Claude Code の MCP tool search は gateway が `defer_loading` と `tool_reference` を転送することを前提とし、拒否されると (400 / 422) tool search なしで送り直して MCP ツール定義を全て先に読み込む (v2.1.305 以降、[LLM gateway protocol](https://code.claude.com/docs/en/llm-gateway-protocol#retry-without-tool-search))。Headroom はソース (`headroom/proxy/`) で `defer_loading` / `tool_reference` を扱っており、Claude Code がカスタム `ANTHROPIC_BASE_URL` の背後で tool search を止める問題 ([issue #746](https://github.com/headroomlabs-ai/headroom/issues/746)) への対策として、`headroom wrap` は `ENABLE_TOOL_SEARCH=true` を自動設定する (2026-12-20 にソースとドキュメントで確認。実セッションでは未検証)。`ANTHROPIC_BASE_URL` だけを手で設定する場合は `ENABLE_TOOL_SEARCH=true` も必要で、効いているかは `/context` で確認する。Headroom 自身の tool search (`HEADROOM_TOOL_SEARCH`、Anthropic リクエストで既定オン) と Claude Code 側の tool search が重なる点にも注意する。Claude Code の Code Mode は gateway / proxy 経由では使えない ([Code Mode](https://code.claude.com/docs/en/code-mode))。

### 更新条件

- lean-ctx: 同一コマンド再実行の重複排除効果を測定できたとき。
- context-mode: Headroom (L3) と併用したときの追加効果と `ctx_resume` の効果を実セッションで測定できたとき、または版が上がって Cursor に対応したとき。効果が確認できなければ採用を外す。
- mcp-compressor: マイナー更新ごと (GitHub のリモート MCP への接続は 0.40.4 で確認済み。Renovate の更新抑止は外した)。
- Headroom: 次のマイナー版で同梱ツールや既定のテレメトリ方針が変わったとき。
- 全体: 四半期ごと、または Claude Code の組み込み機能が変わったとき ([Tool Comparison Matrix (AI Token Optimization: Claude Code)](tool-comparison-matrix-ai-token-optimization-claude.md) を確認する)。

## 補足

比較候補 (未評価。版・ライセンスは配布元のメタデータで確認、機能は配布元の説明のみ):

- **squeez** ([GitHub](https://github.com/claudioemmanuel/squeez)): L2。Claude Code など 7 種の CLI 向けの Bash 出力圧縮 (Hook) と MCP サーバー。`squeez_retrieve` で原本を復元でき、圧縮で増える場合は適用しないとする。Apache-2.0、v1.51.0 (2026-12-17)。rtk と同じ層で、可逆性があるため rtk の不採用理由 (有損失) に当たらない可能性がある。crates.io のダウンロード数は 2,107 と少ない。
- **terse-mcp** ([PyPI](https://pypi.org/project/terse-mcp/)): L2。ツール出力の圧縮層で、重要と指定したフィールドはバイト単位で保ち、それ以外だけを有損失で削るとする。MIT、0.52.2 (2026-12-08)。
