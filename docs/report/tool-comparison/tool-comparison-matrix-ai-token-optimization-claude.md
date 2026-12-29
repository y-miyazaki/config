# Tool Comparison Matrix (AI Token Optimization: Claude Code)

Claude Code (および Claude API) 固有のトークン・コンテキスト削減機能の判断材料。Agent の機能であり、Agent を問わないツールは [Tool Comparison Matrix (AI Token Optimization)](tool-comparison-matrix-ai-token-optimization.md) で扱う。

比較対象は製品ではなく機能のため、リポジトリは `-`、ライセンスは提供元の利用条件 (商用) とする。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-29 | Code Mode の対応モデルを「以降のモデル」を含む公式の記載に合わせて修正 (2026-12-21 に Opus 5.6 / Sonnet 5.6 が追加)。experimental・既定で無効のままで、不採用の判断は変更なし                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| 2026-12-24 | 特定リポジトリの事情 (採用状況・設定・パス) を除き、条件の形に書き換えた。推奨するツールは変えていない                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| 2026-12-20 | 定期更新 (公式ドキュメントの再確認)。Code Mode は experimental のまま (既定で無効) で、対応モデル (Opus 5.5 / Sonnet 5.5 / Haiku 5.5 / Fable 5.2) と、gateway / proxy 経由・API キーヘルパーでは使えないことを追記。MCP tool search の `ENABLE_TOOL_SEARCH=auto` / `auto:N` と、gateway がフィールドを転送しない場合に tool search なしで再送する動作 (v2.1.305 以降) を追記。Programmatic tool calling の公式の削減率 (入力 24% 減など) と ZDR 対象外を追記。Context editing は beta のままで、サーバー側 compaction (`compact_20260112`) を追記。運用機能に Code intelligence plugins と、バックグラウンド MCP ツールの大きな結果のファイル保存 (v2.1.346) を追加。Code Mode と Headroom (LLM API Proxy) の併用条件を更新。採否は変更なし。未検証: Headroom の Proxy 経由で Code Mode が起動しないこと、Headroom が tool search のフィールドを転送するか、Context editing の Claude Code での利用可否 |
| 2026-12-11 | 初版作成。Code Mode (experimental)、MCP tool search、Programmatic tool calling、Context editing を公式ドキュメントで確認。公式の削減率は Code Mode に存在せず、未確認として記載                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |

## 比較

| 比較項目             | Code Mode                                                                                     | Context editing                                                                                                   | MCP tool search                                                                                                             | Programmatic tool calling                                                                                                                             |
| -------------------- | --------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| 提供元               | Anthropic                                                                                     | Anthropic                                                                                                         | Anthropic                                                                                                                   | Anthropic                                                                                                                                             |
| リポジトリ           | -                                                                                             | -                                                                                                                 | -                                                                                                                           | -                                                                                                                                                     |
| ドキュメント         | [Code Mode](https://code.claude.com/docs/en/code-mode)                                        | [Context editing](https://platform.claude.com/docs/en/build-with-claude/context-editing)                          | [Costs](https://code.claude.com/docs/en/costs)                                                                              | [Programmatic tool calling](https://platform.claude.com/docs/en/agents-and-tools/tool-use/programmatic-tool-calling)                                  |
| ライセンス           | 商用 (Anthropic)                                                                              | 商用 (Anthropic)                                                                                                  | 商用 (Anthropic)                                                                                                            | 商用 (Anthropic)                                                                                                                                      |
| ステータス           | experimental (既定で無効、予告なく変更・削除あり)                                             | API beta (`context-management-2025-06-27`)                                                                        | 既定で有効                                                                                                                  | stable                                                                                                                                                |
| 対象                 | Claude Code (ネイティブ版の対話ターミナルのみ。Opus・Sonnet・Haiku 5.5、Fable 5.2 以降)       | Claude API                                                                                                        | Claude Code                                                                                                                 | Claude API                                                                                                                                            |
| 削減する場所         | ツール呼び出しの往復と中間結果                                                                | 古いツール結果・thinking ブロック                                                                                 | MCP ツール定義                                                                                                              | ツール呼び出しの往復と中間結果                                                                                                                        |
| 仕組み               | Claude が JavaScript を書き、1 回の `REPL` 呼び出しで複数ツールを実行。必要な部分だけ返す     | サーバー側で古いツール結果等を削除。サーバー側 compaction (`compact_20260112`) も同じ `context_management` で指定 | ツール名のみ先に読み込み、使うときに定義を取得                                                                              | コード実行コンテナ内のコードからツールを呼び出す                                                                                                      |
| 有効化               | `CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1` (ユーザー設定または環境変数。プロジェクト設定は無視)   | API ヘッダー                                                                                                      | 既定。`ENABLE_TOOL_SEARCH=false` で無効、`auto` / `auto:N` で閾値モード                                                     | `code_execution_20260120` 以降のツール                                                                                                                |
| 公式の削減率         | なし                                                                                          | 未確認                                                                                                            | 未確認                                                                                                                      | 入力 24% 減 (BrowseComp・DeepSearchQA)、75 ツールの社内ベンチで 38% 減、実運用 (ツール定義 10〜49 個) で 20〜40%。逐次 1 呼び出しの課題では費用 8% 増 |
| 実行場所             | セッション内でローカル実行。JavaScript 自体はサンドボックス外                                 | サーバー                                                                                                          | -                                                                                                                           | Anthropic ホストのコンテナ (データは最大 30 日保持、ZDR 対象外)                                                                                       |
| 権限・Hook           | `deny` / `ask` と PreToolUse Hook が内部の各ツール呼び出しに適用                              | -                                                                                                                 | 通常どおり                                                                                                                  | -                                                                                                                                                     |
| gateway / proxy 経由 | ❌ (公式に不可)                                                                               | -                                                                                                                 | ⚠️ gateway が `defer_loading` と `tool_reference` を転送する必要がある。拒否されると tool search なしで再送 (v2.1.305 以降) | -                                                                                                                                                     |
| Claude Code での利用 | ✅                                                                                            | ⚠️ 未確認 (公式ドキュメントに記載なし)                                                                            | ✅                                                                                                                          | ❌ (API 機能)                                                                                                                                         |

## 運用機能 (採否の対象外)

Claude Code に標準で備わる、比較対象ではない節約手段。

| 機能                             | 役割                                                                                                                                                   | 参照                                                             |
| -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------- |
| Prompt caching                   | 自動。主会話の既定 TTL は、サブスクリプションの範囲内で 1 時間、それ以外は 5 分                                                                        | [Prompt caching](https://code.claude.com/docs/en/prompt-caching) |
| `/compact`・自動 compaction      | 会話を要約。CLAUDE.md の「Compact instructions」で保持内容を指定できる                                                                                 | [Costs](https://code.claude.com/docs/en/costs)                   |
| Subagents                        | 冗長な出力を別コンテキストに隔離し、要約だけを返す。サブエージェントごとにモデルを選べる                                                               | [Costs](https://code.claude.com/docs/en/costs)                   |
| Skills                           | 必要時のみ読み込む。CLAUDE.md は 200 行以内を推奨                                                                                                      | [Costs](https://code.claude.com/docs/en/costs)                   |
| Hooks                            | PreToolUse でテスト出力の末尾だけ残す等の前処理ができる                                                                                                | [Costs](https://code.claude.com/docs/en/costs)                   |
| Code intelligence plugins        | 言語サーバーによるシンボル移動で、grep と複数ファイルの読み込みを減らす                                                                                | [Costs](https://code.claude.com/docs/en/costs)                   |
| 大きな MCP 結果のファイル保存    | バックグラウンドの MCP ツールの結果が 50,000 文字を超えるとファイルに保存する (v2.1.346)。ツール側は `anthropic/maxResultSizeChars` で上限を上げられる | [Changelog](https://code.claude.com/docs/en/changelog)           |
| Output styles (節約手段ではない) | Concise は出力を短くするが、どのスタイルも入力トークンが増える。削減目的では使わない                                                                   | [Output styles](https://code.claude.com/docs/en/output-styles)   |

## Guidelines

**→ Code Mode は採用しない。experimental の間は個人の検証に留める。MCP tool search は既定のまま使う。**

### 選定方針

- 公式ドキュメントで確認できる機能だけを採否の根拠にする。サードパーティの削減率 (例: 「コスト 43% 減」) は根拠にしない。
- Claude Code 固有機能は、Agent 非依存のツールと重ならない範囲で使う。

### 採用条件

- **MCP tool search:** 既定で有効。無効化しない。mcp-compressor で包んだ MCP とも併用できるが、ツール数が少ない MCP では効果が小さい。Headroom など gateway を通す場合は、gateway が tool search のフィールドを転送しないと全ツール定義の先読みに戻るため、`/context` で確認する (未検証)。
- **Code Mode:** 次を全て満たすとき。
  - GA になり、公式に削減効果が示されている。
  - 対象の Agent 利用者が全員、v2.1.323 以降のネイティブ版の対話ターミナルを使っている。
  - `REPL` と、コード内から呼ばれる `Grep` / `Glob` を、権限ルールと Hook の対象に含めた。
  - gateway / proxy (`ANTHROPIC_BASE_URL` の Proxy を含む可能性がある) と API キーヘルパーを使わない構成である。

### 不採用条件

- **Code Mode (現時点で不採用):**
  - experimental で、予告なく変更・削除される。
  - プロジェクト設定では有効化できず、リポジトリで一括配布できない。
  - VS Code パネル、Desktop、クラウドセッション、HIPAA / ZDR 組織では使えない。
  - JavaScript 本体と、そのファイル・Web・MCP 呼び出しはサンドボックス外で動く。分離が必要なら別途コンテナか VM を使う。
  - auto モードの分類器はコード全体を 1 回で判定し、実行時に決まる値を見られない。
  - gateway / proxy 経由では使えず、API キーヘルパー (`apiKeyHelper`、`ANTHROPIC_AUTH_TOKEN`) とも併用できない (公式の要件)。Headroom の Proxy などを使う構成では、同時には使えない可能性が高い (未検証)。
  - 複数の Agent (Claude Code / Cursor / Copilot / Kiro など) で同じ設定を共有する場合、Claude Code 限定の機能は共通基盤に載せられない。
- **Context editing / Programmatic tool calling:** Claude API の機能で、Claude Code から利用できることは公式ドキュメントで確認できていない。

### 併用条件

- Code Mode と Hook 型の出力圧縮 (rtk など) は、`REPL` 内の Bash 呼び出しにも PreToolUse Hook が適用されるため、書き換えが二重に走る可能性がある。併用する場合は先に検証する (未検証)。
- Headroom (LLM API Proxy) とは、Code Mode が gateway / proxy 経由では使えないため、併用できない可能性が高い (未検証)。MCP tool search は gateway のフィールド転送に依存する ([Tool Comparison Matrix (AI Token Optimization)](tool-comparison-matrix-ai-token-optimization.md) の併用条件を参照)。

### 更新条件

- Code Mode が GA になったとき、または `CLAUDE_CODE_EXPERIMENTAL_CODE_MODE` の扱いが変わったとき。
- Claude Code のリリースノートで、Code Mode の公式な削減率や、Context editing の対応が示されたとき。
- Code Mode が gateway / proxy 経由に対応したとき、または Headroom が tool search のフィールドを転送することを確認できたとき。

## 補足

- Code Mode の初回リリース日は一次情報で確認できていない (二次情報は 2026-11-12。未確認)。必要な最小バージョンは v2.1.323 (クラウドプロバイダーは v2.1.331)。
- 関連する他社・他方式: Anthropic の [Code execution with MCP](https://www.anthropic.com/engineering/code-execution-with-mcp) (サンドボックスで MCP を呼ぶ構成の例示。150,000 → 2,000 tokens は例で、ベンチマークではない)、Cloudflare の [Code Mode](https://blog.cloudflare.com/code-mode/)。Code Mode の公式ドキュメントはこれらを引用していない。
